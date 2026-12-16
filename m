From: Xiubo Li <xiubo.li@clyso.com>
Date: Wed, 16 Dec 2026 09:42:51 +0100
Subject: [PATCH 1/2] ceph: retry an export target's reconnect until it is
 sent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-wip-mdsmap-reconnect-fixes-v1-1-5b3f8291a6af@clyso.com>
References: <20261216-wip-mdsmap-reconnect-fixes-v1-0-5b3f8291a6af@clyso.com>
In-Reply-To: <20261216-wip-mdsmap-reconnect-fixes-v1-0-5b3f8291a6af@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797410582; l=18039;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=GEcVUYVm/OdQf4kFoz1h03pFbiwYNQwfNQdY1KPQaWo=;
 b=dl+8rx7K1m/A6n5/Y6SP60CQk0zUjXWNcawZx9eQoB1r9gbkg/O4stjLZtdt/OWrX2FbRbyMt
 cCHn5gfXDSJBFbly4xMbAyMqnOJ0tPzAA9VQy9/zFO1Vq9QOexVgRe+
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an MDS replays an EImportStart for a client it never heard from,
the client must reconnect to it while it is in up:reconnect, or be
evicted.  The recovery work clears RECOVER_TARGET before
send_mds_reconnect() allocates the pagelist and the message; when that
fails, delayed_work() retries only a NEW session holding caps, and a
target just registered for such a daemon holds none.  Nothing retries
it until another map, which comes too late: the MDS gives up on the
client and blocklists it.  The tree before "ceph: don't block the
monitor dispatch on s_mutex in check_new_map()" has the same problem
(it retried only on a later map).

Track the owed reconnect in NEED_TARGET_RECONNECT: set when the
reconnect is queued, kept on a failed build, cleared once any
reconnect starts, when the session is closed, rejected or unregistered,
or when the rank is past up:reconnect (then the session is opened
instead).  delayed_work() retries while it is set.  A target whose
session couldn't be opened (registered) at all, or a stopped rank's
cleanup target that couldn't be, stays on pending_targets, which
delayed_work() now retries as well, not only the next map.  A build
with too many realms (-ENOSPC) is not retried on every tick.

Tested on a KASAN + lockdep kernel against a vstart cluster (three
MDS, two active, mds_reconnect_timeout 30): the client holds caps
under a directory on rank 0 and has no session with rank 1; the
directory is pinned to rank 1, whose daemon dies right after logging
EImportStart (mds_kill_import_at = 7), so the standby that takes
rank 1 waits in up:reconnect for a client it never heard from.
Test-only knobs fail the target's reconnect build, or the session's
registration, with -ENOMEM.  One run each unless noted:

  case                  base       before       after
  build fails once      evicted,   evicted,     reconnect at T0+29.2,
                        blocklist  blocklist    +27.5, +26.9 s
  build fails 3 times   -          -            T0+31.0, +37.2, +33.3 s
  register fails once   -          evicted,     T0+24.2, +23.8, +26.0 s
                                   blocklist
  no failure            -          reconnect    reconnect (2 runs)

"base" is the tree before the check_new_map() series (it retried only
on a later map, which came 54 s later and was denied), "before" that
series without this patch.  T0 is the pin; rank 1's new daemon reached
up:reconnect about 17-26 s after it.  No run after the change was
evicted, and writes under the directory succeeded after the recovery.
The last run of each row is with the following patch applied as well.
The stopped rank and -ENOSPC paths could not be made to fail in this
setup.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Closes: https://lore.kernel.org/ceph-devel/20261215134443.3658249-1-amarkuze@redhat.com/
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 170 ++++++++++++++++++++++++++++++++++++++++-----------
 fs/ceph/mds_client.h |  23 ++++++-
 2 files changed, 158 insertions(+), 35 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index cfc86aff9c35..2cacb0882531 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -1160,6 +1160,8 @@ static struct ceph_mds_session *register_session(struct ceph_mds_client *mdsc,
 	INIT_LIST_HEAD(&s->s_cap_releases);
 	INIT_WORK(&s->s_cap_release_work, ceph_cap_release_work);
 	INIT_WORK(&s->s_recover_work, ceph_session_recover_work);
+	atomic_set(&s->s_dispatching, 0);
+	init_waitqueue_head(&s->s_dispatch_wq);
 
 	INIT_LIST_HEAD(&s->s_cap_dirty);
 	INIT_LIST_HEAD(&s->s_cap_flushing);
@@ -1907,9 +1909,10 @@ __open_export_target_session(struct ceph_mds_client *mdsc, int target)
 }
 
 /*
- * Open the session a deferred cap export is waiting for (its IMPORT
- * comes on it).  Keep the target pending if that fails for now, also
- * when the rank is gone: its IMPORT can only come once it's back.
+ * Open the session a deferred cap export, or an export target in
+ * up:reconnect, is waiting for.  Keep the target pending if that fails
+ * for now (delayed_work() retries it), also when the rank is gone: its
+ * IMPORT can only come once it's back.
  */
 static struct ceph_mds_session *
 __open_pending_target(struct ceph_mds_client *mdsc, int target)
