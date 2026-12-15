From: Xiubo Li <xiubo.li@clyso.com>
Date: Tue, 15 Dec 2026 02:20:36 +0100
Subject: [PATCH v2 1/2] ceph: remove a closed session's caps before
 unregistering it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-ceph-capfix-session-close-v2-1-b87824aad2be@clyso.com>
References: <20261215-b4-ceph-capfix-session-close-v2-0-b87824aad2be@clyso.com>
In-Reply-To: <20261215-b4-ceph-capfix-session-close-v2-0-b87824aad2be@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797297646; l=12529;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=UV0yiHm7ft7uj89R5OxRwLF+DMDF/06NMAldn4b998A=;
 b=tVUVjFb/Ef4XqrJL5orPKeMaDiUOnEQ0zeOYoN0CmcAJbxpEeT/QL+MnqxjhtPctKywS9SYof
 4JX35vXiZkMBuFI1xG3WOQ5pXeEeIl5OSeidqSrMqwbJSTo9CSKhxok
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

handle_session() unregisters a session on CEPH_SESSION_CLOSE before it
calls remove_session_caps(), and the manual reset teardown does the
same.  Once the session is unregistered, a request to the same MDS
opens a new session.  Caps are looked up by MDS rank, so a reply on the
new session that finds a cap of the old one makes ceph_add_cap() move
that cap onto the new session's list without fixing either s_nr_caps:
the WARN_ON(cap != ci->i_auth_cap) in ceph_add_cap() fires, and
remove_session_caps() of the old session then hits
BUG_ON(session->s_nr_caps > 0) with s_cap_lock held.

Seen on a two-active-MDS stress run with manual session resets, MDS
failovers and fsstress, with and without the mdsc->mutex series.

Remove the session's requests and caps first, under s_mutex, and
unregister it afterwards.  The session is marked CLOSED under s_mutex
and mdsc->mutex, and its connection is closed, before its caps are
removed; until it is unregistered, requests to that MDS wait on
s_waiting, and they are woken once it is unregistered.

A message for the session that was already dispatched, and is waiting
for s_mutex while the session is torn down, must not add a cap to it
behind remove_session_caps():

- handle_reply() leaves a reply alone when the session is CLOSED
  before the request is touched; the request is sent again after the
  session is unregistered.  If the session is torn down while the
  reply waits for s_mutex, the trace is not filled in and the request
  fails with -EIO, as the unsafe requests the teardown drops do.
- ceph_handle_caps() drops a cap message for a CLOSED session.
- handle_session() leaves a CLOSED session alone, so a late
  SESSION_OPEN does not move it back to OPEN.
- handle_cap_export() does not add the placeholder cap to a target
  session that was torn down while it waited for its s_mutex.  The
  importing MDS's cap was removed with that session, so the exported
  cap is purged the way remove_session_caps() purges it: dirty and
  flushing metadata that no MDS will take any more is dropped and
  reported as a writeback error, instead of the auth cap being removed
  with its dirty state left behind, and the cap flush waiters are woken
  up.

Tested on a KASAN + lockdep + DEBUG_LIST kernel, 2 active MDSs, with a
delay injected into the message handler and a manual session reset or
an MDS eviction in that window:

  test                         v1 of this patch      this patch
  EXPORT, target evicted,      WARNING in            dirty Ax dropped,
  dirty chmod (IMPORT lost)    ceph_remove_cap(),    -EIO on fdatasync,
                               fsync 0, chmod lost,  no WARNING
                               umount spins forever
  IMPORT vs reset              KASAN UAF in          no cap on the dead
                               __cap_is_valid,       session, no report
                               umount segfaults
  LOOKUP reply vs reset        KASAN UAF in          reply dropped, no
  (2 windows)                  __ceph_remove_cap     report

A SESSION_OPEN delayed across a reset moved the torn-down session back
to OPEN without the check in handle_session(); with it, the session
stays CLOSED.

With the chmod of the EXPORT test already being flushed (syncfs()
running, its FLUSH_ACK lost), syncfs() kept waiting 44 s after the
purge, until its 60 s timeout, when the purge did not wake up
cap_flushing_wq; with the wakeup it returns -EIO right away.

The original stress run (2 active MDSs, 15 minutes, 18 manual resets,
10 MDS failovers, 55 pin flips, fsstress on two mounts) shows neither
the BUG_ON nor the WARN_ON in ceph_add_cap(), no KASAN report and no
request left behind.  It printed "ceph_add_cap: couldn't find snap
realm 0x1" twice, which this patch does not address.

Fixes: b52861897be8 ("ceph: add client reset state machine and session teardown")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       | 44 +++++++++++++++++++++++++-
 fs/ceph/mds_client.c | 87 ++++++++++++++++++++++++++++++++++++++++++++++++----
 2 files changed, 124 insertions(+), 7 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index cc8748f7e0bd..ca54e17f31a0 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -4475,6 +4475,8 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 	u32 t_issue_seq, t_mseq;
 	int target, issued;
 	int mds = session->s_mds;
