From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 08:31:16 +0100
Subject: [PATCH v4 4/9] ceph: don't block the monitor dispatch on s_mutex
 in check_new_map()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-mdsmap-dispatch-stall-v4-4-6c17ad3aa2de@clyso.com>
References: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
In-Reply-To: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797838295; l=62245;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=zabxktWSg65StKgOy2uiJYSBhW4de5VDOqa2v2Tp4O4=;
 b=0nDCS2cIN73Sp/JNKGlgwnT0LugCHHW1yWhuV0+1ytl1LTrYa5H9+3hbGpe2DRuSXh7aUvAOm
 n5LBvVaAO6BCZTbFy2LxjUv4Ke3hBX2OoUpY4vetu/M7+SJTwM0GN8g
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

check_new_map() runs in the monitor dispatch and takes s_mutex for a
rank whose address changed, went active or was stopped, so a long
s_mutex holder stalls all monitor traffic.  In fs/thrash/multifs the
client missed the up:reconnect mdsmap, lost the monitor for 38 s and
was blocklisted ("mds0 reconnect denied").

Close the old connection without s_mutex and do the rest (reconnect,
export target reconnect, kicking flushing caps, stopped rank cleanup)
in a per-session work on a WQ_MEM_RECLAIM queue.  To keep what the
synchronous code guaranteed:

- An owed reconnect is the NEED_RECONNECT bit, changed under
  mdsc->mutex, not s_state, which a stale OPEN from the old connection
  rewrites; such an OPEN is ignored while the bit is set.  A forced
  close (umount -f, recover_session=clean) clears it.
- send_mds_reconnect() rechecks the bit and the rank's state, and reads
  the address, under mdsc->mutex.
- A failed build sets the bit again.  One short of memory (the message
  allocation included) is retried on the next map and from
  delayed_work(), in up:reconnect until three attempts have failed:
  each one resends the unsafe requests and cap flushes, which keeps the
  MDS there.  Any other failure would fail again and is retried only
  when the rank moves on, as before.  Export targets follow the same
  rules.
- Flushing caps are kicked and caps woken only once no reconnect is
  owed.
- Messages the closed connection received and mds_dispatch() had not
  let through yet are dropped (ceph_con_dispatch_stale()).  One already
  being handled can still land after the reconnect, as before.
- Requests for a stopped rank wait until its session is cleaned up.
- An export target that a new map shows in up:reconnect is reconnected,
  not opened.  A cap export only opens its target: our map may be old,
  and an active daemon would deny a reconnect, with the exported caps.
- No work is queued once ceph_mdsc_destroy() starts.

Tested on a vstart cluster (3 MDS, mds_reconnect_timeout 45), one
kernel client doing fsync'd 4 MiB writes, failing the active rank.
Test-only hooks hold a session's s_mutex for N s ("holdN") or until a
monitor reply ("mon"); "mm" fails rank 1 of two; "umount" unmounts 3 s
after a hold20 failover; "replay" ends the hold while a second
failover is in up:replay; "stop" holds rank 1's session for 40 s while
max_mds goes from 2 to 1.  statfs is a 3 s probe every second:

  +--------+--------+-------+--------+-----------+---------+---------+
  | case   | kernel | hunts | statfs | reconnect | evicted | writes  |
  |        |        |       | failed | at (s)    |         | ok/fail |
  +--------+--------+-------+--------+-----------+---------+---------+
  | plain  | before |     0 |      0 |       2.0 |       0 | 1666/0  |
  |        | after  |     0 |      0 |       1.8 |       0 | 1633/0  |
  | hold20 | before |     0 |      4 |      18.5 |       0 | 1498/0  |
  |        | after  |     0 |      0 |      18.5 |       0 | 1456/0  |
  | hold40 | before |     1 |      9 |      38.5 |       0 | 1281/0  |
  |        | after  |     0 |      0 |      38.4 |       0 | 1204/0  |
  | mon    | before |     1 |     21 |      89.5 |       1 | 0/664   |
  |        | after  |     0 |      0 |       3.0 |       0 | 1657/0  |
  | mm     | before |     0 |      0 |       4.2 |       0 | 1637/0  |
  |        | after  |     0 |      0 |       4.0 |       0 | 1540/0  |
  | umount | before |     0 |      1 |      19.6 |       0 | -       |
  |        | after  |     0 |      0 |      19.6 |       0 | -       |
  | replay | before |     0 |      1 |         - |       0 | 1571/0  |
  |        | after  |     0 |      0 |         - |       0 | 1635/0  |
  | stop   | before |     0 |      3 |         - |       0 | 1697/0  |
  |        | after  |     0 |      0 |         - |       0 | 1676/0  |
  +--------+--------+-------+--------+-----------+---------+---------+

Races of the deferred work, with test-only delays: "sopen2" delays the
old connection's OPEN reply until between the up:replay and
up:reconnect maps; "rfail0" fails the reconnect build once, with no
later map to retry it ("evicted" counts this client only):

  +--------+--------+-----------+--------+---------+---------+--------+
  | case   | kernel | reconnect | denied | evicted | writes  | ls     |
  |        |        | at (s)    |        |         | ok/fail | after  |
  +--------+--------+-----------+--------+---------+---------+--------+
  | sopen2 | before | -         |      0 |       1 | 0/0     | failed |
  |        | after  | 28.3      |      0 |       0 | 1131/0  | ok     |
  | rfail0 | before | 2.5, 58.6 |      2 |       1 | 13/1150 | failed |
  |        | after  | 3.0, 5.7  |      0 |       0 | 1582/0  | ok     |
  +--------+--------+-----------+--------+---------+---------+--------+

Failed reconnect builds (test-only hook after the unsafe requests and
cap flushes went out; mds_reconnect_timeout 20, one failover of rank 0;
"flush" means an unacked cap flush from a syncfs while the old daemon
was stopped):

  +-------------------+--------+-------------+-----------+-------------+
  | build fails       | kernel | attempts in | MDS left  | then        |
  |                   |        | reconnect   | it after  |             |
  +-------------------+--------+-------------+-----------+-------------+
  | -ENOSPC once      | before |           1 |    24.1 s | retried on  |
  |                   | after  |           1 |    23.3 s | rejoin map  |
  | -EIO always,      | before |           1 |    27.0 s | one attempt |
  | flush             | after  |           1 |    23.5 s | per state   |
  | -ENOMEM always,   | after  |           3 |    26.9 s | retried per |
  | flush             |        |             |           | tick, then  |
  |                   |        |             |           | sent        |
  | -ENOMEM once      | before |           1 |    23.3 s | evicted     |
  |                   | after  |           2 |     4.4 s | reconnected |
  +-------------------+--------+-------------+-----------+-------------+

Also tested, with the patch:
- A cap export to a rank whose daemon is active while our map still
  shows it in up:reconnect opens the rank; its 50 caps arrive, as
  before.
- With every export target reconnect build failing, the client tries
  three times in up:reconnect and opens the session once it is active.
- A forced close while a reconnect is owed reopens the session; a
  mkdir then succeeds and umount completes.
- A lasting failure followed by failed allocations keeps being retried
  and ends in a denied reconnect and a reopened session.
- After a umount -f that failed (EBUSY), the reconnect still goes out:
  the new daemon left up:reconnect after 0.95 s, as before.

No KASAN, lockdep or DEBUG_LIST reports.

Link: https://tracker.ceph.com/issues/84003
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       |  46 ++-
 fs/ceph/mds_client.c | 904 ++++++++++++++++++++++++++++++++++++++++++++-------
 fs/ceph/mds_client.h |  49 +++
 fs/ceph/super.c      |  13 +-
 4 files changed, 893 insertions(+), 119 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 83d98c6d27d5..7d187b5a5cf3 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -4594,11 +4594,43 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 		}
 		new_cap = ceph_get_cap(mdsc, NULL);
 	} else {
-		WARN_ON(1);
+		int err = PTR_ERR(tsession);
+
 		tsession = NULL;
+		/*
+		 * The stopped rank's old session is still being cleaned up:
+		 * keep the cap, the target's IMPORT replaces it, once its
+		 * session is opened by that cleanup.
+		 */
+		if (err == -EAGAIN) {
+			doutc(cl, "%p %llx.%llx cap export to mds%d deferred\n",
+			      inode, ceph_vinop(inode), target);
+			goto out;
+		}
+		/*
+		 * A target the mdsmap doesn't know (yet), or unmounting:
+		 * drop the cap.
+		 */
+		if (err != -ESHUTDOWN)
+			pr_warn_ratelimited_client(cl,
+				"%p %llx.%llx can't open session to mds%d for cap export: %d\n",
+				inode, ceph_vinop(inode), target, err);
 		target = -1;
 		mutex_lock(&session->s_mutex);
 	}
+	/*
+	 * s_mutex was dropped: if the connection was closed for a
+	 * reconnect meanwhile, that reconnect reported the cap as it was.
+	 */
+	if (ceph_mdsc_msg_stale(session)) {
+		mutex_unlock(&session->s_mutex);
+		if (tsession) {
+			mutex_unlock(&tsession->s_mutex);
+			ceph_put_mds_session(tsession);
+			tsession = NULL;
+		}
+		goto out;
+	}
 	goto retry;
 
 out_unlock:
