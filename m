From: Xiubo Li <xiubo.li@clyso.com>
Date: Tue, 08 Dec 2026 04:26:08 +0100
Subject: [PATCH] ceph: don't block the monitor dispatch on s_mutex in
 check_new_map()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-ceph-mdsmap-dispatch-stall-v1-1-a21fbcfb12ac@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSw6CMBAA0KuQWTsJNIifqxgW7XSgYwCbTjEmh
 LtbZfk2bwPlJKxwrzZI/BaV11LQnCqgYJeRUXwxmNp0jamvSBwDzl5nG9GLRpspoGY7TXjhdmB
 y5+5mHJQgJh7k888f/WFd3ZMp/0bY9y/ISwnMfgAAAA==
X-Change-ID: 20261208-ceph-mdsmap-dispatch-stall-7e4fecb5692b
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796700374; l=17455;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=HwqPmvlZGMvHTL2lHrngoimiHCzh02WC45SMhPWDjXA=;
 b=TUcaBjXcXOGoa4pp6ywqDHnk8yM4fIWrgxYtPQ8tyZcEOmnSCzSmgwP3c7FKzlITG6xjo3DyI
 1bUHJVU/ODWC9Cs+9PcIkGqv+LSgpqy7uTKBPhB6UiVJxDmGc5pEfZJ
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

check_new_map() runs in the monitor client's dispatch and takes
s_mutex when a rank's address changes, when it sends a reconnect, when
the rank goes active and when the rank is stopped.  If s_mutex is held
for long, every message from the monitor queues behind it: later
mdsmaps, osdmaps and the keepalive acks.  The monitor session times
out, and the hunt cannot help, as it reuses the blocked connection.

In fs/thrash/multifs the client got the mdsmap with rank 0's new
address, but missed the up:reconnect mdsmap after it, lost the monitor
session for 38 s, and was blocklisted:

  libceph: mon2 (1)10.20.193.120:6790 session lost, hunting for new mon
  libceph: mon1 (1)10.20.193.120:6789 session established
  ceph: mds0 reconnect start
  ceph: mds0 recovery completed
  ceph: mds0 reconnect denied