@@ -1920,6 +1923,8 @@ __open_pending_target(struct ceph_mds_client *mdsc, int target)
 	session = __open_export_target_session(mdsc, target);
 	if (!IS_ERR(session) || PTR_ERR(session) == -ESHUTDOWN)
 		clear_bit(target, mdsc->pending_targets);
+	else
+		set_bit(target, mdsc->pending_targets);
 	return session;
 }
 
@@ -5465,6 +5470,7 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 {
 	struct ceph_entity_addr addr;
 	bool was_needed = false, unregistered = false, stale;
+	bool target_was_needed = false;
 	bool keep_restarting;
 	struct dentry *root;
 	u32 epoch = 0;
@@ -5487,6 +5493,7 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 	if (!reply)
 		goto fail_nomsg;
 
+retry:
 	mutex_lock(&session->s_mutex);
 
 	/*
@@ -5496,13 +5503,16 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 	mutex_lock(&mdsc->mutex);
 	if (session->s_state == CEPH_MDS_SESSION_CLOSED ||
 	    session->s_state == CEPH_MDS_SESSION_REJECTED ||
-	    READ_ONCE(mdsc->fsc->mount_state) == CEPH_MOUNT_SHUTDOWN) {
+	    READ_ONCE(mdsc->fsc->mount_state) == CEPH_MOUNT_SHUTDOWN ||
+	    mdsc->sessions_closed) {
 		/*
-		 * never reopened in place, or umount -f: don't retry it on
-		 * every map
+		 * never reopened in place, umount -f, or all sessions are
+		 * being closed: don't retry it on every map
 		 */
 		clear_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
 			  &session->s_recover_flags);
+		clear_bit(CEPH_MDS_SESSION_NEED_TARGET_RECONNECT,
+			  &session->s_recover_flags);
 		mutex_unlock(&mdsc->mutex);
 		pr_info_client(cl, "mds%d skipping reconnect, session %s\n",
 			       mds,
@@ -5548,12 +5558,40 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		err = -EAGAIN;
 		goto fail_return;
 	}
+	/*
+	 * A message of the old connection that is being handled was
+	 * accepted (mds_dispatch() checked the connection under
+	 * mdsc->mutex) and may still change what this reconnect reports:
+	 * a reply installs caps and a trace once it gets s_mutex, after
+	 * it has unregistered its request or put it on s_unsafe, so it
+	 * can't be dropped.  Let it finish first, without our locks, and
+	 * check again.
+	 */
+	if (atomic_read(&session->s_dispatching)) {
+		mutex_unlock(&mdsc->mutex);
+		mutex_unlock(&session->s_mutex);
+		doutc(cl, "mds%d reconnect waits for messages being handled\n",
+		      mds);
+		wait_event(session->s_dispatch_wq,
+			   !atomic_read(&session->s_dispatching) ||
+			   READ_ONCE(mdsc->sessions_closed));
+		goto retry;
+	}
+	/*
+	 * None is: close the old connection in the same mdsc->mutex hold,
+	 * so that whatever it still delivers is dropped as stale.
+	 */
+	ceph_con_close(&session->s_con);
 	/* the map may be replaced once mdsc->mutex is dropped */
 	addr = *ceph_mdsmap_get_addr(mdsc->mdsmap, mds);
 	epoch = mdsc->mdsmap->m_epoch;
 	/* this reconnects to the rank's current address */
 	was_needed = test_and_clear_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
 					&session->s_recover_flags);