+	bool tclosed = false, purged = false, invalidate = false;
+	int iputs = 0;
 
 	if (ph) {
 		t_cap_id = le64_to_cpu(ph->cap_id);
@@ -4552,6 +4554,17 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 
 		ceph_remove_cap(mdsc, cap, ci, false);
 		goto out_unlock;
+	} else if (tclosed) {
+		/*
+		 * The target session was torn down and its caps were
+		 * removed.  The placeholder would have been removed with
+		 * them, so purge the cap as the teardown does: dirty and
+		 * flushing state that can no longer be flushed is dropped
+		 * and reported as a writeback error.
+		 */
+		iputs = ceph_purge_inode_cap(inode, cap, &invalidate);
+		purged = true;
+		goto out_unlock;
 	}
 
 	spin_unlock(&ci->i_ceph_lock);
@@ -4570,7 +4583,18 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 			mutex_lock_nested(&session->s_mutex,
 					  SINGLE_DEPTH_NESTING);
 		}
-		new_cap = ceph_get_cap(mdsc, NULL);
+		if (tsession->s_state == CEPH_MDS_SESSION_CLOSED) {
+			/*
+			 * Torn down while we waited for its s_mutex, so
+			 * don't add the placeholder to it.
+			 */
+			mutex_unlock(&tsession->s_mutex);
+			ceph_put_mds_session(tsession);
+			tsession = NULL;
+			tclosed = true;
+		} else {
+			new_cap = ceph_get_cap(mdsc, NULL);
+		}
 	} else {
 		WARN_ON(1);
 		tsession = NULL;
@@ -4589,6 +4613,14 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 	}
 	if (new_cap)
 		ceph_put_cap(mdsc, new_cap);
+	if (purged) {
+		wake_up_all(&ci->i_cap_wq);
+		wake_up_all(&mdsc->cap_flushing_wq);
+	}
+	if (invalidate)
+		ceph_queue_invalidate(inode);
+	while (iputs--)
+		iput(inode);
 }
 
 /*
@@ -4872,6 +4904,16 @@ void ceph_handle_caps(struct ceph_mds_session *session,
 
 	mutex_lock(&session->s_mutex);
 
+	/*
+	 * Torn down while this message waited for s_mutex: the session's
+	 * caps were removed and must stay removed, see handle_session().
+	 */
+	if (session->s_state == CEPH_MDS_SESSION_CLOSED) {
+		doutc(cl, " mds%d session closed, dropping %s\n",
+		      session->s_mds, ceph_cap_op_name(op));
+		goto done;
+	}
+
 	if (!inode) {
 		doutc(cl, " i don't have ino %llx\n", vino.ino);
 
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 1f63ef0736de..c0ce56cc6fa9 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -4203,6 +4203,18 @@ static void handle_reply(struct ceph_mds_session *session, struct ceph_msg *msg)
 		goto out;
 	}
 
+	/*
+	 * The session was torn down after this reply was received.  Leave
+	 * the request alone: it is sent again once the session is
+	 * unregistered.
+	 */
+	if (session->s_state == CEPH_MDS_SESSION_CLOSED) {
+		doutc(cl, "dropping reply %llu from closed session mds%d\n",
+		      tid, mds);
+		mutex_unlock(&mdsc->mutex);
+		goto out;
+	}
+
 	/* dup? */
 	if ((test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags) && !head->safe) ||
 	    (test_bit(CEPH_MDS_R_GOT_SAFE, &req->r_req_flags) && head->safe)) {
@@ -4299,6 +4311,28 @@ static void handle_reply(struct ceph_mds_session *session, struct ceph_msg *msg)
 		goto out_err;
 	}
 
+	/*
+	 * The session was torn down while we waited for s_mutex.  Its caps
+	 * were removed and must stay removed, so don't fill in the trace,
+	 * which would add caps to it again.
+	 */
+	if (session->s_state == CEPH_MDS_SESSION_CLOSED) {
+		pr_warn_ratelimited_client(cl,
+			"mds%d session closed, dropping reply %llu\n",
+			mds, tid);
+		if (req->r_target_inode) {
+			struct inode *in = req->r_target_inode;
+
+			req->r_target_inode = NULL;
+			if (inode_state_read_once(in) & I_NEW)
+				discard_new_inode(in);
+			else
+				iput(in);
+		}
+		err = -EIO;
+		goto out_err;
+	}
+
 	/* snap trace */
 	realm = NULL;
 	if (rinfo->snapblob_len) {
@@ -4671,10 +4705,8 @@ static void handle_session(struct ceph_mds_session *session,
 			     &session->s_features))
 			ceph_metric_bind_session(mdsc, session);
 	}