@@ -4609,6 +4641,7 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 		mutex_unlock(&tsession->s_mutex);
 		ceph_put_mds_session(tsession);
 	}
+out:
 	if (new_cap)
 		ceph_put_cap(mdsc, new_cap);
 }
@@ -4908,6 +4941,17 @@ void ceph_handle_caps(struct ceph_mds_session *session,
 
 	mutex_lock(&session->s_mutex);
 
+	/*
+	 * The connection was closed for a reconnect since: that reconnect,
+	 * built under s_mutex, has reported the caps without this; drop it
+	 * like the rest of the old connection's messages.
+	 */
+	if (ceph_mdsc_msg_stale(session)) {
+		doutc(cl, " mds%d %s from a closed connection, dropped\n",
+		      session->s_mds, ceph_cap_op_name(op));
+		goto done;
+	}
+
 	if (!inode) {
 		doutc(cl, " i don't have ino %llx\n", vino.ino);
 
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 2e708adba2af..6c1f61686e51 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -67,6 +67,8 @@ struct ceph_reconnect_state {
 static void __wake_requests(struct ceph_mds_client *mdsc,
 			    struct list_head *head);
 static void ceph_cap_release_work(struct work_struct *work);
+static void ceph_session_recover_work(struct work_struct *work);
+static void queue_session_recover(struct ceph_mds_session *s, int what);
 static void ceph_cap_reclaim_work(struct work_struct *work);
 static void ceph_mdsc_reset_workfn(struct work_struct *work);
 
@@ -1113,6 +1115,18 @@ static struct ceph_mds_session *register_session(struct ceph_mds_client *mdsc,
 	if (mds >= mdsc->mdsmap->possible_max_rank)
 		return ERR_PTR(-EINVAL);
 
+	/*
+	 * Unmounting: the sessions are being or have been torn down, and
+	 * one registered now (from a map or the recover work) would leak.
+	 */
+	if (mdsc->sessions_closed ||
+	    READ_ONCE(mdsc->stopping) >= CEPH_MDSC_STOPPING_FLUSHED)
+		return ERR_PTR(-ESHUTDOWN);
+
+	/* the old session's caps are still being removed */
+	if (test_bit(mds, mdsc->stopped_ranks))
+		return ERR_PTR(-EAGAIN);
+
 	s = kzalloc_obj(*s, GFP_NOFS);
 	if (!s)
 		return ERR_PTR(-ENOMEM);
@@ -1155,6 +1169,7 @@ static struct ceph_mds_session *register_session(struct ceph_mds_client *mdsc,
 	atomic_set(&s->s_num_deleg_inos, 0);
 	INIT_LIST_HEAD(&s->s_cap_releases);
 	INIT_WORK(&s->s_cap_release_work, ceph_cap_release_work);
+	INIT_WORK(&s->s_recover_work, ceph_session_recover_work);
 
 	INIT_LIST_HEAD(&s->s_cap_dirty);
 	INIT_LIST_HEAD(&s->s_cap_flushing);
@@ -1187,6 +1202,37 @@ static void __unregister_session(struct ceph_mds_client *mdsc,
 	atomic_dec(&mdsc->num_sessions);
 }
 
+/*
+ * A message received on a connection that was closed since for a
+ * reconnect (an address change, or send_mds_reconnect() itself): it is
+ * from the old daemon's session, which that reconnect replaces, and is
+ * dropped like whatever came after the close.  Closed because the session
+ * was unregistered (a stopped rank, a CLOSE, unmounting), it is still
+ * handled, as before: nothing replaces it.  Every close holds mdsc->mutex.
+ * Only from the session connection's dispatch.
+ */
+static bool __mdsc_msg_stale(struct ceph_mds_client *mdsc,
+			     struct ceph_mds_session *s)
+{
+	lockdep_assert_held(&mdsc->mutex);
+	return ceph_con_dispatch_stale(&s->s_con) &&
+	       __verify_registered_session(mdsc, s) == 0;
+}
+
+bool ceph_mdsc_msg_stale(struct ceph_mds_session *s)
+{
+	struct ceph_mds_client *mdsc = s->s_mdsc;
+	bool stale;
+
+	/* once stale, a dispatch stays so: only then is the session checked */
+	if (!ceph_con_dispatch_stale(&s->s_con))
+		return false;
+	mutex_lock(&mdsc->mutex);
+	stale = __mdsc_msg_stale(mdsc, s);
+	mutex_unlock(&mdsc->mutex);
+	return stale;
+}
+
 /*
  * drop session refs in request.
  *
@@ -1844,8 +1890,18 @@ __open_export_target_session(struct ceph_mds_client *mdsc, int target)
 		if (IS_ERR(session))
 			return session;
 	}
+	/*
+	 * Open it even if our map has the rank in up:reconnect: that map
+	 * may be old, and a daemon already active would deny a reconnect
+	 * and close the session, with the caps just exported to it.  A
+	 * daemon that is in up:reconnect holds the open back; the reconnect
+	 * check_new_map() decides on from a map it has just got goes out
+	 * in its place.
+	 */
+	/* unmounting: don't reopen a session it's waiting to see closed */
 	if (session->s_state == CEPH_MDS_SESSION_NEW ||
-	    session->s_state == CEPH_MDS_SESSION_CLOSING) {
+	    (session->s_state == CEPH_MDS_SESSION_CLOSING &&
+	     !READ_ONCE(mdsc->stopping))) {
 		ret = __open_session(mdsc, session);
 		if (ret) {
 			ceph_put_mds_session(session);
@@ -1856,18 +1912,43 @@ __open_export_target_session(struct ceph_mds_client *mdsc, int target)
 	return session;
 }
 
+/*
+ * Open the session a deferred cap export is waiting for (its IMPORT
+ * comes on it).  Keep the target pending if that fails for now, also
+ * when the rank is gone: its IMPORT can only come once it's back.
+ */
+static struct ceph_mds_session *
+__open_pending_target(struct ceph_mds_client *mdsc, int target)
+{
+	struct ceph_mds_session *session;
+
+	lockdep_assert_held(&mdsc->mutex);
+	session = __open_export_target_session(mdsc, target);
+	if (!IS_ERR(session) || PTR_ERR(session) == -ESHUTDOWN)
+		clear_bit(target, mdsc->pending_targets);
+	return session;
+}
+
+/*
+ * Returns -EAGAIN if the target rank stopped and came back and the old
+ * session's caps are still being removed.  That is not waited for here,
+ * in the exporting MDS's dispatch: the caller keeps the exported cap
+ * until the target's IMPORT, and the work cleaning up the old session
+ * opens the target's session once it's done (or a later map, if the
+ * rank isn't back up by then), so that the IMPORT gets here.
+ */
 struct ceph_mds_session *
 ceph_mdsc_open_export_target_session(struct ceph_mds_client *mdsc, int target)
 {
 	struct ceph_mds_session *session;
-	struct ceph_client *cl = mdsc->fsc->client;
 
-	doutc(cl, "to mds%d\n", target);
+	doutc(mdsc->fsc->client, "to mds%d\n", target);
 
 	mutex_lock(&mdsc->mutex);
 	session = __open_export_target_session(mdsc, target);
+	if (session == ERR_PTR(-EAGAIN))
+		set_bit(target, mdsc->pending_targets);
 	mutex_unlock(&mdsc->mutex);
-
 	return session;
 }
 
@@ -1943,13 +2024,17 @@ static void cleanup_session_requests(struct ceph_mds_client *mdsc,
 			mapping_set_error(req->r_unsafe_dir->i_mapping, -EIO);
 		__unregister_request(mdsc, req);
 	}
-	/* zero r_attempts, so kick_requests() will re-send requests */
+	/*
+	 * zero r_attempts, so kick_requests() will re-send requests.  Match
+	 * the session, not the rank: it was unregistered before this, with
+	 * mdsc->mutex dropped since, and a new session of the same rank may
+	 * have sent requests meanwhile.
+	 */
 	p = rb_first(&mdsc->request_tree);
 	while (p) {
 		req = rb_entry(p, struct ceph_mds_request, r_node);
 		p = rb_next(p);
-		if (req->r_session &&
-		    req->r_session->s_mds == session->s_mds) {
+		if (req->r_session == session) {
 			req->r_attempts = 0;
 			/* its inode number goes with it, see __do_request() */
 			if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags) &&
@@ -3815,6 +3900,15 @@ static void __do_request(struct ceph_mds_client *mdsc,
 	/* get, open session */
 	session = __ceph_lookup_mds_session(mdsc, mds);
 	if (!session) {
+		if (test_bit(mds, mdsc->stopped_ranks)) {
+			if (async_may_bounce(req)) {
+				err = -EJUKEBOX;
+				goto finish;
+			}
+			doutc(cl, "mds%d stop cleanup pending, waiting\n", mds);
+			list_add(&req->r_wait, &mdsc->waiting_for_map);
+			return;
+		}
 		session = register_session(mdsc, mds);
 		if (IS_ERR(session)) {
 			err = PTR_ERR(session);
@@ -4232,6 +4326,12 @@ static void handle_reply(struct ceph_mds_session *session, struct ceph_msg *msg)
 	/* get request, session */
 	tid = le64_to_cpu(msg->hdr.tid);
 	mutex_lock(&mdsc->mutex);
+	/* closed since, under mdsc->mutex: the request is resent */
+	if (__mdsc_msg_stale(mdsc, session)) {
+		doutc(cl, "tid %llu from a closed connection, dropped\n", tid);
+		mutex_unlock(&mdsc->mutex);
+		return;
+	}
 	req = lookup_get_request(mdsc, tid);
 	if (!req) {
 		doutc(cl, "on unknown tid %llu\n", tid);
@@ -4477,6 +4577,12 @@ static void handle_forward(struct ceph_mds_client *mdsc,
 	fwd_seq = ceph_decode_32(&p);
 
 	mutex_lock(&mdsc->mutex);
+	/* closed since, under mdsc->mutex: the request is resent */
+	if (__mdsc_msg_stale(mdsc, session)) {
+		mutex_unlock(&mdsc->mutex);
+		doutc(cl, "forward tid %llu from a closed connection\n", tid);
+		return;
+	}
 	req = lookup_get_request(mdsc, tid);
 	if (!req) {
 		mutex_unlock(&mdsc->mutex);
@@ -4573,6 +4679,8 @@ static void handle_session(struct ceph_mds_session *session,
 	u64 seq, features = 0;
 	int wake = 0;
 	bool blocklisted = false;
+	bool need_reconnect;
+	int old_state;
 	u32 i;
 
 
@@ -4625,6 +4733,7 @@ static void handle_session(struct ceph_mds_session *session,
 
 		if (cap_auths_num && op != CEPH_SESSION_OPEN) {
 			WARN_ON_ONCE(op != CEPH_SESSION_OPEN);
+			cap_auths_num = 0;	/* none allocated */
 			goto skip_cap_auths;
 		}
 
@@ -4705,7 +4814,57 @@ static void handle_session(struct ceph_mds_session *session,
 
 skip_cap_auths:
 	mutex_lock(&mdsc->mutex);
-	if (op == CEPH_SESSION_OPEN) {
+	/*
+	 * Sent on a connection that check_new_map() closed (under
+	 * mdsc->mutex) after it was received: it's about the old daemon's
+	 * session, which the reconnect replaces.  A CLOSE or REJECT must
+	 * not cancel that reconnect, nor an OPEN mark the session open.
+	 */
+	if (ceph_con_dispatch_stale(&session->s_con)) {
+		mutex_unlock(&mdsc->mutex);
+		pr_info_client(cl, "mds%d dropping %s from a closed connection\n",
+			       mds, ceph_session_op_name(op));
+		goto fail;
+	}
+	if (op == CEPH_SESSION_CLOSE) {
+		ceph_get_mds_session(session);
+		__unregister_session(mdsc, session);
+	}
+	mutex_unlock(&mdsc->mutex);
+
+	mutex_lock(&session->s_mutex);
+
+	doutc(cl, "mds%d %s %p state %s seq %llu\n", mds,
+	      ceph_session_op_name(op), session,
+	      ceph_session_state_name(session->s_state), seq);
+
+	/*
+	 * check_new_map() sets NEED_RECONNECT and RESTARTING under
+	 * mdsc->mutex only: test and write s_state under it too, so a
+	 * message from the old connection can't mark the session open
+	 * right after the map closed that connection.
+	 */
+	mutex_lock(&mdsc->mutex);
+	/*
+	 * Closed since, by check_new_map() or by a reconnect (under
+	 * s_mutex): drop it, as above.  Not a CLOSE: the session is
+	 * unregistered already and must be cleaned up.
+	 */
+	if (op != CEPH_SESSION_CLOSE &&
+	    ceph_con_dispatch_stale(&session->s_con)) {
+		mutex_unlock(&mdsc->mutex);
+		mutex_unlock(&session->s_mutex);
+		pr_info_client(cl, "mds%d dropping %s from a closed connection\n",
+			       mds, ceph_session_op_name(op));
+		goto fail;
+	}
+	need_reconnect = test_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+				  &session->s_recover_flags);
+	/*
+	 * only now, so that a dropped message doesn't leave any of it; nor
+	 * an OPEN ignored below, before the owed reconnect
+	 */
+	if (op == CEPH_SESSION_OPEN && !need_reconnect) {
 		if (mdsc->s_cap_auths) {
 			for (i = 0; i < mdsc->s_cap_auths_num; i++) {
 				kfree(mdsc->s_cap_auths[i].match.gids);
@@ -4716,34 +4875,43 @@ static void handle_session(struct ceph_mds_session *session,
 		}
 		mdsc->s_cap_auths_num = cap_auths_num;
 		mdsc->s_cap_auths = cap_auths;
+		cap_auths_num = 0;
+		cap_auths = NULL;
 
 		session->s_features = features;
 		if (test_bit(CEPHFS_FEATURE_METRIC_COLLECT,
 			     &session->s_features))
 			ceph_metric_bind_session(mdsc, session);
 	}
-	if (op == CEPH_SESSION_CLOSE) {
-		ceph_get_mds_session(session);
-		__unregister_session(mdsc, session);
-	}
 	/* FIXME: this ttl calculation is generous */
 	session->s_ttl = jiffies + HZ*mdsc->mdsmap->m_session_autoclose;
-	mutex_unlock(&mdsc->mutex);
-
-	mutex_lock(&session->s_mutex);
-
-	doutc(cl, "mds%d %s %p state %s seq %llu\n", mds,
-	      ceph_session_op_name(op), session,
-	      ceph_session_state_name(session->s_state), seq);
-
-	if (session->s_state == CEPH_MDS_SESSION_HUNG) {
+	if (session->s_state == CEPH_MDS_SESSION_HUNG && !need_reconnect) {
 		session->s_state = CEPH_MDS_SESSION_OPEN;
 		pr_info_client(cl, "mds%d came back\n", session->s_mds);
 	}
+	old_state = session->s_state;
+	if (op == CEPH_SESSION_OPEN && !need_reconnect)
+		session->s_state = CEPH_MDS_SESSION_OPEN;
+	mutex_unlock(&mdsc->mutex);
 
 	switch (op) {
 	case CEPH_SESSION_OPEN:
-		if (session->s_state == CEPH_MDS_SESSION_RECONNECTING)
+		/*
+		 * A reconnect is still owed to this daemon, its caps not
+		 * sent: one from the old connection was dropped above, so
+		 * this is one the daemon sent on its own on the new one (for
+		 * caps another rank exported to us, say).  Keep the session
+		 * waiting for the reconnect, or for its failure to end the
+		 * session, instead of marking it open with caps the daemon
+		 * doesn't know of.  A forced close clears the bit: the OPEN
+		 * for the session it reopens is taken.
+		 */
+		if (need_reconnect) {
+			pr_info_client(cl, "mds%d stale OPEN, reconnect pending\n",
+				       session->s_mds);
+			break;
+		}
+		if (old_state == CEPH_MDS_SESSION_RECONNECTING)
 			pr_info_client(cl, "mds%d reconnect success\n",
 				       session->s_mds);
 
@@ -4752,11 +4920,10 @@ static void handle_session(struct ceph_mds_session *session,
 			ceph_subvolume_metrics_enable(&mdsc->subvol_metrics, true);
 		else
 			ceph_subvolume_metrics_enable(&mdsc->subvol_metrics, false);
-		if (session->s_state == CEPH_MDS_SESSION_OPEN) {
+		if (old_state == CEPH_MDS_SESSION_OPEN) {
 			pr_notice_client(cl, "mds%d is already opened\n",
 					 session->s_mds);
 		} else {
-			session->s_state = CEPH_MDS_SESSION_OPEN;
 			renewed_caps(mdsc, session, 0);
 			if (test_bit(CEPHFS_FEATURE_METRIC_COLLECT,
 				     &session->s_features))
@@ -4823,15 +4990,24 @@ static void handle_session(struct ceph_mds_session *session,
 		break;
 
 	case CEPH_SESSION_REJECT:
-		WARN_ON(session->s_state != CEPH_MDS_SESSION_OPENING &&
-			session->s_state != CEPH_MDS_SESSION_RECONNECTING);
-		if (session->s_state == CEPH_MDS_SESSION_RECONNECTING)
+		WARN_ON(old_state != CEPH_MDS_SESSION_OPENING &&
+			old_state != CEPH_MDS_SESSION_RECONNECTING);
+		if (old_state == CEPH_MDS_SESSION_RECONNECTING)
 			pr_info_client(cl, "mds%d reconnect rejected\n",
 				       session->s_mds);
 		else
 			pr_info_client(cl, "mds%d rejected session\n",
 				       session->s_mds);
-		session->s_state = CEPH_MDS_SESSION_REJECTED;
+		/*
+		 * A newer map closed the connection this came on, after the
+		 * check above, and wants a reconnect to the new daemon: that
+		 * one decides, as when the map waited for s_mutex.
+		 */
+		mutex_lock(&mdsc->mutex);
+		if (!test_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+			      &session->s_recover_flags))
+			session->s_state = CEPH_MDS_SESSION_REJECTED;
+		mutex_unlock(&mdsc->mutex);
 		cleanup_session_requests(mdsc, session);
 		remove_session_caps(session);
 		if (blocklisted)
@@ -4854,13 +5030,14 @@ static void handle_session(struct ceph_mds_session *session,
 	}
 	if (op == CEPH_SESSION_CLOSE)
 		ceph_put_mds_session(session);
-	return;
+	goto out;	/* an ignored OPEN's cap_auths */
 
 bad:
 	pr_err_client(cl, "corrupt message mds%d len %d\n", mds,
 		      (int)msg->front.iov_len);
 	ceph_msg_dump(msg);
 fail:
+out:
 	for (i = 0; i < cap_auths_num; i++) {
 		kfree(cap_auths[i].match.gids);
 		kfree(cap_auths[i].match.path);
@@ -5302,6 +5479,19 @@ static int encode_snap_realms(struct ceph_mds_client *mdsc,
 }
 
 
+/*
+ * Whether a failed reconnect may be tried again while the rank stays in
+ * @state, without a newer map: not after a failure that persists, nor
+ * too often while the MDS waits in up:reconnect.  Under mdsc->mutex.
+ */
+static bool reconnect_retry_in_state(struct ceph_mds_session *s, int state)
+{
+	if (test_bit(CEPH_MDS_SESSION_RECONNECT_FAILED, &s->s_recover_flags))
+		return false;
+	return state != CEPH_MDS_STATE_RECONNECT ||
+	       s->s_reconnect_nomem < CEPH_RECONNECT_NOMEM_RETRIES;
+}
+
 /*
  * If an MDS fails and recovers, clients need to reconnect in order to
  * reestablish shared state.  This includes all caps issued through
@@ -5311,12 +5501,26 @@ static int encode_snap_realms(struct ceph_mds_client *mdsc,
  * recovering MDS might have.
  *
  * This is a relatively heavyweight operation, but it's rare.
+ *
+ * @why: CEPH_MDS_SESSION_RECOVER_RECONNECT or _TARGET when the reconnect
+ * was decided on from an mdsmap, -1 otherwise.  For a map-driven one the
+ * decision is checked again here, under s_mutex and mdsc->mutex, against
+ * the current map: the map may have changed while we waited for s_mutex.
+ * Returns -EAGAIN when it no longer holds.
+ *
+ * A restarted rank is reconnected while CEPH_MDS_SESSION_NEED_RECONNECT
+ * is set, not by s_state: a session message that was already on its way
+ * from the old connection (an OPEN reply, say) can still set s_state
+ * once check_new_map() has closed that connection.
  */
 static int send_mds_reconnect(struct ceph_mds_client *mdsc,
-			      struct ceph_mds_session *session)
+			      struct ceph_mds_session *session, int why)
 {
 	struct ceph_entity_addr addr;
-	struct ceph_entity_addr *maddr;
+	bool was_needed = false, unregistered = false, stale;
+	struct dentry *root;
+	u32 epoch = 0;
+	int mds_state;
 	struct ceph_client *cl = mdsc->fsc->client;
 	struct ceph_msg *reply;
 	int mds = session->s_mds;
@@ -5329,19 +5533,27 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 
 	recon_state.pagelist = ceph_pagelist_alloc(GFP_NOFS);
 	if (!recon_state.pagelist)
-		goto fail_nopagelist;
+		goto fail_alloc;
 
 	reply = ceph_msg_new2(CEPH_MSG_CLIENT_RECONNECT, 0, 1, GFP_NOFS, false);
 	if (!reply)
-		goto fail_nomsg;
+		goto fail_alloc;
 
 	mutex_lock(&session->s_mutex);
 
-	/* Serialized by s_mutex against concurrent ceph_get_deleg_ino(). */
-	xa_destroy(&session->s_delegated_inos);
-	atomic_set(&session->s_num_deleg_inos, 0);
+	/*
+	 * s_mutex -> mdsc->mutex matches cleanup_session_requests() order.
+	 * check_new_map() writes s_state under mdsc->mutex only.
+	 */
+	mutex_lock(&mdsc->mutex);
 	if (session->s_state == CEPH_MDS_SESSION_CLOSED ||
 	    session->s_state == CEPH_MDS_SESSION_REJECTED) {
+		/* never reopened in place: don't retry it on every map */
+		clear_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+			  &session->s_recover_flags);
+		clear_bit(CEPH_MDS_SESSION_RECONNECT_FAILED,
+			  &session->s_recover_flags);
+		mutex_unlock(&mdsc->mutex);
 		pr_info_client(cl, "mds%d skipping reconnect, session %s\n",
 			       mds,
 			       ceph_session_state_name(session->s_state));
@@ -5350,9 +5562,6 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		err = -ESTALE;
 		goto fail_return;
 	}
-
-	/* s_mutex -> mdsc->mutex matches cleanup_session_requests() order. */
-	mutex_lock(&mdsc->mutex);
 	if (mds >= mdsc->max_sessions || mdsc->sessions[mds] != session) {
 		mutex_unlock(&mdsc->mutex);
 		pr_info_client(cl,
@@ -5363,23 +5572,48 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		err = -ENOENT;
 		goto fail_return;
 	}
-	/* the map may be replaced and freed once mdsc->mutex is dropped */
-	maddr = ceph_mdsmap_get_addr(mdsc->mdsmap, mds);
-	if (!maddr) {
+	mds_state = ceph_mdsmap_get_state(mdsc->mdsmap, mds);
+	/* a rank still in up:replay would deny it: wait for up:reconnect */
+	if ((why == CEPH_MDS_SESSION_RECOVER_RECONNECT &&
+	     (!test_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+			&session->s_recover_flags) ||
+	      mds_state < CEPH_MDS_STATE_RECONNECT)) ||
+	    /* an export target the new daemon hasn't heard from yet */
+	    (why == CEPH_MDS_SESSION_RECOVER_TARGET &&
+	     (mds_state != CEPH_MDS_STATE_RECONNECT ||
+	      (session->s_state != CEPH_MDS_SESSION_NEW &&
+	       session->s_state != CEPH_MDS_SESSION_OPENING))) ||
+	    /*
+	     * a peer reset of a connection that has been closed since:
+	     * whoever closed it reconnects
+	     */
+	    (why < 0 && ceph_con_dispatch_stale(&session->s_con)) ||
+	    mds_state < CEPH_MDS_STATE_RECONNECT) {
 		mutex_unlock(&mdsc->mutex);
-		pr_info_client(cl, "mds%d skipping reconnect, not in mdsmap\n",
-			       mds);
+		doutc(cl, "mds%d reconnect no longer wanted (%s, mds %s)\n",
+		      mds, ceph_session_state_name(session->s_state),
+		      ceph_mds_state_name(mds_state));
 		mutex_unlock(&session->s_mutex);
 		ceph_msg_put(reply);
-		err = -ENOENT;
+		err = -EAGAIN;
 		goto fail_return;
 	}
-	addr = *maddr;
+	/* the map may be replaced once mdsc->mutex is dropped */
+	addr = *ceph_mdsmap_get_addr(mdsc->mdsmap, mds);
+	epoch = mdsc->mdsmap->m_epoch;
+	/* this reconnects to the rank's current address */
+	was_needed = test_and_clear_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+					&session->s_recover_flags);
+	clear_bit(CEPH_MDS_SESSION_RECONNECT_FAILED, &session->s_recover_flags);
+	old_state = session->s_state;
+	session->s_state = CEPH_MDS_SESSION_RECONNECTING;
 	mutex_unlock(&mdsc->mutex);
 
+	/* Serialized by s_mutex against concurrent ceph_get_deleg_ino(). */
+	xa_destroy(&session->s_delegated_inos);
+	atomic_set(&session->s_num_deleg_inos, 0);
+
 	pr_info_client(cl, "mds%d reconnect start\n", mds);
-	old_state = session->s_state;
-	session->s_state = CEPH_MDS_SESSION_RECONNECTING;
 	session->s_seq = 0;
 
 	doutc(cl, "session %p state %s\n", session,
@@ -5401,12 +5635,45 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 	spin_unlock(&session->s_cap_lock);
 	dispose_cap_releases(mdsc, &dispose);
 
-	/* trim unused caps to reduce MDS's cache rejoin time */
-	if (mdsc->fsc->sb->s_root)
-		shrink_dcache_parent(mdsc->fsc->sb->s_root);
+	/*
+	 * trim unused caps to reduce MDS's cache rejoin time; not while
+	 * unmounting, when the work may run alongside generic_shutdown_super()
+	 */
+	root = READ_ONCE(mdsc->fsc->sb->s_root);
+	if (root && !READ_ONCE(mdsc->stopping))
+		shrink_dcache_parent(root);
 
-	ceph_con_close(&session->s_con);
-	ceph_con_open(&session->s_con, CEPH_ENTITY_TYPE_MDS, mds, &addr);
+	/*
+	 * check_new_map() doesn't wait for s_mutex: if a newer map moved
+	 * the rank meanwhile, don't open to the old address.  It has queued
+	 * the reconnect to the new one, or will once the rank is ready.
+	 */
+	err = 0;
+	mutex_lock(&mdsc->mutex);
+	if (mds >= mdsc->max_sessions || mdsc->sessions[mds] != session) {
+		unregistered = true;	/* meanwhile: don't reopen */
+		err = -ENOENT;
+	} else if (mds >= mdsc->mdsmap->possible_max_rank ||
+		 memcmp(&addr, ceph_mdsmap_get_addr(mdsc->mdsmap, mds),
+			sizeof(addr)))
+		err = -EAGAIN;
+	stale = err;
+	if (!stale) {
+		ceph_con_close(&session->s_con);
+		ceph_con_open(&session->s_con, CEPH_ENTITY_TYPE_MDS, mds,
+			      &addr);
+	}
+	mutex_unlock(&mdsc->mutex);
+	if (stale) {
+		if (err == -EAGAIN)
+			pr_info_client(cl, "mds%d moved during reconnect\n",
+				       mds);
+		spin_lock(&session->s_cap_lock);
+		session->s_cap_reconnect = 0;
+		spin_unlock(&session->s_cap_lock);
+		ceph_msg_put(reply);
+		goto fail_restore;
+	}
 
 	/* replay unsafe requests */
 	replay_unsafe_requests(mdsc, session);
@@ -5501,7 +5768,14 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 	mutex_unlock(&session->s_mutex);
 
 	mutex_lock(&mdsc->mutex);
+	session->s_reconnect_nomem = 0;
 	__wake_requests(mdsc, &session->s_waiting);
+	/* the rank went active while the reconnect was owed */
+	if (test_bit(CEPH_MDS_SESSION_RECOVER_ACTIVE,
+		     &session->s_recover_flags) &&
+	    mdsc->sessions[mds] == session)
+		queue_session_recover(session,
+				      CEPH_MDS_SESSION_RECOVER_ACTIVE);
 	mutex_unlock(&mdsc->mutex);
 
 	up_read(&mdsc->snap_rwsem);
@@ -5515,16 +5789,95 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 fail:
 	ceph_msg_put(reply);
 	up_read(&mdsc->snap_rwsem);
+fail_restore:
 	/*
 	 * Restore prior session state so map-driven reconnect logic
 	 * (check_new_map) can retry.  Without this, a transient build
 	 * failure strands the session in RECONNECTING indefinitely.
 	 */
-	session->s_state = old_state;
+	mutex_lock(&mdsc->mutex);
+	/* unregistered meanwhile: whoever did it set the final state */
+	if (mds >= mdsc->max_sessions || mdsc->sessions[mds] != session)
+		unregistered = true;
+	if (was_needed && !unregistered)
+		set_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+			&session->s_recover_flags);
+	/*
+	 * Short of memory may pass; anything else, such as too many caps
+	 * or realms for the messages the MDS takes, stays so: retry that
+	 * only when the rank moves on, as before, not on every map or
+	 * tick.  A move during the build (-EAGAIN) is no failure.
+	 */
+	if ((was_needed || why == CEPH_MDS_SESSION_RECOVER_TARGET) &&
+	    !unregistered && err != -EAGAIN) {
+		if (err == -ENOMEM)
+			session->s_reconnect_nomem++;
+		else
+			set_bit(CEPH_MDS_SESSION_RECONNECT_FAILED,
+				&session->s_recover_flags);
+	}
+	/*
+	 * check_new_map() writes s_state under mdsc->mutex only: a newer
+	 * address change may have set RESTARTING meanwhile, keep it.
+	 */
+	if (!unregistered) {
+		if (test_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+			     &session->s_recover_flags))
+			session->s_state = CEPH_MDS_SESSION_RESTARTING;
+		/*
+		 * an open that was on its way went with the connection:
+		 * nothing is sent now, so it's to be opened again
+		 */
+		else if (!stale && old_state == CEPH_MDS_SESSION_OPENING)
+			session->s_state = CEPH_MDS_SESSION_NEW;
+		else
+			session->s_state = old_state;
+	}
+	/*
+	 * check_new_map() doesn't queue a reconnect for the maps it
+	 * handled while we were at it, as the bit was clear: retry for
+	 * them now rather than wait for the next one.  Without a newer
+	 * map, delayed_work() retries while the rank is in up:reconnect.
+	 * After a failure that stays, only if the rank moved on meanwhile;
+	 * a move to a new address has queued it already.
+	 */
+	if (was_needed && !unregistered && mdsc->mdsmap->m_epoch != epoch &&
+	    ceph_mdsmap_get_state(mdsc->mdsmap, mds) >=
+	    CEPH_MDS_STATE_RECONNECT &&
+	    (ceph_mdsmap_get_state(mdsc->mdsmap, mds) != mds_state ||
+	     reconnect_retry_in_state(session, mds_state)))
+		queue_session_recover(session,
+				      CEPH_MDS_SESSION_RECOVER_RECONNECT);
+	mutex_unlock(&mdsc->mutex);
 	mutex_unlock(&session->s_mutex);
-fail_nomsg:
 	ceph_pagelist_release(recon_state.pagelist);
-fail_nopagelist:
+	if (err != -EAGAIN && err != -ENOENT)
+		pr_err_client(cl, "error %d preparing reconnect for mds%d\n",
+			      err, mds);
+	return err;
+
+fail_alloc:
+	/*
+	 * Nothing has been changed yet: count it as a failure short of
+	 * memory later on, so that an owed reconnect is retried the same
+	 * way, an export target's too (its session stays OPENING).
+	 */
+	mutex_lock(&mdsc->mutex);
+	if (mds < mdsc->max_sessions && mdsc->sessions[mds] == session &&
+	    (why == CEPH_MDS_SESSION_RECOVER_TARGET ||
+	     test_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+		      &session->s_recover_flags))) {
+		/*
+		 * This says nothing of whether the reconnect can be built:
+		 * forget a failure that stays, or nothing would retry it.
+		 */
+		clear_bit(CEPH_MDS_SESSION_RECONNECT_FAILED,
+			  &session->s_recover_flags);
+		session->s_reconnect_nomem++;
+	}
+	mutex_unlock(&mdsc->mutex);
+	if (recon_state.pagelist)
+		ceph_pagelist_release(recon_state.pagelist);
 	pr_err_client(cl, "error %d preparing reconnect for mds%d\n",
 		      err, mds);
 	return err;
@@ -6015,12 +6368,222 @@ int ceph_mdsc_schedule_reset(struct ceph_mds_client *mdsc,
 	return 0;
 }
 
+/* Is @mds an export target of some rank in @map, and in up:reconnect? */
+static bool __is_export_target_in_reconnect(struct ceph_mdsmap *map, int mds)
+{
+	int i, j;
+
+	if (!map->m_info ||
+	    ceph_mdsmap_get_state(map, mds) != CEPH_MDS_STATE_RECONNECT)
+		return false;
+	for (i = 0; i < map->possible_max_rank; i++)
+		for (j = 0; j < map->m_info[i].num_export_targets; j++)
+			if (map->m_info[i].export_targets[j] == mds)
+				return true;
+	return false;
+}
+
+/*
+ * Run the recovery steps that check_new_map() decided on for a session.
+ *
+ * check_new_map() runs in the monitor client's dispatch, and all the
+ * steps need s_mutex, which may be held for a long time: by a session
+ * message handler, a cap walk or anything else that serializes on the
+ * session.
+ * While the dispatch waits for it, nothing else gets in from the
+ * monitor: later mdsmaps, osdmaps and the keepalive acks queue behind
+ * it.  The monitor session then times out, and the hunt for a new
+ * monitor cannot start either, as it reuses the connection whose work
+ * is the blocked dispatch.  The client misses the rank's up:reconnect,
+ * and the MDS evicts and blocklists it.
+ *
+ * So the dispatch only queues the steps; they are done here instead.
+ */
+static void ceph_session_recover_work(struct work_struct *work)
+{
+	struct ceph_mds_session *s =
+		container_of(work, struct ceph_mds_session, s_recover_work);
+	struct ceph_mds_client *mdsc = s->s_mdsc;
+	struct ceph_client *cl = mdsc->fsc->client;
+	int mds = s->s_mds;
+	bool reconnect, target, active;
+	bool pending, in_reconnect;
+	int rc, state;
+
+	/*
+	 * check_new_map() has unregistered the session of a stopped rank:
+	 * drop its requests and caps, then resend the requests elsewhere.
+	 * Done even when unmounting, as check_new_map() used to.
+	 */
+	if (test_and_clear_bit(CEPH_MDS_SESSION_RECOVER_STOPPED,
+			       &s->s_recover_flags)) {
+		mutex_lock(&s->s_mutex);
+		cleanup_session_requests(mdsc, s);
+		remove_session_caps(s);
+		mutex_unlock(&s->s_mutex);
+
+		/*
+		 * The requests woken by the map may have parked on
+		 * waiting_for_map again, still pointed here by these caps.
+		 */
+		mutex_lock(&mdsc->mutex);
+		clear_bit(mds, mdsc->stopped_ranks);
+		kick_requests(mdsc, mds);
+		__wake_requests(mdsc, &mdsc->waiting_for_map);
+		/*
+		 * check_new_map() could not open it as an export target, nor
+		 * could a cap export deferred until this is done.
+		 */
+		/*
+		 * Not while the rank replays: check_new_map() retries the
+		 * pending one once it reaches up:reconnect.
+		 */
+		state = ceph_mdsmap_get_state(mdsc->mdsmap, mds);
+		pending = test_bit(mds, mdsc->pending_targets) &&
+			  state >= CEPH_MDS_STATE_RECONNECT;
+		in_reconnect = __is_export_target_in_reconnect(mdsc->mdsmap,
+							       mds);
+		if (pending || in_reconnect) {
+			struct ceph_mds_session *ts;
+
+			ts = __open_pending_target(mdsc, mds);
+			/*
+			 * Reconnect only an export target the map names: a
+			 * cap export alone says the rank was active then.
+			 * check_new_map() reconnects a pending one the rank
+			 * of which a map it has just got shows in
+			 * up:reconnect.  That map is only newer than the one
+			 * before it: if it lags the export, the active daemon
+			 * denies the reconnect, as it did before.
+			 */
+			if (!IS_ERR(ts)) {
+				if (in_reconnect &&
+				    reconnect_retry_in_state(ts, state))
+					queue_session_recover(ts,
+						CEPH_MDS_SESSION_RECOVER_TARGET);
+				ceph_put_mds_session(ts);
+			}
+		}
+		mutex_unlock(&mdsc->mutex);
+		goto out;
+	}
+
+	reconnect = test_and_clear_bit(CEPH_MDS_SESSION_RECOVER_RECONNECT,
+				       &s->s_recover_flags);
+	target = test_and_clear_bit(CEPH_MDS_SESSION_RECOVER_TARGET,
+				    &s->s_recover_flags);
+	active = test_and_clear_bit(CEPH_MDS_SESSION_RECOVER_ACTIVE,
+				    &s->s_recover_flags);
+
+	mutex_lock(&mdsc->mutex);
+	if (mds >= mdsc->max_sessions || mdsc->sessions[mds] != s) {
+		mutex_unlock(&mdsc->mutex);
+		doutc(cl, "mds%d session unregistered, skipping\n", mds);
+		goto out;
+	}
+	mutex_unlock(&mdsc->mutex);
+
+	/*
+	 * send_mds_reconnect() checks again, under s_mutex and mdsc->mutex,
+	 * that the reconnect is still wanted: a newer map, or a peer reset
+	 * that reconnected meanwhile, may have made it moot.  A newer map
+	 * that wants one again queues us again.
+	 */
+	rc = -EAGAIN;
+	if (reconnect)
+		rc = send_mds_reconnect(mdsc, s,
+					CEPH_MDS_SESSION_RECOVER_RECONNECT);
+	/* a restarted rank's session is reconnected above, not twice */
+	if ((!reconnect || rc == -EAGAIN) && target)
+		rc = send_mds_reconnect(mdsc, s,
+					CEPH_MDS_SESSION_RECOVER_TARGET);
+	/*
+	 * An export target left unopened for its reconnect, which came
+	 * too late or failed: once the daemon is past up:reconnect, open
+	 * it instead.  While it is in up:reconnect, delayed_work() retries
+	 * the reconnect.
+	 */
+	if (target && rc && rc != -ESTALE && rc != -ENOENT) {
+		mutex_lock(&mdsc->mutex);
+		if (mds < mdsc->max_sessions && mdsc->sessions[mds] == s &&
+		    s->s_state == CEPH_MDS_SESSION_NEW &&
+		    ceph_mdsmap_get_state(mdsc->mdsmap, mds) >
+		    CEPH_MDS_STATE_RECONNECT)
+			__open_session(mdsc, s);
+		mutex_unlock(&mdsc->mutex);
+	}
+	if (rc && rc != -EAGAIN && rc != -ESTALE && rc != -ENOENT)
+		pr_warn_client(cl, "mds%d reconnect failed: %d\n", mds, rc);
+
+	if (active) {
+		mutex_lock(&s->s_mutex);
+		mutex_lock(&mdsc->mutex);
+		/*
+		 * Still owed a reconnect (a newer failover, or the one above
+		 * failed): the flushes go out after it, on its run.
+		 */
+		if (test_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+			     &s->s_recover_flags)) {
+			set_bit(CEPH_MDS_SESSION_RECOVER_ACTIVE,
+				&s->s_recover_flags);
+			mutex_unlock(&mdsc->mutex);
+			mutex_unlock(&s->s_mutex);
+			goto out;
+		}
+		/*
+		 * Or a newer map took the rank down again (the bit was
+		 * cleared there, but we had taken it already): it is queued
+		 * again when the rank is back.
+		 */
+		if (mds >= mdsc->max_sessions || mdsc->sessions[mds] != s ||
+		    ceph_mdsmap_get_state(mdsc->mdsmap, mds) <
+		    CEPH_MDS_STATE_ACTIVE) {
+			mutex_unlock(&mdsc->mutex);
+			mutex_unlock(&s->s_mutex);
+			goto out;
+		}
+		ceph_kick_flushing_caps(mdsc, s);
+		mutex_unlock(&mdsc->mutex);
+		/* the cap iterator needs s_mutex */
+		wake_up_session_caps(s, RECONNECT);
+		mutex_unlock(&s->s_mutex);
+	}
+
+out:
+	ceph_put_mds_session(s);
+}
+
+/*
+ * Queue @what for ceph_session_recover_work().  Called under mdsc->mutex,
+ * with @s registered.
+ */
+static void queue_session_recover(struct ceph_mds_session *s, int what)
+{
+	struct ceph_mds_client *mdsc = s->s_mdsc;
+
+	lockdep_assert_held(&mdsc->mutex);
+	/*
+	 * Only a stopped rank's cleanup runs for an unregistered session;
+	 * ceph_mdsc_close_sessions() relies on that to flush them all.
+	 */
+	if (what != CEPH_MDS_SESSION_RECOVER_STOPPED &&
+	    (s->s_mds >= mdsc->max_sessions ||
+	     mdsc->sessions[s->s_mds] != s))
+		return;
+	set_bit(what, &s->s_recover_flags);
+	if (mdsc->recover_stopped)
+		return;
+	ceph_get_mds_session(s);
+	if (!queue_work(mdsc->recover_wq, &s->s_recover_work))
+		ceph_put_mds_session(s);
+}
 
 /*
  * compare old and new mdsmaps, kicking requests
  * and closing out old connections as necessary
  *
- * called under mdsc->mutex.
+ * called under mdsc->mutex.  This runs in the monitor client's dispatch:
+ * don't take s_mutex here, see ceph_session_recover_work().
  */
 static void check_new_map(struct ceph_mds_client *mdsc,
 			  struct ceph_mdsmap *newmap,
@@ -6028,6 +6591,7 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 {
 	int i, j, err;
 	int oldstate, newstate;
+	bool moved;
 	struct ceph_mds_session *s;
 	unsigned long targets[DIV_ROUND_UP(CEPH_MAX_MDS, sizeof(unsigned long))] = {0};
 	struct ceph_client *cl = mdsc->fsc->client;
@@ -6056,59 +6620,69 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 		      ceph_session_state_name(s->s_state));
 
 		if (i >= newmap->possible_max_rank) {
-			/* force close session for stopped mds */
+			/*
+			 * Force close the session of a stopped mds.  Its
+			 * requests and caps are cleaned up under s_mutex,
+			 * in ceph_session_recover_work().
+			 */
 			ceph_get_mds_session(s);
+			set_bit(i, mdsc->stopped_ranks);
+			queue_session_recover(s,
+					CEPH_MDS_SESSION_RECOVER_STOPPED);
 			__unregister_session(mdsc, s);
 			__wake_requests(mdsc, &s->s_waiting);
-			mutex_unlock(&mdsc->mutex);
-
-			mutex_lock(&s->s_mutex);
-			cleanup_session_requests(mdsc, s);
-			remove_session_caps(s);
-			mutex_unlock(&s->s_mutex);
-
 			ceph_put_mds_session(s);
-
-			mutex_lock(&mdsc->mutex);
-			kick_requests(mdsc, i);
 			continue;
 		}
 
-		if (memcmp(ceph_mdsmap_get_addr(oldmap, i),
-			   ceph_mdsmap_get_addr(newmap, i),
-			   sizeof(struct ceph_entity_addr))) {
-			/* just close it */
-			ceph_get_mds_session(s);
-			mutex_unlock(&mdsc->mutex);
-			mutex_lock(&s->s_mutex);
-			mutex_lock(&mdsc->mutex);
-			ceph_put_mds_session(s);
+		moved = memcmp(ceph_mdsmap_get_addr(oldmap, i),
+			       ceph_mdsmap_get_addr(newmap, i),
+			       sizeof(struct ceph_entity_addr));
+		if (moved) {
+			/*
+			 * Just close it.  The connection has its own mutex,
+			 * and whatever is sent on it once it is closed is
+			 * dropped, so this needs no s_mutex.
+			 */
 			ceph_con_close(&s->s_con);
-			mutex_unlock(&s->s_mutex);
 			s->s_state = CEPH_MDS_SESSION_RESTARTING;
-		} else if (oldstate == newstate) {
-			continue;  /* nothing new with this mds */
+			set_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+				&s->s_recover_flags);
+			/* a new daemon: a failure may not repeat with it */
+			clear_bit(CEPH_MDS_SESSION_RECONNECT_FAILED,
+				  &s->s_recover_flags);
+			s->s_reconnect_nomem = 0;
+			/*
+			 * A pending "gone active" was for the old daemon: the
+			 * new one queues its own once it gets there.
+			 */
+			clear_bit(CEPH_MDS_SESSION_RECOVER_ACTIVE,
+				  &s->s_recover_flags);
 		}
 
 		/*
-		 * send reconnect?
+		 * send reconnect?  After a failed attempt, retry it only when
+		 * the rank moves on (as before) or still waits for it in
+		 * up:reconnect: a failure that persists must not turn into a
+		 * reconnect on every map.  Only a failure for want of
+		 * memory is retried in the same state.
 		 */
-		if (s->s_state == CEPH_MDS_SESSION_RESTARTING &&
-		    newstate >= CEPH_MDS_STATE_RECONNECT) {
-			int rc;
-
-			ceph_get_mds_session(s);
-			mutex_unlock(&mdsc->mutex);
+		if (oldstate != newstate)
+			s->s_reconnect_nomem = 0;
+		if (test_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+			     &s->s_recover_flags) &&
+		    newstate >= CEPH_MDS_STATE_RECONNECT &&
+		    (moved || oldstate != newstate ||
+		     (newstate == CEPH_MDS_STATE_RECONNECT &&
+		      reconnect_retry_in_state(s, newstate)))) {
 			clear_bit(i, targets);
-			rc = send_mds_reconnect(mdsc, s);
-			if (rc)
-				pr_warn_client(cl,
-					       "mds%d reconnect failed: %d\n",
-					       i, rc);
-			mutex_lock(&mdsc->mutex);
-			ceph_put_mds_session(s);
+			queue_session_recover(s,
+					CEPH_MDS_SESSION_RECOVER_RECONNECT);
 		}
 
+		if (oldstate == newstate)
+			continue;  /* nothing new with this mds */
+
 		/*
 		 * kick request on any mds that has gone active.
 		 */
@@ -6119,14 +6693,9 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 				pr_info_client(cl, "mds%d recovery completed\n",
 					       s->s_mds);
 			kick_requests(mdsc, i);
-			ceph_get_mds_session(s);
-			mutex_unlock(&mdsc->mutex);
-			mutex_lock(&s->s_mutex);
-			mutex_lock(&mdsc->mutex);
-			ceph_put_mds_session(s);
-			ceph_kick_flushing_caps(mdsc, s);
-			wake_up_session_caps(s, RECONNECT);
-			mutex_unlock(&s->s_mutex);
+			/* kick the flushing caps after the reconnect */
+			queue_session_recover(s,
+					CEPH_MDS_SESSION_RECOVER_ACTIVE);
 		}
 	}
 
@@ -6163,21 +6732,38 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 			s = __open_export_target_session(mdsc, i);
 			if (IS_ERR(s)) {
 				err = PTR_ERR(s);
-				pr_err_client(cl,
-					      "failed to open export target session, err %d\n",
-					      err);
+				if (err != -EAGAIN && err != -ESHUTDOWN)
+					pr_err_client(cl,
+						      "failed to open export target session, err %d\n",
+						      err);
 				continue;
 			}
 		}
-		doutc(cl, "send reconnect to export target mds.%d\n", i);
-		mutex_unlock(&mdsc->mutex);
-		err = send_mds_reconnect(mdsc, s);
-		if (err)
-			pr_warn_client(cl,
-				       "mds%d export target reconnect failed: %d\n",
-				       i, err);
+		/* after a failed one, as for a restarted rank above */
+		if (reconnect_retry_in_state(s, newstate)) {
+			doutc(cl, "send reconnect to export target mds.%d\n",
+			      i);
+			queue_session_recover(s,
+					      CEPH_MDS_SESSION_RECOVER_TARGET);
+		}
+		ceph_put_mds_session(s);
+	}
+
+	/* deferred cap exports whose target couldn't be opened yet */
+	for_each_set_bit(i, mdsc->pending_targets, CEPH_MAX_MDS) {
+		newstate = ceph_mdsmap_get_state(newmap, i);
+		if (test_bit(i, mdsc->stopped_ranks) ||
+		    newstate < CEPH_MDS_STATE_RECONNECT)
+			continue;
+		s = __open_pending_target(mdsc, i);
+		if (IS_ERR(s))
+			continue;
+		/* the new daemon waits for our reconnect, not an open */
+		if (newstate == CEPH_MDS_STATE_RECONNECT &&
+		    reconnect_retry_in_state(s, newstate))
+			queue_session_recover(s,
+					      CEPH_MDS_SESSION_RECOVER_TARGET);
 		ceph_put_mds_session(s);
-		mutex_lock(&mdsc->mutex);
 	}
 
 	for (i = 0; i < newmap->possible_max_rank && i < mdsc->max_sessions; i++) {
@@ -6474,6 +7060,37 @@ static void delayed_work(struct work_struct *work)
 		if (!s)
 			continue;
 
+		/*
+		 * a reconnect that failed without a newer map to retry it;
+		 * only while the MDS waits for it, a failure that persists
+		 * must not turn into a reconnect every tick: only one that
+		 * was short of memory, a few times
+		 */
+		if (test_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+			     &s->s_recover_flags) &&
+		    ceph_mdsmap_get_state(mdsc->mdsmap, i) ==
+		    CEPH_MDS_STATE_RECONNECT &&
+		    reconnect_retry_in_state(s, CEPH_MDS_STATE_RECONNECT))
+			queue_session_recover(s,
+					CEPH_MDS_SESSION_RECOVER_RECONNECT);
+		/*
+		 * a session left unopened: by an export target's reconnect
+		 * that failed (retry it if that was short of memory, while
+		 * the rank is in up:reconnect; still OPENING if it failed
+		 * before anything was changed), or by an open short of
+		 * memory: open it once the rank is past up:reconnect
+		 */
+		if ((s->s_state == CEPH_MDS_SESSION_NEW &&
+		     ceph_mdsmap_get_state(mdsc->mdsmap, i) >
+		     CEPH_MDS_STATE_RECONNECT) ||
+		    ((s->s_state == CEPH_MDS_SESSION_NEW ||
+		      s->s_state == CEPH_MDS_SESSION_OPENING) &&
+		     ceph_mdsmap_get_state(mdsc->mdsmap, i) ==
+		     CEPH_MDS_STATE_RECONNECT && s->s_reconnect_nomem &&
+		     reconnect_retry_in_state(s, CEPH_MDS_STATE_RECONNECT)))
+			queue_session_recover(s,
+					CEPH_MDS_SESSION_RECOVER_TARGET);
+
 		if (!check_session_state(s)) {
 			ceph_put_mds_session(s);
 			continue;
@@ -6541,6 +7158,12 @@ int ceph_mdsc_init(struct ceph_fs_client *fsc)
 	spin_lock_init(&mdsc->snap_empty_lock);
 	mdsc->request_tree = RB_ROOT;
 	INIT_DELAYED_WORK(&mdsc->delayed_work, delayed_work);
+	mdsc->recover_wq = alloc_workqueue("ceph-mds-recover",
+					   WQ_UNBOUND | WQ_MEM_RECLAIM, 0);
+	if (!mdsc->recover_wq) {
+		err = -ENOMEM;
+		goto err_mdsmap;
+	}
 	mdsc->last_renew_caps = jiffies;
 	INIT_LIST_HEAD(&mdsc->cap_delay_list);
 	INIT_LIST_HEAD(&mdsc->cap_idle_delay_list);
@@ -6598,6 +7221,8 @@ int ceph_mdsc_init(struct ceph_fs_client *fsc)
 err_metric:
 	ceph_metric_destroy(&mdsc->metric);
 err_mdsmap:
+	if (mdsc->recover_wq)
+		destroy_workqueue(mdsc->recover_wq);
 	kfree(mdsc->mdsmap);
 err_mdsc:
 	kfree(mdsc);
@@ -6858,7 +7483,7 @@ int ceph_mds_check_access(struct ceph_mds_client *mdsc, char *tpath, int mask)
 void ceph_mdsc_pre_umount(struct ceph_mds_client *mdsc)
 {
 	doutc(mdsc->fsc->client, "begin\n");
-	mdsc->stopping = CEPH_MDSC_STOPPING_BEGIN;
+	WRITE_ONCE(mdsc->stopping, CEPH_MDSC_STOPPING_BEGIN);
 
 	ceph_mdsc_iterate_sessions(mdsc, send_flush_mdlog, true);
 	ceph_mdsc_iterate_sessions(mdsc, lock_unlock_session, false);
@@ -6870,6 +7495,11 @@ void ceph_mdsc_pre_umount(struct ceph_mds_client *mdsc)
 	 * their inode/dcache refs
 	 */
 	ceph_msgr_flush();
+	/*
+	 * and for the session recovery queued so far: a run that started
+	 * before mdsc->stopping was set may be shrinking the dcache
+	 */
+	flush_workqueue(mdsc->recover_wq);
 
 	ceph_cleanup_quotarealms_inodes(mdsc);
 	doutc(mdsc->fsc->client, "done\n");
@@ -6999,6 +7629,8 @@ void ceph_mdsc_close_sessions(struct ceph_mds_client *mdsc)
 
 	/* close sessions */
 	mutex_lock(&mdsc->mutex);
+	/* a map, request or cap export must not register new ones now */
+	mdsc->sessions_closed = true;
 	for (i = 0; i < mdsc->max_sessions; i++) {
 		session = __ceph_lookup_mds_session(mdsc, i);
 		if (!session)
@@ -7036,6 +7668,13 @@ void ceph_mdsc_close_sessions(struct ceph_mds_client *mdsc)
 	WARN_ON(!list_empty(&mdsc->cap_idle_delay_list));
 	mutex_unlock(&mdsc->mutex);
 
+	/*
+	 * No session is registered now, so no recover work is queued but
+	 * a stopped rank's cleanup: let those drop their caps (and inode
+	 * references) before the superblock goes.
+	 */
+	flush_workqueue(mdsc->recover_wq);
+
 	ceph_cleanup_snapid_map(mdsc);
 	ceph_cleanup_global_and_empty_realms(mdsc);
 
@@ -7069,6 +7708,22 @@ void ceph_mdsc_force_umount(struct ceph_mds_client *mdsc)
 		if (session->s_state == CEPH_MDS_SESSION_CLOSING) {
 			cleanup_session_requests(mdsc, session);
 			remove_session_caps(session);
+			/*
+			 * Nothing is left to reconnect: the session is to be
+			 * opened anew, and the OPEN for that must not be
+			 * ignored, nor a reconnect sent.  Unless a new map
+			 * has moved the rank meanwhile (RESTARTING): that
+			 * daemon is owed one.
+			 */
+			mutex_lock(&mdsc->mutex);
+			if (session->s_state == CEPH_MDS_SESSION_CLOSING) {
+				clear_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+					  &session->s_recover_flags);
+				clear_bit(CEPH_MDS_SESSION_RECONNECT_FAILED,
+					  &session->s_recover_flags);
+				session->s_reconnect_nomem = 0;
+			}
+			mutex_unlock(&mdsc->mutex);
 		}
 		mutex_unlock(&session->s_mutex);
 		ceph_put_mds_session(session);
@@ -7120,6 +7775,16 @@ void ceph_mdsc_destroy(struct ceph_fs_client *fsc)
 	if (!mdsc)
 		return;
 
+	/*
+	 * Drain the session recovery check_new_map() queued; the monitor
+	 * can still deliver a map, and a failed reconnect requeues itself,
+	 * so stop the queueing first.  Before the messenger flush: a
+	 * recovery run may open a connection.
+	 */
+	mutex_lock(&mdsc->mutex);
+	mdsc->recover_stopped = true;
+	mutex_unlock(&mdsc->mutex);
+	destroy_workqueue(mdsc->recover_wq);
 	/* flush out any connection work with references to us */
 	ceph_msgr_flush();
 	/* and the OSD request callbacks that update our metrics */
@@ -7335,8 +8000,8 @@ static void mds_peer_reset(struct ceph_connection *con)
 	 * RECONNECT replies with CLOSE and handle_session() closes the
 	 * session so that new requests open a fresh one.
 	 */
-	rc = send_mds_reconnect(mdsc, s);
-	if (rc && rc != -ESTALE && rc != -ENOENT)
+	rc = send_mds_reconnect(mdsc, s, -1);
+	if (rc && rc != -ESTALE && rc != -ENOENT && rc != -EAGAIN)
 		pr_warn_client(mdsc->fsc->client,
 			       "mds%d reconnect failed: %d\n", s->s_mds, rc);
 }
@@ -7355,6 +8020,13 @@ static void mds_dispatch(struct ceph_connection *con, struct ceph_msg *msg)
 		mutex_unlock(&mdsc->mutex);
 		goto out;
 	}
+	/* from a connection closed for a reconnect since it was received */
+	if (__mdsc_msg_stale(mdsc, s)) {
+		doutc(cl, "dropping tid %llu from a closed connection, mds%d\n",
+		      le64_to_cpu(msg->hdr.tid), s->s_mds);
+		mutex_unlock(&mdsc->mutex);
+		goto out;
+	}
 	mutex_unlock(&mdsc->mutex);
 
 	switch (type) {
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index 8ad7ac4af78b..0087a904113f 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -301,8 +301,43 @@ struct ceph_mds_session {
 	struct list_head  s_unsafe;   /* unsafe requests */
 	struct xarray	  s_delegated_inos;
 	atomic_t	  s_num_deleg_inos;
+
+	/* recovery steps check_new_map() leaves to s_recover_work */
+	unsigned long     s_recover_flags;
+	/* reconnects short of memory in this rank state, under mdsc->mutex */
+	unsigned int      s_reconnect_nomem;
+	struct work_struct s_recover_work;
 };
 
+/* s_recover_flags bits */
+#define CEPH_MDS_SESSION_RECOVER_RECONNECT	0 /* reconnect a restarted rank */
+#define CEPH_MDS_SESSION_RECOVER_TARGET		1 /* reconnect an export target */
+#define CEPH_MDS_SESSION_RECOVER_ACTIVE		2 /* the rank went active */
+#define CEPH_MDS_SESSION_RECOVER_STOPPED	3 /* the rank was stopped */
+/*
+ * Not a step but a state: the rank's address changed and no reconnect
+ * to the new address has been started yet.  Changed under mdsc->mutex.
+ * Unlike s_state, which a message still in flight on the old connection
+ * can change, only check_new_map(), send_mds_reconnect() and a forced
+ * close touch it.
+ */
+#define CEPH_MDS_SESSION_NEED_RECONNECT		4
+/*
+ * The last reconnect (owed or to an export target) failed in a way that
+ * retrying in the same rank state won't fix: too many caps and realms
+ * for the messages the MDS takes (-ENOSPC), a path that can't be built,
+ * ...: retry it only when the rank moves on, not on every map or tick.
+ * Changed under mdsc->mutex, like NEED_RECONNECT.
+ */
+#define CEPH_MDS_SESSION_RECONNECT_FAILED	5
+
+/*
+ * Every reconnect attempt resends unsafe requests and cap flushes, which
+ * keeps an MDS in up:reconnect waiting: retry one short of memory only so
+ * many times there.
+ */
+#define CEPH_RECONNECT_NOMEM_RETRIES		3
+
 /*
  * modes of choosing which MDS to send a request to
  */
@@ -541,6 +576,19 @@ struct ceph_mds_client {
 						 excluding setfilelock requests */
 	struct rb_root         request_tree;  /* pending mds requests */
 	struct delayed_work    delayed_work;  /* delayed work */
+
+	/* runs each session's s_recover_work; WQ_MEM_RECLAIM like ceph-msgr */
+	struct workqueue_struct *recover_wq;
+	bool                    recover_stopped; /* under mutex: queue no more */
+	/*
+	 * Under mutex: stopped ranks whose old session still holds caps,
+	 * until its s_recover_work has removed them.  No new session to
+	 * such a rank: ceph_add_cap() would move an old cap onto it.
+	 */
+	unsigned long           stopped_ranks[BITS_TO_LONGS(CEPH_MAX_MDS)];
+	/* export targets to open once their stopped_ranks bit clears */
+	unsigned long           pending_targets[BITS_TO_LONGS(CEPH_MAX_MDS)];
+	bool                    sessions_closed; /* no new sessions */
 	unsigned long    last_renew_caps;  /* last time we renewed our caps */
 	struct list_head cap_delay_list;   /* caps with delayed release */
 	struct list_head cap_idle_delay_list;  /* caps of closed files */
@@ -635,6 +683,7 @@ int ceph_mdsc_wait_for_reset(struct ceph_mds_client *mdsc);
 
 extern int ceph_mdsc_init(struct ceph_fs_client *fsc);
 extern void ceph_mdsc_close_sessions(struct ceph_mds_client *mdsc);
+extern bool ceph_mdsc_msg_stale(struct ceph_mds_session *session);
 extern void ceph_mdsc_force_umount(struct ceph_mds_client *mdsc);
 extern void ceph_mdsc_destroy(struct ceph_fs_client *fsc);
 
diff --git a/fs/ceph/super.c b/fs/ceph/super.c
index 1d6400b5fb30..cb76ed2b092b 100644
--- a/fs/ceph/super.c
+++ b/fs/ceph/super.c
@@ -1608,6 +1608,15 @@ bool ceph_inc_mds_stopping_blocker(struct ceph_mds_client *mdsc,
 				   struct ceph_mds_session *session)
 {
 	mutex_lock(&session->s_mutex);
+	/*
+	 * A message from the old daemon's connection, closed for a reconnect
+	 * while we waited for s_mutex: the reconnect restarted the sequence
+	 * and reported the state without it.  Drop it.
+	 */
+	if (ceph_mdsc_msg_stale(session)) {
+		mutex_unlock(&session->s_mutex);
+		return false;
+	}
 	inc_session_sequence(session);
 	mutex_unlock(&session->s_mutex);
 
@@ -1678,7 +1687,7 @@ static void ceph_kill_sb(struct super_block *s)
 	}
 
 	spin_lock(&mdsc->stopping_lock);
-	mdsc->stopping = CEPH_MDSC_STOPPING_FLUSHING;
+	WRITE_ONCE(mdsc->stopping, CEPH_MDSC_STOPPING_FLUSHING);
 	wait = !!atomic_read(&mdsc->stopping_blockers);
 	spin_unlock(&mdsc->stopping_lock);
 
@@ -1692,7 +1701,7 @@ static void ceph_kill_sb(struct super_block *s)
 			pr_warn_client(cl, "umount was killed, %ld\n", timeleft);
 	}
 
-	mdsc->stopping = CEPH_MDSC_STOPPING_FLUSHED;
+	WRITE_ONCE(mdsc->stopping, CEPH_MDSC_STOPPING_FLUSHED);
 	kill_anon_super(s);
 
 	fsc->client->extra_mon_dispatch = NULL;

-- 
2.53.0