+	/* any reconnect that starts is the one an export target waits for */
+	target_was_needed =
+		test_and_clear_bit(CEPH_MDS_SESSION_NEED_TARGET_RECONNECT,
+				   &session->s_recover_flags);
 	old_state = session->s_state;
 	session->s_state = CEPH_MDS_SESSION_RECONNECTING;
 	mutex_unlock(&mdsc->mutex);
@@ -5747,7 +5785,7 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 	 */
 	keep_restarting = was_needed;
 	if (err == -ENOSPC)
-		was_needed = false;
+		was_needed = target_was_needed = false;
 	mutex_lock(&mdsc->mutex);
 	/* unregistered meanwhile: whoever did it set the final state */
 	if (mds >= mdsc->max_sessions || mdsc->sessions[mds] != session)
@@ -5755,6 +5793,10 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 	if (was_needed && !unregistered)
 		set_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
 			&session->s_recover_flags);
+	/* delayed_work() retries it while the rank is in up:reconnect */
+	if (target_was_needed && !unregistered)
+		set_bit(CEPH_MDS_SESSION_NEED_TARGET_RECONNECT,
+			&session->s_recover_flags);
 	/*
 	 * check_new_map() writes s_state under mdsc->mutex only: a newer
 	 * address change may have set RESTARTING meanwhile, keep it.
@@ -6397,16 +6439,28 @@ static void ceph_session_recover_work(struct work_struct *work)
 	/*
 	 * An export target left unopened for its reconnect, which came
 	 * too late or failed: once the daemon is past up:reconnect, open
-	 * it instead.  While it is in up:reconnect, delayed_work() retries
-	 * the reconnect.
+	 * it instead.  While it is in up:reconnect (or replaying again),
+	 * NEED_TARGET_RECONNECT stays set and delayed_work() retries the
+	 * reconnect, also when no newer map comes.  A closed, rejected or
+	 * unregistered session (-ESTALE, -ENOENT) owes nothing any more.
 	 */
 	if (target && rc && rc != -ESTALE && rc != -ENOENT) {
 		mutex_lock(&mdsc->mutex);
-		if (mds < mdsc->max_sessions && mdsc->sessions[mds] == s &&
-		    s->s_state == CEPH_MDS_SESSION_NEW &&
-		    ceph_mdsmap_get_state(mdsc->mdsmap, mds) >
-		    CEPH_MDS_STATE_RECONNECT)
-			__open_session(mdsc, s);
+		if (mds < mdsc->max_sessions && mdsc->sessions[mds] == s) {
+			int state = ceph_mdsmap_get_state(mdsc->mdsmap, mds);
+
+			if (state > CEPH_MDS_STATE_RECONNECT) {
+				if (s->s_state == CEPH_MDS_SESSION_NEW)
+					__open_session(mdsc, s);
+				clear_bit(CEPH_MDS_SESSION_NEED_TARGET_RECONNECT,
+					  &s->s_recover_flags);
+			} else if (s->s_state != CEPH_MDS_SESSION_NEW &&
+				   s->s_state != CEPH_MDS_SESSION_OPENING) {
+				/* opened or reconnecting by now: not a target's */
+				clear_bit(CEPH_MDS_SESSION_NEED_TARGET_RECONNECT,
+					  &s->s_recover_flags);
+			}
+		}
 		mutex_unlock(&mdsc->mutex);
 	}
 	if (rc && rc != -EAGAIN && rc != -ESTALE && rc != -ENOENT)
@@ -6468,6 +6522,9 @@ static void queue_session_recover(struct ceph_mds_session *s, int what)
 	     mdsc->sessions[s->s_mds] != s))
 		return;
 	set_bit(what, &s->s_recover_flags);
+	if (what == CEPH_MDS_SESSION_RECOVER_TARGET)
+		set_bit(CEPH_MDS_SESSION_NEED_TARGET_RECONNECT,
+			&s->s_recover_flags);
 	if (mdsc->recover_stopped)
 		return;
 	ceph_get_mds_session(s);
@@ -6475,6 +6532,36 @@ static void queue_session_recover(struct ceph_mds_session *s, int what)
 		ceph_put_mds_session(s);
 }
 