-	if (op == CEPH_SESSION_CLOSE) {
+	if (op == CEPH_SESSION_CLOSE)
 		ceph_get_mds_session(session);
-		__unregister_session(mdsc, session);
-	}
 	/* FIXME: this ttl calculation is generous */
 	session->s_ttl = jiffies + HZ*mdsc->mdsmap->m_session_autoclose;
 	mutex_unlock(&mdsc->mutex);
@@ -4685,6 +4717,13 @@ static void handle_session(struct ceph_mds_session *session,
 	      ceph_session_op_name(op), session,
 	      ceph_session_state_name(session->s_state), seq);
 
+	/*
+	 * Torn down by a session reset while this message waited for
+	 * s_mutex: the session must stay closed.
+	 */
+	if (session->s_state == CEPH_MDS_SESSION_CLOSED)
+		goto out_unlock;
+
 	if (session->s_state == CEPH_MDS_SESSION_HUNG) {
 		session->s_state = CEPH_MDS_SESSION_OPEN;
 		pr_info_client(cl, "mds%d came back\n", session->s_mds);
@@ -4734,9 +4773,30 @@ static void handle_session(struct ceph_mds_session *session,
 		if (session->s_state == CEPH_MDS_SESSION_RECONNECTING)
 			pr_info_client(cl, "mds%d reconnect denied\n",
 				       session->s_mds);
+		/*
+		 * The session stays registered until its caps are gone,
+		 * so __do_request() can still find it: mdsc->mutex keeps
+		 * it from reopening the session under us.
+		 */
+		mutex_lock(&mdsc->mutex);
 		session->s_state = CEPH_MDS_SESSION_CLOSED;
+		mutex_unlock(&mdsc->mutex);
+		/* nothing more is sent to or taken from the MDS on it */
+		ceph_con_close(&session->s_con);
 		cleanup_session_requests(mdsc, session);
 		remove_session_caps(session);
+		/*
+		 * Unregister the session only now that its caps are gone.
+		 * Caps are looked up by MDS rank, so a new session to the
+		 * same MDS must not be opened while this one still has
+		 * caps: a reply on it would take over a cap of this
+		 * session and leave s_nr_caps out of sync.  Until then,
+		 * requests to this MDS wait on s_waiting.
+		 */
+		mutex_lock(&mdsc->mutex);
+		if (mdsc->sessions[mds] == session)
+			__unregister_session(mdsc, session);
+		mutex_unlock(&mdsc->mutex);
 		wake = 2; /* for good measure */
 		wake_up_all(&mdsc->session_close_wq);
 		break;
@@ -4793,6 +4853,7 @@ static void handle_session(struct ceph_mds_session *session,
 		WARN_ON(1);
 	}
 
+out_unlock:
 	mutex_unlock(&session->s_mutex);
 	if (wake) {
 		mutex_lock(&mdsc->mutex);
@@ -5853,6 +5914,7 @@ static void ceph_mdsc_reset_workfn(struct work_struct *work)
 
 		pr_info_client(cl, "mds%d resetting session\n", mds);
 
+		mutex_lock(&sessions[i]->s_mutex);
 		mutex_lock(&mdsc->mutex);
 		if (mds >= mdsc->max_sessions ||
 		    mdsc->sessions[mds] != sessions[i]) {
@@ -5860,19 +5922,32 @@ static void ceph_mdsc_reset_workfn(struct work_struct *work)
 				       "mds%d session already torn down, skipping\n",
 				       mds);
 			mutex_unlock(&mdsc->mutex);
+			mutex_unlock(&sessions[i]->s_mutex);
 			ceph_put_mds_session(sessions[i]);
 			sessions[i] = NULL;
 			continue;
 		}
 		sessions[i]->s_state = CEPH_MDS_SESSION_CLOSED;
-		__unregister_session(mdsc, sessions[i]);
-		__wake_requests(mdsc, &sessions[i]->s_waiting);
 		mutex_unlock(&mdsc->mutex);
 
-		mutex_lock(&sessions[i]->s_mutex);
+		/*
+		 * Close the connection first, so that no more replies or
+		 * cap messages add caps to this session, and remove the
+		 * caps before unregistering it, so that no new session to
+		 * this MDS is opened while this one still has caps (see
+		 * handle_session()).
+		 */
+		ceph_con_close(&sessions[i]->s_con);
 		cleanup_session_requests(mdsc, sessions[i]);
 		remove_session_caps(sessions[i]);
+		mutex_lock(&mdsc->mutex);
+		if (mdsc->sessions[mds] == sessions[i])
+			__unregister_session(mdsc, sessions[i]);
+		mutex_unlock(&mdsc->mutex);
 		mutex_unlock(&sessions[i]->s_mutex);
+		mutex_lock(&mdsc->mutex);
+		__wake_requests(mdsc, &sessions[i]->s_waiting);
+		mutex_unlock(&mdsc->mutex);
 
 		wake_up_all(&mdsc->session_close_wq);
 

-- 
2.53.0