Close the connection of a rank whose address changed without s_mutex;
the connection has a mutex of its own.  Move everything else that
needs s_mutex (the reconnect, the export target reconnect, kicking the
flushing caps and cleaning up a stopped rank's session) to a
per-session work.

As the reconnect may now wait for s_mutex while newer mdsmaps come in,
send_mds_reconnect() checks again, under s_mutex and mdsc->mutex, that
it is still wanted, and copies the address there.  Otherwise a rank
that failed again meanwhile gets the reconnect while still in
up:replay and denies it, and the dispatch may free the map the address
is read from.

Tested on a vstart cluster (3 MDS, mds_reconnect_timeout 45) with one
kernel client doing fsync'd 4 MiB writes, failing the active rank.  A
test-only hook holds a session's s_mutex across the failover: N
seconds ("holdN"), or until a reply from the monitor, at most 90 s
("mon").  "mm" fails rank 1 of two; "umount" unmounts 3 s after the
failover with hold20.  statfs is a 3 s probe every second; reconnect
is when it started, in seconds after the fail:

  +--------+--------+-------+--------+-----------+---------+----------+
  | case   | kernel | hunts | statfs | reconnect | evicted | writes   |
  |        |        |       | failed | at (s)    |         | ok/fail  |
  +--------+--------+-------+--------+-----------+---------+----------+
  | plain  | before |     0 |      0 |       1.6 |       0 | 1141/0   |
  |        | after  |     0 |      0 |       1.5 |       0 | 1176/0   |
  | hold20 | before |     0 |      4 |      19.6 |       0 | 1049/0   |
  |        | after  |     0 |      0 |      19.5 |       0 | 1039/0   |
  | hold40 | before |     1 |      9 |      39.5 |       0 | 861/0    |
  |        | after  |     0 |      0 |      39.5 |       0 | 864/0    |
  | hold60 | before |     1 |     14 |      59.4 |       1 | 188/831  |
  |        | after  |     0 |      0 |      59.4 |       1 | 184/828  |
  | mon    | before |     1 |     20 |      89.6 |       1 | 191/191  |
  |        | after  |     0 |      0 |       1.5 |       0 | 1258/0   |
  | mm     | before |     0 |      0 |       2.6 |       0 | 1228/0   |
  |        | after  |     0 |      0 |       2.6 |       0 | 1239/0   |
  | umount | before |     0 |      4 |      19.5 |       0 | -        |
  |        | after  |     0 |      0 |      19.6 |       0 | -        |
  +--------+--------+-------+--------+-----------+---------+----------+

A slow holder still delays the reconnect, which needs s_mutex, but the
monitor session and statfs keep working; a holder that needs the
monitor no longer deadlocks with the dispatch.

"replay" ends the hold while a second failover is in up:replay;
"stop" holds the session of rank 1 while max_mds goes from 2 to 1:

  +--------+--------------------+-------+--------+---------+---------+
  | case   | kernel             | hunts | statfs | evicted | writes  |
  |        |                    |       | failed |         | ok/fail |
  +--------+--------------------+-------+--------+---------+---------+
  | replay | before             |     0 |      1 |       0 | 117/0   |
  |        | reconnect in work, |     0 |      0 |       1 | 30/104  |
  |        | no recheck         |       |        |         |         |
  |        | after              |     0 |      0 |       0 | 124/0   |
  | stop   | before             |     1 |      2 |       0 | 382/0   |
  |        | after              |     0 |      0 |       0 | 351/0   |
  +--------+--------------------+-------+--------+---------+---------+

No KASAN or lockdep reports in any run.

Link: https://tracker.ceph.com/issues/84003
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 212 ++++++++++++++++++++++++++++++++++++++-------------
 fs/ceph/mds_client.h |  10 +++
 2 files changed, 168 insertions(+), 54 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 3d3bd5e06a92..8066d31a3e4b 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -67,6 +67,7 @@ struct ceph_reconnect_state {
 static void __wake_requests(struct ceph_mds_client *mdsc,
 			    struct list_head *head);
 static void ceph_cap_release_work(struct work_struct *work);
+static void ceph_session_recover_work(struct work_struct *work);
 static void ceph_cap_reclaim_work(struct work_struct *work);
 static void ceph_mdsc_reset_workfn(struct work_struct *work);
 
@@ -1145,6 +1146,7 @@ static struct ceph_mds_session *register_session(struct ceph_mds_client *mdsc,
 	atomic_set(&s->s_num_deleg_inos, 0);
 	INIT_LIST_HEAD(&s->s_cap_releases);
 	INIT_WORK(&s->s_cap_release_work, ceph_cap_release_work);
+	INIT_WORK(&s->s_recover_work, ceph_session_recover_work);
 
 	INIT_LIST_HEAD(&s->s_cap_dirty);
 	INIT_LIST_HEAD(&s->s_cap_flushing);
@@ -5260,10 +5262,18 @@ static int encode_snap_realms(struct ceph_mds_client *mdsc,
  * recovering MDS might have.
  *
  * This is a relatively heavyweight operation, but it's rare.
+ *
+ * @why: CEPH_MDS_SESSION_RECOVER_RECONNECT or _TARGET when the reconnect
+ * was decided on from an mdsmap, -1 otherwise.  For a map-driven one the
+ * decision is checked again here, under s_mutex and mdsc->mutex, against
+ * the current map and session state: the map may have changed while we
+ * waited for s_mutex.  Returns -EAGAIN when it no longer holds.
  */
 static int send_mds_reconnect(struct ceph_mds_client *mdsc,
-			      struct ceph_mds_session *session)
+			      struct ceph_mds_session *session, int why)
 {
+	struct ceph_entity_addr addr;
+	int mds_state;
 	struct ceph_client *cl = mdsc->fsc->client;
 	struct ceph_msg *reply;
 	int mds = session->s_mds;
@@ -5310,11 +5320,28 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		err = -ENOENT;
 		goto fail_return;
 	}
+	mds_state = ceph_mdsmap_get_state(mdsc->mdsmap, mds);
+	if ((why == CEPH_MDS_SESSION_RECOVER_RECONNECT &&
+	     (session->s_state != CEPH_MDS_SESSION_RESTARTING ||
+	      mds_state < CEPH_MDS_STATE_RECONNECT)) ||
+	    (why == CEPH_MDS_SESSION_RECOVER_TARGET &&
+	     mds_state != CEPH_MDS_STATE_RECONNECT)) {
+		mutex_unlock(&mdsc->mutex);
+		doutc(cl, "mds%d reconnect no longer wanted (%s, mds %s)\n",
+		      mds, ceph_session_state_name(session->s_state),
+		      ceph_mds_state_name(mds_state));
+		mutex_unlock(&session->s_mutex);
+		ceph_msg_put(reply);
+		err = -EAGAIN;
+		goto fail_return;
+	}
+	/* the map may be replaced once mdsc->mutex is dropped */
+	addr = *ceph_mdsmap_get_addr(mdsc->mdsmap, mds);
+	old_state = session->s_state;
+	session->s_state = CEPH_MDS_SESSION_RECONNECTING;
 	mutex_unlock(&mdsc->mutex);
 
 	pr_info_client(cl, "mds%d reconnect start\n", mds);
-	old_state = session->s_state;
-	session->s_state = CEPH_MDS_SESSION_RECONNECTING;
 	session->s_seq = 0;
 
 	doutc(cl, "session %p state %s\n", session,
@@ -5341,9 +5368,7 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		shrink_dcache_parent(mdsc->fsc->sb->s_root);
 
 	ceph_con_close(&session->s_con);
-	ceph_con_open(&session->s_con,
-		      CEPH_ENTITY_TYPE_MDS, mds,
-		      ceph_mdsmap_get_addr(mdsc->mdsmap, mds));
+	ceph_con_open(&session->s_con, CEPH_ENTITY_TYPE_MDS, mds, &addr);
 
 	/* replay unsafe requests */
 	replay_unsafe_requests(mdsc, session);
@@ -5952,12 +5977,117 @@ int ceph_mdsc_schedule_reset(struct ceph_mds_client *mdsc,
 	return 0;
 }
 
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
+	int rc;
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
+		mutex_lock(&mdsc->mutex);
+		kick_requests(mdsc, mds);
+		mutex_unlock(&mdsc->mutex);
+		goto out;
+	}
+
+	if (READ_ONCE(mdsc->stopping) >= CEPH_MDSC_STOPPING_FLUSHED)
+		goto out;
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
+	if (rc == -EAGAIN && target)
+		rc = send_mds_reconnect(mdsc, s,
+					CEPH_MDS_SESSION_RECOVER_TARGET);
+	if (rc && rc != -EAGAIN && rc != -ESTALE && rc != -ENOENT)
+		pr_warn_client(cl, "mds%d reconnect failed: %d\n", mds, rc);
+
+	if (active) {
+		mutex_lock(&s->s_mutex);
+		mutex_lock(&mdsc->mutex);
+		ceph_kick_flushing_caps(mdsc, s);
+		mutex_unlock(&mdsc->mutex);
+		mutex_unlock(&s->s_mutex);
+		wake_up_session_caps(s, RECONNECT);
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
+	set_bit(what, &s->s_recover_flags);
+	ceph_get_mds_session(s);
+	if (!queue_work(mdsc->fsc->inode_wq, &s->s_recover_work))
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
@@ -5993,35 +6123,27 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 		      ceph_session_state_name(s->s_state));
 
 		if (i >= newmap->possible_max_rank) {
-			/* force close session for stopped mds */
-			ceph_get_mds_session(s);
+			/*
+			 * Force close the session of a stopped mds.  Its
+			 * requests and caps are cleaned up under s_mutex,
+			 * in ceph_session_recover_work().
+			 */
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
-			ceph_put_mds_session(s);
-
-			mutex_lock(&mdsc->mutex);
-			kick_requests(mdsc, i);
 			continue;
 		}
 
 		if (memcmp(ceph_mdsmap_get_addr(oldmap, i),
 			   ceph_mdsmap_get_addr(newmap, i),
 			   sizeof(struct ceph_entity_addr))) {
-			/* just close it */
-			ceph_get_mds_session(s);
-			mutex_unlock(&mdsc->mutex);
-			mutex_lock(&s->s_mutex);
-			mutex_lock(&mdsc->mutex);
-			ceph_put_mds_session(s);
+			/*
+			 * Just close it.  The connection has its own mutex,
+			 * and whatever is sent on it once it is closed is
+			 * dropped, so this needs no s_mutex.
+			 */
 			ceph_con_close(&s->s_con);
-			mutex_unlock(&s->s_mutex);
 			s->s_state = CEPH_MDS_SESSION_RESTARTING;
 		} else if (oldstate == newstate) {
 			continue;  /* nothing new with this mds */
@@ -6032,18 +6154,9 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 		 */
 		if (s->s_state == CEPH_MDS_SESSION_RESTARTING &&
 		    newstate >= CEPH_MDS_STATE_RECONNECT) {
-			int rc;
-
-			ceph_get_mds_session(s);
-			mutex_unlock(&mdsc->mutex);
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
 
 		/*
@@ -6056,14 +6169,9 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 				pr_info_client(cl, "mds%d recovery completed\n",
 					       s->s_mds);
 			kick_requests(mdsc, i);
-			ceph_get_mds_session(s);
-			mutex_unlock(&mdsc->mutex);
-			mutex_lock(&s->s_mutex);
-			mutex_lock(&mdsc->mutex);
-			ceph_put_mds_session(s);
-			ceph_kick_flushing_caps(mdsc, s);
-			mutex_unlock(&s->s_mutex);
-			wake_up_session_caps(s, RECONNECT);
+			/* kick the flushing caps after the reconnect */
+			queue_session_recover(s,
+					CEPH_MDS_SESSION_RECOVER_ACTIVE);
 		}
 	}
 
@@ -6107,14 +6215,8 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 			}
 		}
 		doutc(cl, "send reconnect to export target mds.%d\n", i);
-		mutex_unlock(&mdsc->mutex);
-		err = send_mds_reconnect(mdsc, s);
-		if (err)
-			pr_warn_client(cl,
-				       "mds%d export target reconnect failed: %d\n",
-				       i, err);
+		queue_session_recover(s, CEPH_MDS_SESSION_RECOVER_TARGET);
 		ceph_put_mds_session(s);
-		mutex_lock(&mdsc->mutex);
 	}
 
 	for (i = 0; i < newmap->possible_max_rank && i < mdsc->max_sessions; i++) {
@@ -7047,6 +7149,8 @@ void ceph_mdsc_destroy(struct ceph_fs_client *fsc)
 
 	/* flush out any connection work with references to us */
 	ceph_msgr_flush();
+	/* and the session recovery it queued, see check_new_map() */
+	flush_workqueue(fsc->inode_wq);
 	/* and the OSD request callbacks that update our metrics */
 	ceph_osdc_flush_completions(&fsc->client->osdc);
 
@@ -7255,7 +7359,7 @@ static void mds_peer_reset(struct ceph_connection *con)
 	 * RECONNECT replies with CLOSE and handle_session() closes the
 	 * session so that new requests open a fresh one.
 	 */
-	rc = send_mds_reconnect(mdsc, s);
+	rc = send_mds_reconnect(mdsc, s, -1);
 	if (rc && rc != -ESTALE && rc != -ENOENT)
 		pr_warn_client(mdsc->fsc->client,
 			       "mds%d reconnect failed: %d\n", s->s_mds, rc);
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index ff9ba09f3b59..1cdb2e5f9f0e 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -301,8 +301,18 @@ struct ceph_mds_session {
 	struct list_head  s_unsafe;   /* unsafe requests */
 	struct xarray	  s_delegated_inos;
 	atomic_t	  s_num_deleg_inos;
+
+	/* recovery steps check_new_map() leaves to s_recover_work */
+	unsigned long     s_recover_flags;
+	struct work_struct s_recover_work;
 };
 
+/* s_recover_flags bits */
+#define CEPH_MDS_SESSION_RECOVER_RECONNECT	0 /* reconnect a restarted rank */
+#define CEPH_MDS_SESSION_RECOVER_TARGET		1 /* reconnect an export target */
+#define CEPH_MDS_SESSION_RECOVER_ACTIVE		2 /* the rank went active */
+#define CEPH_MDS_SESSION_RECOVER_STOPPED	3 /* the rank was stopped */
+
 /*
  * modes of choosing which MDS to send a request to
  */

---
base-commit: 3f90412e989cb381d4bf96260468f5c7b2d08655
change-id: 20261208-ceph-mdsmap-dispatch-stall-7e4fecb5692b

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