+/*
+ * Open the export targets still pending: deferred cap exports whose
+ * target couldn't be opened yet, and targets in up:reconnect whose
+ * session couldn't be opened.  From check_new_map() for each map and
+ * from delayed_work(), so that a failure is retried without a newer map.
+ * Called under mdsc->mutex.
+ */
+static void __open_pending_targets(struct ceph_mds_client *mdsc,
+				   struct ceph_mdsmap *map)
+{
+	struct ceph_mds_session *s;
+	int i, state;
+
+	lockdep_assert_held(&mdsc->mutex);
+	for_each_set_bit(i, mdsc->pending_targets, CEPH_MAX_MDS) {
+		state = ceph_mdsmap_get_state(map, i);
+		if (test_bit(i, mdsc->stopped_ranks) ||
+		    state < CEPH_MDS_STATE_RECONNECT)
+			continue;
+		s = __open_pending_target(mdsc, i);
+		if (IS_ERR(s))
+			continue;
+		/* the new daemon waits for our reconnect, not an open */
+		if (state == CEPH_MDS_STATE_RECONNECT)
+			queue_session_recover(s,
+					      CEPH_MDS_SESSION_RECOVER_TARGET);
+		ceph_put_mds_session(s);
+	}
+}
+
 /*
  * compare old and new mdsmaps, kicking requests
  * and closing out old connections as necessary
@@ -6625,6 +6712,14 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 					pr_err_client(cl,
 						      "failed to open export target session, err %d\n",
 						      err);
+				/*
+				 * The daemon waits for our reconnect: retried
+				 * from delayed_work() too, not only on the
+				 * next map.  A stopped rank's cleanup opens it
+				 * (-EAGAIN), unmounting needs none.
+				 */
+				if (err != -EAGAIN && err != -ESHUTDOWN)
+					set_bit(i, mdsc->pending_targets);
 				continue;
 			}
 		}
@@ -6633,21 +6728,7 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 		ceph_put_mds_session(s);
 	}
 
-	/* deferred cap exports whose target couldn't be opened yet */
-	for_each_set_bit(i, mdsc->pending_targets, CEPH_MAX_MDS) {
-		newstate = ceph_mdsmap_get_state(newmap, i);
-		if (test_bit(i, mdsc->stopped_ranks) ||
-		    newstate < CEPH_MDS_STATE_RECONNECT)
-			continue;
-		s = __open_pending_target(mdsc, i);
-		if (IS_ERR(s))
-			continue;
-		/* the new daemon waits for our reconnect, not an open */
-		if (newstate == CEPH_MDS_STATE_RECONNECT)
-			queue_session_recover(s,
-					      CEPH_MDS_SESSION_RECOVER_TARGET);
-		ceph_put_mds_session(s);
-	}
+	__open_pending_targets(mdsc, newmap);
 
 	for (i = 0; i < newmap->possible_max_rank && i < mdsc->max_sessions; i++) {
 		s = mdsc->sessions[i];
@@ -6938,6 +7019,9 @@ static void delayed_work(struct work_struct *work)
 	if (renew_caps)
 		mdsc->last_renew_caps = jiffies;
 
+	/* export targets whose session couldn't be opened yet */
+	__open_pending_targets(mdsc, mdsc->mdsmap);
+
 	for (i = 0; i < mdsc->max_sessions; i++) {
 		struct ceph_mds_session *s = __ceph_lookup_mds_session(mdsc, i);
 		if (!s)
@@ -6955,12 +7039,14 @@ static void delayed_work(struct work_struct *work)
 			queue_session_recover(s,
 					CEPH_MDS_SESSION_RECOVER_RECONNECT);
 		/*
-		 * an export target left unopened for its reconnect that
-		 * failed, holding exported caps: reconnect it, or open it
-		 * once the rank is past up:reconnect
+		 * an export target whose reconnect failed or was not run,
+		 * with or without caps yet (a daemon that replayed an
+		 * EImportStart waits for us even if we hold none there):
+		 * reconnect it, or open it once the rank is past
+		 * up:reconnect
 		 */
-		if (s->s_state == CEPH_MDS_SESSION_NEW &&
-		    READ_ONCE(s->s_nr_caps) &&
+		if (test_bit(CEPH_MDS_SESSION_NEED_TARGET_RECONNECT,
+			     &s->s_recover_flags) &&
 		    ceph_mdsmap_get_state(mdsc->mdsmap, i) >=
 		    CEPH_MDS_STATE_RECONNECT)
 			queue_session_recover(s,
@@ -7506,6 +7592,14 @@ void ceph_mdsc_close_sessions(struct ceph_mds_client *mdsc)
 	mutex_lock(&mdsc->mutex);
 	/* a map, request or cap export must not register new ones now */
 	mdsc->sessions_closed = true;
+	/*
+	 * nor reconnect them: a reconnect waiting for a message being
+	 * handled gives up (we may be called from that handler, on a
+	 * corrupt message, and flush the work it runs in below)
+	 */
+	for (i = 0; i < mdsc->max_sessions; i++)
+		if (mdsc->sessions[i])
+			wake_up_all(&mdsc->sessions[i]->s_dispatch_wq);
 	for (i = 0; i < mdsc->max_sessions; i++) {
 		session = __ceph_lookup_mds_session(mdsc, i);
 		if (!session)
@@ -7886,6 +7980,12 @@ static void mds_dispatch(struct ceph_connection *con, struct ceph_msg *msg)
 		mutex_unlock(&mdsc->mutex);
 		goto out;
 	}
+	/*
+	 * A reconnect started from now on waits until this message is
+	 * handled: the handler may change state it reports (a reply's caps
+	 * and trace, a snap realm, a lease) after dropping mdsc->mutex.
+	 */
+	atomic_inc(&s->s_dispatching);
 	mutex_unlock(&mdsc->mutex);
 
 	switch (type) {
@@ -7921,6 +8021,8 @@ static void mds_dispatch(struct ceph_connection *con, struct ceph_msg *msg)
 		pr_err_client(cl, "received unknown message type %d %s\n",
 			      type, ceph_msg_type_name(type));
 	}
+	if (atomic_dec_and_test(&s->s_dispatching))
+		wake_up_all(&s->s_dispatch_wq);
 out:
 	ceph_msg_put(msg);
 }
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index e7e288335ee0..0ed6fc11dfe3 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -305,6 +305,15 @@ struct ceph_mds_session {
 	/* recovery steps check_new_map() leaves to s_recover_work */
 	unsigned long     s_recover_flags;
 	struct work_struct s_recover_work;
+
+	/*
+	 * Messages of s_con being handled: counted in mds_dispatch() under
+	 * mdsc->mutex, at the check that the connection wasn't closed since
+	 * they came, until their handler returns.  send_mds_reconnect()
+	 * waits for none to be left before it closes the connection.
+	 */
+	atomic_t          s_dispatching;
+	wait_queue_head_t s_dispatch_wq;
 };
 
 /* s_recover_flags bits */
@@ -319,6 +328,15 @@ struct ceph_mds_session {
  * can change, only check_new_map() and send_mds_reconnect() touch it.
  */
 #define CEPH_MDS_SESSION_NEED_RECONNECT		4
+/*
+ * Not a step but a state: an export target in up:reconnect is owed a
+ * reconnect, and none has been started on the session yet.  Set when
+ * the reconnect is queued, kept when building it fails, cleared once a
+ * reconnect starts or the target no longer wants one.  Changed under
+ * mdsc->mutex.  RECOVER_TARGET only queues the work and is cleared
+ * before the build that can fail.
+ */
+#define CEPH_MDS_SESSION_NEED_TARGET_RECONNECT	5
 
 /*
  * modes of choosing which MDS to send a request to
@@ -567,7 +585,10 @@ struct ceph_mds_client {
 	 * such a rank: ceph_add_cap() would move an old cap onto it.
 	 */
 	unsigned long           stopped_ranks[BITS_TO_LONGS(CEPH_MAX_MDS)];
-	/* export targets to open once their stopped_ranks bit clears */
+	/*
+	 * Under mutex: export targets to open, once their stopped_ranks bit
+	 * clears, or retried after opening their session failed
+	 */
 	unsigned long           pending_targets[BITS_TO_LONGS(CEPH_MAX_MDS)];
 	bool                    sessions_closed; /* no new sessions */
 	unsigned long    last_renew_caps;  /* last time we renewed our caps */

-- 
2.53.0

