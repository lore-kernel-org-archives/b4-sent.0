From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 01:54:54 +0100
Subject: [PATCH v10 6/6] ceph: build MDS request messages without
 mdsc->mutex
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-mdsc-mutex-optimization-v10-6-ce044bae2619@clyso.com>
References: <20261211-ceph-mdsc-mutex-optimization-v10-0-ce044bae2619@clyso.com>
In-Reply-To: <20261211-ceph-mdsc-mutex-optimization-v10-0-ce044bae2619@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796950491; l=62125;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=WSZjTIuAdpYRhMCifVkvZSa1Ba3hNvlXrp1AJelDO2s=;
 b=kI0xrqjuSffz3/9oA9y4uvnoyk6W/M/afW3zOuK8vrcHO0vBCRO5CuVZoo30jOZmFMDixGWTV
 Bk6PuEx/QAEC6opPPXDwzT0VbuOsOdZByPP16RhyseO/c3DDZdC5pGn
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Building an MDS request message (encoding the paths, cap and lease
releases) is the longest part of the dispatch, and it runs under
mdsc->mutex, so concurrent metadata requests serialize on it.

Split the dispatch: pick the session and start the attempt under the
mutex, build the message without it, then retake the mutex to queue
it with __queue_request().  An attempt that went stale meanwhile
(request unregistered, aborted, forwarded or its session torn down)
is dropped and, if still needed, dispatched again.

CEPH_MDS_R_DISPATCHING makes sure only one context dispatches a
request at a time; others set CEPH_MDS_R_RESEND for the owner to
handle.  replay_unsafe_requests(), ceph_mdsc_sync() and the fsync
journal flush wait for the owner with wait_for_dispatch(), and so does
ceph_mdsc_wait_request(), so that a killed caller keeps the parent
i_rwsem the build relies on until the build is done.
ceph_mdsc_sync() also no longer skips a request that is waiting, with
no session, for an mdsmap after a forward or a session teardown, if its
caller has already returned (an async create or unlink, or a request
with an unsafe reply): the MDS it goes to has not seen it yet.  It
waits until the request is sent, flushes that session and waits for
it to be safe, so syncfs now waits for an MDS rank to come back, as it
already does for a request sent to it; a forced umount or a reconnect
ends the wait.

A reconnect that starts while an attempt is being built resets the
connection, and queueing the attempt then would send it ahead of
CLIENT_RECONNECT.  Such an attempt is undone instead, its rank hint
included, and the request waits on s_waiting for the session to open.
A replay that cannot be built is sent again once the session is open.
If the CLIENT_RECONNECT itself cannot be built, the requests that
went to s_waiting meanwhile are woken all the same: the session is
put back as it was, and nothing else would wake them.

An async create or unlink may still fail with -EJUKEBOX, for the
caller to redo it synchronously, but only on the submitting thread's
first dispatch.  Once it is submitted, the caller relies on it, and a
later dispatch waits for the session like a sync request does.  A
forwarded async create whose old session was closed meanwhile has no
auth cap left to move; the reply brings the caps the new MDS issues.

req->r_request is replaced only when the new attempt is queued, so a
replay after an unsafe reply always resends the message the MDS
executed.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       |   10 +
 fs/ceph/mds_client.c | 1008 ++++++++++++++++++++++++++++++++++++++++++++------
 fs/ceph/mds_client.h |   61 +++
 3 files changed, 966 insertions(+), 113 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 2431e48a62ff..e7e74f87faf0 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -2589,6 +2589,16 @@ static int flush_mdlog_and_wait_inode_unsafe_requests(struct inode *inode)
 		unsigned int max_sessions;
 		int i;
 
+		/*
+		 * r_session is set before the message is built and queued
+		 * without mdsc->mutex.  Let the newest requests be queued
+		 * first, so the flush does not overtake them.
+		 */
+		if (req1)
+			ceph_mdsc_wait_for_dispatch(req1);
+		if (req2)
+			ceph_mdsc_wait_for_dispatch(req2);
+
 		mutex_lock(&mdsc->mutex);
 		max_sessions = mdsc->max_sessions;
 
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 62dca8eeac43..65baa43dad45 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -1945,13 +1945,28 @@ static void cleanup_session_requests(struct ceph_mds_client *mdsc,
 			mapping_set_error(req->r_unsafe_dir->i_mapping, -EIO);
 		__unregister_request(mdsc, req);
 	}
-	/* zero r_attempts, so kick_requests() will re-send requests */
+	/*
+	 * Zero r_attempts so that the following kick_requests() will
+	 * re-send the request.  If a dispatch owner is currently in the
+	 * send window (CEPH_MDS_R_DISPATCHING set), a concurrent
+	 * kick_requests() could not pick the request up and the resend
+	 * request would be lost; set CEPH_MDS_R_RESEND instead and let
+	 * the owner re-evaluate the request when it releases dispatch
+	 * ownership.
+	 */
 	idx = 0;
 	xa_for_each(&mdsc->request_tree, idx, req) {
-		if (req->r_session &&
-		    req->r_session->s_mds == session->s_mds) {
+		/*
+		 * Only this session's requests: one already queued on a
+		 * newer session of the same rank must keep its attempt
+		 * (and CEPH_MDS_R_QUEUED, which locks.c relies on).
+		 */
+		if (req->r_session == session) {
 			req->r_attempts = 0;
 			clear_bit(CEPH_MDS_R_QUEUED, &req->r_req_flags);
+			if (test_bit(CEPH_MDS_R_DISPATCHING,
+				     &req->r_req_flags))
+				set_bit(CEPH_MDS_R_RESEND, &req->r_req_flags);
 		}
 	}
 	mutex_unlock(&mdsc->mutex);
@@ -2861,6 +2876,7 @@ ceph_mdsc_create_request(struct ceph_mds_client *mdsc, int op, int mode)
 	req->r_started = jiffies;
 	req->r_start_latency = ktime_get();
 	req->r_resend_mds = -1;
+	req->r_send_resend_mds = -1;
 	INIT_LIST_HEAD(&req->r_unsafe_dir_item);
 	INIT_LIST_HEAD(&req->r_unsafe_target_item);
 	req->r_fmode = -1;
@@ -2870,6 +2886,7 @@ ceph_mdsc_create_request(struct ceph_mds_client *mdsc, int op, int mode)
 	init_completion(&req->r_completion);
 	init_completion(&req->r_safe_completion);
 	INIT_LIST_HEAD(&req->r_unsafe_item);
+	INIT_LIST_HEAD(&req->r_aux_item);
 
 	ktime_get_coarse_real_ts64(&req->r_stamp);
 
@@ -3262,7 +3279,7 @@ find_legacy_request_head(void *p, u64 features)
 }
 
 /*
- * called under mdsc->mutex
+ * Called without mdsc->mutex, by the dispatch owner of @req.
  */
 static struct ceph_msg *create_request_message(struct ceph_mds_session *session,
 					       struct ceph_mds_request *req,
@@ -3312,10 +3329,16 @@ static struct ceph_msg *create_request_message(struct ceph_mds_session *session,
 			 * Transfer CEPH_CAP_PIN from the old parent to the new one.
 			 * The pin was taken earlier in ceph_mdsc_submit_request().
 			 */
+			ceph_get_cap_refs(ceph_inode(correct_dir), CEPH_CAP_PIN);
+			/*
+			 * This runs without mdsc->mutex; the abort path in
+			 * ceph_mdsc_wait_request() reads r_parent under it.
+			 */
+			mutex_lock(&mdsc->mutex);
+			req->r_parent = correct_dir;
+			mutex_unlock(&mdsc->mutex);
 			ceph_put_cap_refs(ceph_inode(old_parent), CEPH_CAP_PIN);
 			iput(old_parent);
-			req->r_parent = correct_dir;
-			ceph_get_cap_refs(ceph_inode(req->r_parent), CEPH_CAP_PIN);
 		}
 	}
 
@@ -3471,7 +3494,7 @@ static struct ceph_msg *create_request_message(struct ceph_mds_session *session,
 
 	end = msg->front.iov_base + msg->front.iov_len;
 
-	lhead->mdsmap_epoch = cpu_to_le32(mdsc->mdsmap->m_epoch);
+	lhead->mdsmap_epoch = cpu_to_le32(req->r_send_mdsmap_epoch);
 	lhead->op = cpu_to_le32(req->r_op);
 	lhead->caller_uid = cpu_to_le32(from_kuid(&init_user_ns,
 						  caller_fsuid));
@@ -3573,7 +3596,7 @@ static void complete_request(struct ceph_mds_client *mdsc,
 
 static int __prepare_send_request(struct ceph_mds_session *session,
 				  struct ceph_mds_request *req,
-				  bool drop_cap_releases)
+				  bool replay, struct ceph_msg **built)
 {
 	struct ceph_mds_client *mdsc = session->s_mdsc;
 	struct ceph_client *cl = mdsc->fsc->client;
@@ -3581,6 +3604,8 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 	struct ceph_mds_request_head *nhead;
 	struct ceph_msg *msg;
 	int flags = 0, old_max_retry;
+	int attempts = req->r_send_attempts;
+	int num_fwd = req->r_send_num_fwd;
 	bool old_version = !test_bit(CEPHFS_FEATURE_32BITS_RETRY_FWD,
 				     &session->s_features);
 
@@ -3588,26 +3613,42 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 	 * Avoid infinite retrying after overflow. The client will
 	 * increase the retry count and if the MDS is old version,
 	 * so we limit to retry at most 256 times.
+	 *
+	 * r_attempts was already incremented under mdsc->mutex by the
+	 * caller (__do_request or replay_unsafe_requests), which also
+	 * copied it to r_send_attempts, so the actual retry count is
+	 * attempts - 1 and we skip the check on the first dispatch
+	 * (attempts == 1).  Use the copy: r_attempts itself may be
+	 * reset concurrently by cleanup_session_requests() or
+	 * handle_forward() while this runs without mdsc->mutex.
 	 */
-	if (req->r_attempts) {
-	       old_max_retry = sizeof_field(struct ceph_mds_request_head,
-					    num_retry);
-	       old_max_retry = 1 << (old_max_retry * BITS_PER_BYTE);
-	       if ((old_version && req->r_attempts >= old_max_retry) ||
-		   ((uint32_t)req->r_attempts >= U32_MAX)) {
+	if (attempts > 1) {
+		old_max_retry = sizeof_field(struct ceph_mds_request_head,
+					     num_retry);
+		old_max_retry = 1 << (old_max_retry * BITS_PER_BYTE);
+		if ((old_version && (attempts - 1) >= old_max_retry) ||
+		    ((uint32_t)(attempts - 1) >= U32_MAX)) {
 			pr_warn_ratelimited_client(cl, "request tid %llu seq overflow\n",
 						   req->r_tid);
 			return -EMULTIHOP;
-	       }
+		}
 	}
-
-	req->r_attempts++;
 	doutc(cl, "%p tid %lld %s (attempt %d)\n", req, req->r_tid,
-	      ceph_mds_op_name(req->r_op), req->r_attempts);
+	      ceph_mds_op_name(req->r_op), attempts);
 
 	if (test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags)) {
 		void *p;
 
+		/*
+		 * An unsafe reply to an earlier attempt that arrived after
+		 * do_request() checked for it: the MDS has the request.
+		 * Leave its message alone, it may still be on the
+		 * connection's queue; admit_attempt() does not queue
+		 * anything for this attempt.
+		 */
+		if (!replay)
+			return 0;
+
 		/*
 		 * Replay.  Do not regenerate message (and rebuild
 		 * paths, etc.); just use the original message.
@@ -3625,10 +3666,10 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 		if (req->r_target_inode)
 			lhead->ino = cpu_to_le64(ceph_ino(req->r_target_inode));
 
-		lhead->num_retry = req->r_attempts - 1;
+		lhead->num_retry = attempts - 1;
 		if (!old_version) {
 			nhead = (struct ceph_mds_request_head*)msg->front.iov_base;
-			nhead->ext_num_retry = cpu_to_le32(req->r_attempts - 1);
+			nhead->ext_num_retry = cpu_to_le32(attempts - 1);
 		}
 
 		/* remove cap/dentry releases from message */
@@ -3642,20 +3683,25 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 		return 0;
 	}
 
-	if (req->r_request) {
-		ceph_msg_put(req->r_request);
-		req->r_request = NULL;
-	}
-	msg = create_request_message(session, req, drop_cap_releases);
-	if (IS_ERR(msg)) {
-		req->r_err = PTR_ERR(msg);
-		return PTR_ERR(msg);
-	}
-	req->r_request = msg;
+	/*
+	 * Build into *built; __send_request() replaces req->r_request
+	 * with it only if the attempt is admitted.  An unsafe reply to an
+	 * earlier attempt may arrive meanwhile, and a later replay must
+	 * then find the message the MDS executed.
+	 */
+	msg = create_request_message(session, req, replay);
+	if (IS_ERR(msg))
+		return PTR_ERR(msg);	/* __send_request() handles it */
+	*built = msg;
 
-	/* oldest_client_tid is written by __queue_request() */
+	/*
+	 * __queue_request() writes oldest_client_tid again under
+	 * mdsc->mutex, and only a queued message is ever replayed: this
+	 * value is never sent.
+	 */
 	lhead = find_legacy_request_head(msg->front.iov_base,
 					 session->s_con.peer_features);
+	lhead->oldest_client_tid = cpu_to_le64(READ_ONCE(mdsc->oldest_tid));
 	if (test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags))
 		flags |= CEPH_MDS_FLAG_REPLAY;
 	if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags))
@@ -3663,12 +3709,12 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 	if (req->r_parent)
 		flags |= CEPH_MDS_FLAG_WANT_DENTRY;
 	lhead->flags = cpu_to_le32(flags);
-	lhead->num_fwd = req->r_num_fwd;
-	lhead->num_retry = req->r_attempts - 1;
+	lhead->num_fwd = num_fwd;
+	lhead->num_retry = attempts - 1;
 	if (!old_version) {
 		nhead = (struct ceph_mds_request_head*)msg->front.iov_base;
-		nhead->ext_num_fwd = cpu_to_le32(req->r_num_fwd);
-		nhead->ext_num_retry = cpu_to_le32(req->r_attempts - 1);
+		nhead->ext_num_fwd = cpu_to_le32(num_fwd);
+		nhead->ext_num_retry = cpu_to_le32(attempts - 1);
 	}
 
 	doutc(cl, " r_parent = %p\n", req->r_parent);
@@ -3690,17 +3736,18 @@ static int __prepare_send_request(struct ceph_mds_session *session,
  *    waiter is interrupted, and decides whether to send a separate
  *    interrupt request from CEPH_MDS_R_QUEUED.
  *
- * The replay of an unsafe request keeps its original message.
+ * @rebuilt is false for the replay of an unsafe request, which keeps its
+ * original message.
  */
 static void __queue_request(struct ceph_mds_client *mdsc,
 			    struct ceph_mds_session *session,
-			    struct ceph_mds_request *req)
+			    struct ceph_mds_request *req, bool rebuilt)
 {
 	struct ceph_msg *msg = req->r_request;
 
 	lockdep_assert_held(&mdsc->mutex);
 
-	if (!test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags)) {
+	if (rebuilt) {
 		struct ceph_mds_request_head_legacy *lhead;
 
 		lhead = find_legacy_request_head(msg->front.iov_base,
@@ -3718,39 +3765,343 @@ static void __queue_request(struct ceph_mds_client *mdsc,
 }
 
 /*
- * called under mdsc->mutex
+ * Decide whether the attempt the dispatch owner has just built may
+ * still be queued.  Called under mdsc->mutex, in the critical section
+ * that queues it, so that the decision and the publication are one
+ * step for every other context that takes the mutex.
+ *
+ * The attempt is not queued if, while it was built without the mutex,
+ *  - the request was unregistered (a reply, a session teardown),
+ *  - a forward or a session teardown dropped it: they zero r_attempts,
+ *    which the owner had raised for it, and set CEPH_MDS_R_RESEND, so
+ *    the owner restarts the dispatch and the request is not lost,
+ *  - the request was aborted (or got its result).  The MDS has not
+ *    seen this attempt, so not sending it is the same as aborting the
+ *    request before it was dispatched.
+ * The replay of a request on reconnect is sent even if it was aborted
+ * or got an unsafe result: that is what the replay is for.
+ * __send_request() handles a reconnect that started meanwhile before
+ * calling this.
  */
-static int __send_request(struct ceph_mds_session *session,
-			  struct ceph_mds_request *req,
-			  bool drop_cap_releases)
+static bool admit_attempt(struct ceph_mds_client *mdsc,
+			  struct ceph_mds_request *req, bool replay)
 {
-	int err;
+	lockdep_assert_held(&mdsc->mutex);
 
+	if (xa_load(&mdsc->request_tree, req->r_tid) != req)
+		return false;
+	if (!req->r_attempts)
+		return false;
+	if (replay)
+		return true;
+	/*
+	 * An unsafe reply to an earlier attempt may have come in while
+	 * this one was built as a new request: the MDS has executed it,
+	 * and only the reconnect replay may send it again.
+	 */
+	return !req->r_err &&
+	       !test_bit(CEPH_MDS_R_GOT_RESULT, &req->r_req_flags) &&
+	       !test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags);
+}
+
+/*
+ * Send the attempt of @req whose dispatch the caller owns
+ * (CEPH_MDS_R_DISPATCHING).  The message is built without mdsc->mutex;
+ * admit_attempt() and __queue_request() then run under it.  Returns
+ * with mdsc->mutex held.
+ *
+ * @replay sends the original message of an unsafe request (or rebuilds
+ * an old one) with CEPH_MDS_FLAG_REPLAY; @reconnect is set only by
+ * replay_unsafe_requests(), which sends it as part of a reconnect.
+ */
+static int __send_request(struct ceph_mds_client *mdsc,
+			  struct ceph_mds_session *session,
+			  struct ceph_mds_request *req, bool replay,
+			  bool reconnect)
+{
+	struct ceph_msg *built = NULL;
+	int err = 0;
+
+	lockdep_assert_not_held(&mdsc->mutex);
 	trace_ceph_mdsc_send_request(session, req);
 
-	err = __prepare_send_request(session, req, drop_cap_releases);
-	if (!err)
-		__queue_request(session->s_mdsc, session, req);
+again:
+	/*
+	 * Don't build a message admit_attempt() is going to refuse: the
+	 * build consumes cap and dentry lease releases.  The caller of
+	 * the request waits for us in ceph_mdsc_wait_request() before it
+	 * drops the locks the build relies on (r_parent's i_rwsem).
+	 */
+	if (replay || !test_bit(CEPH_MDS_R_ABORTED, &req->r_req_flags))
+		err = __prepare_send_request(session, req, replay, &built);
 
-	return err;
+	mutex_lock(&mdsc->mutex);
+	if (err) {
+		/*
+		 * do_request() fails the request itself.  A replay that
+		 * could not be built is sent again once the session is
+		 * open: the caller hands the dispatch over to
+		 * __do_request() on CEPH_MDS_R_RESEND, which parks it on
+		 * s_waiting, and it goes out as a new attempt.  (An
+		 * unsafe request has CEPH_MDS_R_GOT_RESULT, so
+		 * do_request() does not send it again; only -EMULTIHOP
+		 * against an old MDS fails its replay.)
+		 */
+		if (replay && xa_load(&mdsc->request_tree, req->r_tid) == req) {
+			doutc(mdsc->fsc->client,
+			      "tid %llu: replay build failed %d, resending\n",
+			      req->r_tid, err);
+			req->r_attempts = 0;
+			/* only the MDS that may have done it can tell */
+			req->r_resend_mds = session->s_mds;
+			set_bit(CEPH_MDS_R_RESEND, &req->r_req_flags);
+		}
+		return err;
+	}
+	/*
+	 * A replay of an old request was rebuilt, but an unsafe reply to
+	 * it came in meanwhile: the MDS has executed the message already
+	 * in r_request, and only that one may be replayed (the rebuilt
+	 * paths may already reflect the reply's d_move).
+	 */
+	if (replay && built &&
+	    test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags)) {
+		mutex_unlock(&mdsc->mutex);
+		ceph_msg_put(built);
+		built = NULL;
+		goto again;
+	}
+	/*
+	 * A reconnect started while this attempt was built: it has reset
+	 * the connection, and queueing the attempt now would send it on
+	 * the new connection ahead of CLIENT_RECONNECT.  This attempt was
+	 * never queued, so undo it, as a forward does: the dispatch
+	 * restarts and parks the request on s_waiting until the session
+	 * is open, the reconnect replay leaves it alone (r_attempts is 0),
+	 * and an abort meanwhile drops it without sending it.  The rank
+	 * hint do_request() cleared is put back, unless a forward set a
+	 * new one meanwhile: a teardown or an earlier unbuildable replay
+	 * may have left it, and only that MDS knows whether it ran an
+	 * earlier attempt.
+	 */
+	if (!reconnect && (built || replay) &&
+	    (session->s_state == CEPH_MDS_SESSION_RECONNECTING ||
+	     session->s_state == CEPH_MDS_SESSION_RESTARTING)) {
+		if (xa_load(&mdsc->request_tree, req->r_tid) == req) {
+			doutc(mdsc->fsc->client,
+			      "tid %llu: mds%d reconnecting, parking\n",
+			      req->r_tid, session->s_mds);
+			req->r_attempts = 0;
+			if (req->r_resend_mds < 0)
+				req->r_resend_mds = req->r_send_resend_mds;
+			set_bit(CEPH_MDS_R_RESEND, &req->r_req_flags);
+		}
+	} else if ((built || replay) && admit_attempt(mdsc, req, replay)) {
+		if (built) {
+			if (req->r_request)
+				ceph_msg_put(req->r_request);
+			req->r_request = built;
+			built = NULL;
+			__queue_request(mdsc, session, req, true);
+		} else {
+			__queue_request(mdsc, session, req, false);
+		}
+	}
+	if (built)
+		ceph_msg_put(built);
+	return 0;
+}
+
+/*
+ * Release dispatch ownership of @req and wake up anyone waiting for
+ * it in wait_for_dispatch(): replay_unsafe_requests() before it
+ * replays the request itself, and ceph_mdsc_sync() before it flushes
+ * the session the request was queued on.
+ */
+static void release_dispatch(struct ceph_mds_request *req)
+{
+	clear_bit_unlock(CEPH_MDS_R_DISPATCHING, &req->r_req_flags);
+	/*
+	 * Pairs with smp_mb__after_atomic() in wait_for_dispatch():
+	 * either the waiter sees DISPATCHING clear, or this sees
+	 * r_dispatch_waiters raised and wakes it up.  The plain read keeps
+	 * the common, no-waiter path free of the shared bit_wait_table.
+	 * r_dispatch_waiters is left for the waiters to drop: a waiter that
+	 * has not gone to sleep yet when this dispatch is followed by a
+	 * new claim (a consumed CEPH_MDS_R_RESEND) must still be woken by
+	 * the next release.  wake_up_bit() wakes every waiter, since
+	 * wait_on_bit() waiters are not exclusive.
+	 */
+	smp_mb__after_atomic();
+	if (atomic_read(&req->r_dispatch_waiters))
+		wake_up_bit(&req->r_req_flags, CEPH_MDS_R_DISPATCHING);
+}
+
+/*
+ * Wait until no context owns the dispatch of @req.  Called without
+ * mdsc->mutex, with a reference on @req.  The owner never waits for
+ * anything the callers hold (session->s_mutex, s_umount) in its send
+ * window.
+ */
+static void wait_for_dispatch(struct ceph_mds_request *req)
+{
+	/*
+	 * Ask release_dispatch() for a wake-up.  The count stays raised
+	 * until this waiter has seen the bit clear, so a release that
+	 * comes before the waiter sleeps and is followed by a new claim
+	 * does not use up the wake-up: the next release wakes it again.
+	 */
+	atomic_inc(&req->r_dispatch_waiters);
+	/*
+	 * Order the count before the DISPATCHING test in wait_on_bit();
+	 * pairs with smp_mb__after_atomic() in release_dispatch().
+	 */
+	smp_mb__after_atomic();
+	wait_on_bit(&req->r_req_flags, CEPH_MDS_R_DISPATCHING,
+		    TASK_UNINTERRUPTIBLE);
+	atomic_dec(&req->r_dispatch_waiters);
+}
+
+/*
+ * For fsync: wait until @req, if a dispatch owner is building its
+ * message, has been queued (or dropped), so that a flush of the MDS
+ * journal sent afterwards follows it on the connection.
+ */
+void ceph_mdsc_wait_for_dispatch(struct ceph_mds_request *req)
+{
+	wait_for_dispatch(req);
+}
+
+/*
+ * Claim dispatch ownership of @req for a context that is about to run
+ * it through __do_request().  Called under mdsc->mutex, in the same
+ * critical section that decided the request needs a dispatch, so that
+ * no other context can send, park or finish the request in between.
+ *
+ * Returns false if another context owns the dispatch.  The request is
+ * then flagged with CEPH_MDS_R_RESEND for the owner to re-evaluate
+ * when it releases ownership, and the caller must not dispatch it.
+ */
+static bool claim_dispatch(struct ceph_mds_client *mdsc,
+			   struct ceph_mds_request *req)
+{
+	lockdep_assert_held(&mdsc->mutex);
+
+	if (test_and_set_bit(CEPH_MDS_R_DISPATCHING, &req->r_req_flags)) {
+		set_bit(CEPH_MDS_R_RESEND, &req->r_req_flags);
+		return false;
+	}
+	return true;
+}
+
+/*
+ * An async request whose session is not usable fails with -EJUKEBOX, and
+ * its caller retries it as a sync request.  Only the submitting thread,
+ * before any attempt of it was queued, may fail it so: once
+ * ceph_mdsc_submit_request() has returned 0, the caller has linked the
+ * new inode or dropped the dentry and set its async bits, and only the
+ * MDS's result clears them.  Any other dispatch (a forward, a kick, a
+ * resend after a refused or unbuildable attempt) waits for the session
+ * like a sync request does.
+ */
+static bool async_fails_now(struct ceph_mds_request *req, bool may_fail)
+{
+	return may_fail && test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags) &&
+	       !test_bit(CEPH_MDS_R_QUEUED, &req->r_req_flags);
 }
 
 /*
  * send request, or put it on the appropriate wait list.
+ *
+ * The caller must own the dispatch of @req: it has claimed
+ * CEPH_MDS_R_DISPATCHING under mdsc->mutex (claim_dispatch(), or
+ * __register_request() for a new request), and this function releases
+ * it.
+ *
+ * @submitter is true when called from ceph_mdsc_submit_request(), in
+ * the thread that submits @req.
  */
-static void __do_request(struct ceph_mds_client *mdsc,
-			struct ceph_mds_request *req)
+static int do_request(struct ceph_mds_client *mdsc,
+		      struct ceph_mds_request *req, bool submitter)
 {
 	struct ceph_client *cl = mdsc->fsc->client;
 	struct ceph_mds_session *session = NULL;
 	int mds = -1;
 	int err = 0;
+	int ret = 0;
+	bool first = true;
+	bool unsafe;
 	bool random;
 
+restart:
+	/* re-entry from the resend loop below: reset per-pass state */
+	session = NULL;
+	err = 0;
+	mutex_lock(&mdsc->mutex);
+
+	/*
+	 * r_attempts only counts protocol send attempts now.  Dispatch
+	 * ownership is claimed separately via CEPH_MDS_R_DISPATCHING
+	 * under mdsc->mutex, by the context that hands the request over
+	 * to this function, and held across the unlocked prepare/send
+	 * window: only one context may rebuild and send req->r_request
+	 * at a time.  A racing kick_requests(), __wake_requests() or
+	 * handle_forward() that finds the claim set does not dispatch
+	 * the request itself.
+	 *
+	 * cleanup_session_requests() and handle_forward() may zero
+	 * r_attempts while the owner is in flight; instead of racing,
+	 * they set CEPH_MDS_R_RESEND and the owner consumes it when
+	 * releasing ownership below.
+	 */
+	WARN_ON_ONCE(!test_bit(CEPH_MDS_R_DISPATCHING, &req->r_req_flags));
+	/*
+	 * Owning the dispatch supersedes any pending resend request: the
+	 * dispatch about to happen below is the re-evaluation.  RESEND
+	 * set later, while the send window is open, is consumed by the
+	 * release path at the bottom.
+	 */
+	clear_bit(CEPH_MDS_R_RESEND, &req->r_req_flags);
+
+	/*
+	 * Reject stale work.  The state that made the caller hand the
+	 * request over may have changed before the mutex was taken
+	 * again: a safe reply may have unregistered it (GOT_RESULT is
+	 * set only later, outside the mutex), or it may have been sent
+	 * already.  A request that needs to be sent again has its
+	 * r_attempts zeroed by cleanup_session_requests() or
+	 * handle_forward() first; one that has not been sent yet (new,
+	 * or parked on a wait list) still has r_attempts == 0.
+	 */
+	if (xa_load(&mdsc->request_tree, req->r_tid) != req) {
+		doutc(cl, "tid %llu is not registered, dropping\n",
+		      req->r_tid);
+		release_dispatch(req);
+		goto no_dispatch;
+	}
 	if (req->r_err || test_bit(CEPH_MDS_R_GOT_RESULT, &req->r_req_flags)) {
 		if (test_bit(CEPH_MDS_R_ABORTED, &req->r_req_flags))
 			__unregister_request(mdsc, req);
-		return;
+		/*
+		 * The request is done (or dead) and must not be sent
+		 * again; release the dispatch ownership.
+		 */
+		release_dispatch(req);
+		goto no_dispatch;
+	}
+	/*
+	 * The MDS has executed a request that got an unsafe reply.  It is
+	 * sent again only as a replay of its original message: by
+	 * replay_unsafe_requests() on reconnect, or from here when an MDS
+	 * forwarded the replay (handle_forward() zeroes r_attempts).  An
+	 * unsafe request with r_attempts set has nothing to send here.
+	 */
+	unsafe = test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags);
+	if (req->r_attempts) {
+		doutc(cl, "tid %llu already sent (attempt %d), dropping\n",
+		      req->r_tid, req->r_attempts);
+		release_dispatch(req);
+		goto no_dispatch;
 	}
 
 	if (READ_ONCE(mdsc->fsc->mount_state) == CEPH_MOUNT_FENCE_IO) {
@@ -3779,8 +4130,9 @@ static void __do_request(struct ceph_mds_client *mdsc,
 			doutc(cl, "no mdsmap, waiting for map\n");
 			trace_ceph_mdsc_suspend_request(mdsc, session, req,
 							ceph_mdsc_suspend_reason_no_mdsmap);
+			list_del_init(&req->r_wait);
 			list_add(&req->r_wait, &mdsc->waiting_for_map);
-			return;
+			goto out_session;
 		}
 		if (!(mdsc->fsc->mount_options->flags &
 		      CEPH_MOUNT_OPT_MOUNTWAIT) &&
@@ -3795,15 +4147,16 @@ static void __do_request(struct ceph_mds_client *mdsc,
 	mds = __choose_mds(mdsc, req, &random);
 	if (mds < 0 ||
 	    ceph_mdsmap_get_state(mdsc->mdsmap, mds) < CEPH_MDS_STATE_ACTIVE) {
-		if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags)) {
+		if (async_fails_now(req, submitter && first)) {
 			err = -EJUKEBOX;
 			goto finish;
 		}
 		doutc(cl, "no mds or not active, waiting for map\n");
 		trace_ceph_mdsc_suspend_request(mdsc, session, req,
 						ceph_mdsc_suspend_reason_no_active_mds);
+		list_del_init(&req->r_wait);
 		list_add(&req->r_wait, &mdsc->waiting_for_map);
-		return;
+		goto out_session;
 	}
 
 	/* get, open session */
@@ -3836,7 +4189,7 @@ static void __do_request(struct ceph_mds_client *mdsc,
 		 * inodes are bound to the session. Just return -EJUKEBOX and
 		 * let the caller retry a sync request in that case.
 		 */
-		if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags)) {
+		if (async_fails_now(req, submitter && first)) {
 			err = -EJUKEBOX;
 			goto out_session;
 		}
@@ -3850,6 +4203,7 @@ static void __do_request(struct ceph_mds_client *mdsc,
 			if (ceph_test_mount_opt(mdsc->fsc, CLEANRECOVER)) {
 				trace_ceph_mdsc_suspend_request(mdsc, session, req,
 								ceph_mdsc_suspend_reason_rejected);
+				list_del_init(&req->r_wait);
 				list_add(&req->r_wait, &mdsc->waiting_for_map);
 			} else {
 				err = -EACCES;
@@ -3868,13 +4222,37 @@ static void __do_request(struct ceph_mds_client *mdsc,
 		}
 		trace_ceph_mdsc_suspend_request(mdsc, session, req,
 						ceph_mdsc_suspend_reason_session);
+		list_del_init(&req->r_wait);
 		list_add(&req->r_wait, &session->s_waiting);
 		goto out_session;
 	}
 
-	/* send request */
+	/*
+	 * Everything that handle_forward() and cleanup_session_requests()
+	 * may rewrite under mdsc->mutex while the send window is open is
+	 * read or reset here, before the mutex is dropped: a forward
+	 * that arrives in the window sets a new r_resend_mds and
+	 * CEPH_MDS_R_RESEND, and must not be undone by this dispatch.
+	 */
+	req->r_attempts++;
+	req->r_send_attempts = req->r_attempts;
+	req->r_send_num_fwd = req->r_num_fwd;
+	req->r_send_resend_mds = req->r_resend_mds;
 	req->r_resend_mds = -1;   /* forget any previous mds hint */
+	/*
+	 * A request being sent must not stay on a wait list, where a
+	 * later __wake_requests() would find it again.
+	 */
+	list_del_init(&req->r_wait);
+	/*
+	 * The message is built without mdsc->mutex, and a new mdsmap
+	 * may replace and free mdsc->mdsmap meanwhile: take the epoch
+	 * to encode now.
+	 */
+	req->r_send_mdsmap_epoch = mdsc->mdsmap->m_epoch;
+	mutex_unlock(&mdsc->mutex);
 
+	/* send request */
 	if (req->r_request_started == 0)   /* note request start time */
 		req->r_request_started = jiffies;
 
@@ -3885,8 +4263,20 @@ static void __do_request(struct ceph_mds_client *mdsc,
 	 * it the request will be forwarded.
 	 *
 	 * And then the auth cap will be changed.
+	 *
+	 * The submitting thread gets here with a nonzero forward count
+	 * only when a forward arrived while its first send was in flight
+	 * and it consumed CEPH_MDS_R_RESEND.  The new inode is linked to
+	 * the dentry by ceph_finish_async_create(), which this thread runs
+	 * only after ceph_mdsc_submit_request() returns, so it must not
+	 * wait for CEPH_DENTRY_ASYNC_CREATE_BIT.  There is no auth cap to
+	 * move yet either: ceph_finish_async_create() adds it on
+	 * req->r_session, which this pass has already switched to the
+	 * new session.
 	 */
-	if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags) && req->r_num_fwd) {
+	if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags) &&
+	    req->r_send_num_fwd &&
+	    !(submitter && !d_inode(req->r_dentry))) {
 		struct ceph_dentry_info *di = ceph_dentry(req->r_dentry);
 		struct ceph_inode_info *ci;
 		struct ceph_cap *cap;
@@ -3902,6 +4292,7 @@ static void __do_request(struct ceph_mds_client *mdsc,
 			err = wait_on_bit(&di->flags, CEPH_DENTRY_ASYNC_CREATE_BIT,
 					  TASK_KILLABLE);
 			if (err) {
+				mutex_lock(&mdsc->mutex);
 				mutex_lock(&req->r_fill_mutex);
 				set_bit(CEPH_MDS_R_ABORTED, &req->r_req_flags);
 				mutex_unlock(&req->r_fill_mutex);
@@ -3913,7 +4304,13 @@ static void __do_request(struct ceph_mds_client *mdsc,
 
 		spin_lock(&ci->i_ceph_lock);
 		cap = ci->i_auth_cap;
-		if (test_bit(CEPH_I_ASYNC_CREATE_BIT, &ci->i_ceph_flags) &&
+		/*
+		 * No auth cap: the session it was on has been closed, and
+		 * its caps removed.  There is none to move; the reply
+		 * brings the caps the new MDS issues.
+		 */
+		if (cap &&
+		    test_bit(CEPH_I_ASYNC_CREATE_BIT, &ci->i_ceph_flags) &&
 		    mds != cap->mds) {
 			doutc(cl, "session changed for auth cap %d -> %d\n",
 			      cap->session->s_mds, session->s_mds);
@@ -3937,41 +4334,132 @@ static void __do_request(struct ceph_mds_client *mdsc,
 		spin_unlock(&ci->i_ceph_lock);
 	}
 
-	err = __send_request(session, req, false);
+	err = __send_request(mdsc, session, req, unsafe, false);
+	/*
+	 * Once an attempt is queued, a later failure of this dispatch is
+	 * the request's result, not a submit failure: the caller must not
+	 * retry it.  Until then it is, even after a resend pass.
+	 */
+	if (test_bit(CEPH_MDS_R_QUEUED, &req->r_req_flags))
+		first = false;
+	/*
+	 * An attempt that was not queued because the request was aborted
+	 * meanwhile is dropped here, as it would have been had the abort
+	 * come before this dispatch.
+	 */
+	if (!err && !test_bit(CEPH_MDS_R_QUEUED, &req->r_req_flags) &&
+	    test_bit(CEPH_MDS_R_ABORTED, &req->r_req_flags) &&
+	    xa_load(&mdsc->request_tree, req->r_tid) == req)
+		__unregister_request(mdsc, req);
 
 out_session:
 	ceph_put_mds_session(session);
 finish:
-	if (err) {
+	/*
+	 * The message may have been built, and failed to build, without
+	 * the mutex: a reply to an earlier attempt may have completed or
+	 * unregistered the request meanwhile, or got an unsafe reply, in
+	 * which case the safe reply completes it.
+	 */
+	if (err && xa_load(&mdsc->request_tree, req->r_tid) == req &&
+	    !test_bit(CEPH_MDS_R_GOT_RESULT, &req->r_req_flags) &&
+	    !test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags)) {
 		doutc(cl, "early error %d\n", err);
 		req->r_err = err;
 		complete_request(mdsc, req);
+		list_del_init(&req->r_wait);
 		__unregister_request(mdsc, req);
+		if (first)
+			ret = err;
 	}
-	return;
+	/*
+	 * If a session teardown or a forward observed this request while
+	 * the mutex was dropped above, it set CEPH_MDS_R_RESEND under the
+	 * mutex: keep the dispatch ownership and re-evaluate, unless the
+	 * request has already been unregistered (error path above, or a
+	 * racing reply).  The next pass rejects the work if nothing
+	 * zeroed r_attempts meanwhile.  Otherwise release the ownership.
+	 */
+	if (test_and_clear_bit(CEPH_MDS_R_RESEND, &req->r_req_flags) &&
+	    xa_load(&mdsc->request_tree, req->r_tid) == req) {
+		mutex_unlock(&mdsc->mutex);
+		goto restart;
+	}
+	release_dispatch(req);
+no_dispatch:
+	mutex_unlock(&mdsc->mutex);
+	return ret;
 }
 
 /*
- * called under mdsc->mutex
+ * Dispatch @req, whose dispatch ownership the caller has claimed with
+ * claim_dispatch() and holds a reference on.
  */
+static void __do_request(struct ceph_mds_client *mdsc,
+			 struct ceph_mds_request *req)
+{
+	do_request(mdsc, req, false);
+}
+
 static void __wake_requests(struct ceph_mds_client *mdsc,
 			    struct list_head *head)
 {
 	struct ceph_client *cl = mdsc->fsc->client;
-	struct ceph_mds_request *req;
-	LIST_HEAD(tmp_list);
-
-	list_splice_init(head, &tmp_list);
+	struct ceph_mds_request *req, *nreq;
+	LIST_HEAD(wake_list);
 
-	while (!list_empty(&tmp_list)) {
-		req = list_entry(tmp_list.next,
-				 struct ceph_mds_request, r_wait);
+	/*
+	 * Serialize the splice against the park decision in
+	 * __do_request(): both take mdsc->mutex, so a request cannot
+	 * be parked on @head after we have drained it, and everything
+	 * parked before we take the mutex is moved here.
+	 */
+	mutex_lock(&mdsc->mutex);
+	list_for_each_entry_safe(req, nreq, head, r_wait) {
 		list_del_init(&req->r_wait);
+		/*
+		 * Claim the dispatch in the same critical section that
+		 * delinks the request: no other context can then send,
+		 * park or replay it before the __do_request() below.
+		 * If another context already owns the dispatch, it
+		 * re-evaluates the request when it releases ownership.
+		 */
+		if (!claim_dispatch(mdsc, req))
+			continue;
+		/*
+		 * Pin the request in the same critical section that
+		 * delinks it from the wait list: once r_wait is
+		 * delinked, no list still owns it, so the reference
+		 * keeps the object alive while it is dispatched.
+		 */
+		ceph_mdsc_get_request(req);
+		list_add_tail(&req->r_aux_item, &wake_list);
+	}
+	mutex_unlock(&mdsc->mutex);
+
+	/*
+	 * Dispatch without holding the locks, but pop each node under
+	 * mdsc->mutex: r_aux_item doubles as the collector-ownership
+	 * predicate, so every access to it (collector list_empty()
+	 * checks and these pops) must be serialized by the mutex to
+	 * avoid a real data race on the node.
+	 */
+	mutex_lock(&mdsc->mutex);
+	while (!list_empty(&wake_list)) {
+		req = list_first_entry(&wake_list, struct ceph_mds_request,
+				       r_aux_item);
+		list_del_init(&req->r_aux_item);
+		mutex_unlock(&mdsc->mutex);
+
 		doutc(cl, " wake request %p tid %llu\n", req,
 		      req->r_tid);
 		trace_ceph_mdsc_resume_request(mdsc, req);
 		__do_request(mdsc, req);
+		ceph_mdsc_put_request(req);
+
+		mutex_lock(&mdsc->mutex);
 	}
+	mutex_unlock(&mdsc->mutex);
 }
 
 /*
@@ -3983,8 +4471,12 @@ static void kick_requests(struct ceph_mds_client *mdsc, int mds)
 	struct ceph_client *cl = mdsc->fsc->client;
 	struct ceph_mds_request *req;
 	unsigned long idx;
+	LIST_HEAD(kick_list);
 
 	doutc(cl, "kick_requests mds%d\n", mds);
+
+	/* collect matching requests under the mutex */
+	mutex_lock(&mdsc->mutex);
 	idx = 0;
 	xa_for_each(&mdsc->request_tree, idx, req) {
 		if (test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags))
@@ -3993,12 +4485,41 @@ static void kick_requests(struct ceph_mds_client *mdsc, int mds)
 			continue; /* only new requests */
 		if (req->r_session &&
 		    req->r_session->s_mds == mds) {
-			doutc(cl, " kicking tid %llu\n", req->r_tid);
+			/*
+			 * Claim the dispatch while r_attempts == 0 is
+			 * still known to hold; a request owned by another
+			 * context is re-evaluated by that owner.
+			 */
+			if (!claim_dispatch(mdsc, req))
+				continue;
+			ceph_mdsc_get_request(req);
 			list_del_init(&req->r_wait);
-			trace_ceph_mdsc_resume_request(mdsc, req);
-			__do_request(mdsc, req);
+			list_add_tail(&req->r_aux_item, &kick_list);
 		}
 	}
+	mutex_unlock(&mdsc->mutex);
+
+	/* replay without the mutex */
+	/*
+	 * Same as __wake_requests(): r_aux_item is the collector-ownership
+	 * predicate, so pops are done under mdsc->mutex; the dispatch
+	 * itself runs outside the locks.
+	 */
+	mutex_lock(&mdsc->mutex);
+	while (!list_empty(&kick_list)) {
+		req = list_first_entry(&kick_list, struct ceph_mds_request,
+				       r_aux_item);
+		list_del_init(&req->r_aux_item);
+		mutex_unlock(&mdsc->mutex);
+
+		doutc(cl, " kicking tid %llu\n", req->r_tid);
+		trace_ceph_mdsc_resume_request(mdsc, req);
+		__do_request(mdsc, req);
+		ceph_mdsc_put_request(req);
+
+		mutex_lock(&mdsc->mutex);
+	}
+	mutex_unlock(&mdsc->mutex);
 }
 
 int ceph_mdsc_submit_request(struct ceph_mds_client *mdsc, struct inode *dir,
@@ -4058,13 +4579,24 @@ int ceph_mdsc_submit_request(struct ceph_mds_client *mdsc, struct inode *dir,
 	doutc(cl, "submit_request on %p for inode %p\n", req, dir);
 	mutex_lock(&mdsc->mutex);
 	__register_request(mdsc, req, dir);
-	if (!req->r_err)
-		set_bit(CEPH_MDS_R_SUBMITTED, &req->r_req_flags);
-	trace_ceph_mdsc_submit_request(mdsc, req);
-	__do_request(mdsc, req);
-	err = req->r_err;
+	if (req->r_err) {
+		/* not registered: nothing will complete it */
+		mutex_unlock(&mdsc->mutex);
+		return req->r_err;
+	}
+	/* a new request: nobody else can own its dispatch yet */
+	set_bit(CEPH_MDS_R_DISPATCHING, &req->r_req_flags);
+	set_bit(CEPH_MDS_R_SUBMITTED, &req->r_req_flags);
 	mutex_unlock(&mdsc->mutex);
-	return err;
+
+	trace_ceph_mdsc_submit_request(mdsc, req);
+	/*
+	 * Only an error do_request() set itself before the first attempt
+	 * was queued is a submit failure.  req->r_err may change as soon
+	 * as the attempt is queued: a reply, a forward or a failed resend
+	 * completes the request with an error of its own.
+	 */
+	return do_request(mdsc, req, true);
 }
 
 int ceph_mdsc_wait_request(struct ceph_mds_client *mdsc,
@@ -4124,6 +4656,15 @@ int ceph_mdsc_wait_request(struct ceph_mds_client *mdsc,
 	}
 
 	mutex_unlock(&mdsc->mutex);
+
+	/*
+	 * Another context may own the dispatch and be building a message
+	 * for this request without mdsc->mutex.  The build reads the
+	 * dentry names under the parent i_rwsem that our caller holds
+	 * (CEPH_MDS_R_PARENT_LOCKED, r_old_dentry), so wait for it to
+	 * finish before the caller drops those locks.
+	 */
+	wait_for_dispatch(req);
 	return err;
 }
 
@@ -4459,6 +5000,7 @@ static void handle_forward(struct ceph_mds_client *mdsc,
 	void *p = msg->front.iov_base;
 	void *end = p + msg->front.iov_len;
 	bool aborted = false;
+	bool dispatch = false;
 
 	ceph_decode_need(&p, end, 2*sizeof(u32), bad);
 	next_mds = ceph_decode_32(&p);
@@ -4500,14 +5042,28 @@ static void handle_forward(struct ceph_mds_client *mdsc,
 		clear_bit(CEPH_MDS_R_QUEUED, &req->r_req_flags);
 		req->r_num_fwd = fwd_seq;
 		req->r_resend_mds = next_mds;
-		put_request_session(req);
-		__do_request(mdsc, req);
+		/*
+		 * r_session is left to do_request(), which drops it and
+		 * picks the new session under mdsc->mutex.
+		 */
+		/*
+		 * Take over the dispatch in this critical section.  If a
+		 * dispatch owner is in its send window, leave the resend
+		 * to it: claim_dispatch() sets CEPH_MDS_R_RESEND and the
+		 * owner re-evaluates the request when it releases
+		 * dispatch ownership.  Dispatching it from here as well
+		 * could send it again after the owner has done so, or
+		 * after a safe reply has unregistered it.
+		 */
+		dispatch = claim_dispatch(mdsc, req);
 	}
 	mutex_unlock(&mdsc->mutex);
 
 	/* kick calling process */
 	if (aborted)
 		complete_request(mdsc, req);
+	else if (dispatch)
+		__do_request(mdsc, req);
 	ceph_mdsc_put_request(req);
 	return;
 
@@ -4835,11 +5391,9 @@ static void handle_session(struct ceph_mds_session *session,
 
 	mutex_unlock(&session->s_mutex);
 	if (wake) {
-		mutex_lock(&mdsc->mutex);
 		__wake_requests(mdsc, &session->s_waiting);
 		if (wake == 2)
 			kick_requests(mdsc, mds);
-		mutex_unlock(&mdsc->mutex);
 	}
 	if (op == CEPH_SESSION_CLOSE)
 		ceph_put_mds_session(session);
@@ -4883,39 +5437,203 @@ void ceph_mdsc_release_dir_caps_async(struct ceph_mds_request *req)
 	}
 }
 
+enum {
+	REPLAY_SKIP,		/* already queued by a collector */
+	REPLAY_QUEUED,		/* claimed and queued on the replay list */
+	REPLAY_BUSY,		/* a dispatch owner is in its send window */
+};
+
+/*
+ * Claim dispatch ownership of @req for a replay and queue it on @list.
+ * Called under mdsc->mutex.
+ */
+static int replay_claim_request(struct ceph_mds_client *mdsc,
+				struct ceph_mds_request *req,
+				struct list_head *list)
+{
+	lockdep_assert_held(&mdsc->mutex);
+
+	/*
+	 * A non-empty r_aux_item means the request is already owned by
+	 * a dispatch collector: either this replay queued it on an
+	 * earlier pass, or kick_requests()/__wake_requests() claimed it
+	 * and will run it through __do_request(), which parks it on
+	 * s_waiting while the session is reconnecting.
+	 */
+	if (!list_empty(&req->r_aux_item))
+		return REPLAY_SKIP;
+	/*
+	 * Replay calls __send_request() directly, so it must claim
+	 * dispatch ownership to exclude a concurrent __do_request()
+	 * from the send window.  If another context holds it, the
+	 * caller waits for it to be released and rescans: skipping the
+	 * request would lose it when that dispatch had already queued
+	 * its message on the connection this reconnect has just reset.
+	 */
+	if (test_and_set_bit(CEPH_MDS_R_DISPATCHING, &req->r_req_flags))
+		return REPLAY_BUSY;
+	/* the replay send below supersedes any pending resend */
+	clear_bit(CEPH_MDS_R_RESEND, &req->r_req_flags);
+	ceph_mdsc_get_request(req);
+	req->r_attempts++;
+	req->r_send_attempts = req->r_attempts;
+	req->r_send_num_fwd = req->r_num_fwd;
+	req->r_send_mdsmap_epoch = mdsc->mdsmap->m_epoch;
+	list_del_init(&req->r_wait);
+	list_add_tail(&req->r_aux_item, list);
+	return REPLAY_QUEUED;
+}
+
 /*
  * called under session->mutex.
  */
 static void replay_unsafe_requests(struct ceph_mds_client *mdsc,
 				   struct ceph_mds_session *session)
 {
-	struct ceph_mds_request *req, *nreq;
+	struct ceph_mds_request *req, *nreq, *busy;
 	unsigned long idx;
+	LIST_HEAD(unsafe_list);
+	LIST_HEAD(old_list);
 
 	doutc(mdsc->fsc->client, "mds%d\n", session->s_mds);
 
+	/*
+	 * Collect unsafe and old requests under mdsc->mutex, then
+	 * replay them without it: __send_request() builds the message
+	 * without the mutex and only queues it under the mutex, and
+	 * ceph_mdsc_release_dir_caps_async() schedules work.
+	 */
 	mutex_lock(&mdsc->mutex);
-	list_for_each_entry_safe(req, nreq, &session->s_unsafe, r_unsafe_item)
-		__send_request(session, req, true);
+rescan:
+	busy = NULL;
+	list_for_each_entry_safe(req, nreq, &session->s_unsafe,
+				 r_unsafe_item) {
+		/*
+		 * Keep the request on s_unsafe: r_aux_item is only a
+		 * walk list.  The request must stay tracked as unsafe
+		 * until the MDS replies, so that a later reconnect can
+		 * replay it again and cleanup_session_requests() can
+		 * still abort it on session teardown.
+		 */
+		if (replay_claim_request(mdsc, req, &unsafe_list) ==
+		    REPLAY_BUSY) {
+			busy = req;
+			break;
+		}
+	}
 
 	/*
 	 * also re-send old requests when MDS enters reconnect stage. So that MDS
 	 * can process completed request in clientreplay stage.
 	 */
 	idx = 0;
-	xa_for_each(&mdsc->request_tree, idx, req) {
-		if (test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags))
-			continue;
-		if (req->r_attempts == 0)
-			continue; /* only old requests */
-		if (!req->r_session)
-			continue;
-		if (req->r_session->s_mds != session->s_mds)
-			continue;
+	if (!busy) {
+		xa_for_each(&mdsc->request_tree, idx, req) {
+			if (test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags))
+				continue;
+			if (req->r_attempts == 0)
+				continue; /* only old requests */
+			if (!req->r_session)
+				continue;
+			if (req->r_session->s_mds != session->s_mds)
+				continue;
+			if (replay_claim_request(mdsc, req, &old_list) ==
+			    REPLAY_BUSY) {
+				busy = req;
+				break;
+			}
+		}
+	}
+
+	if (busy) {
+		/*
+		 * Wait for the owner to leave its send window, then scan
+		 * again: the request may have been answered, forwarded,
+		 * parked or unregistered meanwhile, and the lists may
+		 * have changed while mdsc->mutex was dropped.  Requests
+		 * already claimed above stay queued (their r_aux_item is
+		 * set, so the rescan skips them).  The owner does not
+		 * take session->s_mutex in its send window, so waiting
+		 * here with it held cannot deadlock.  A later
+		 * __do_request() sees CEPH_MDS_SESSION_RECONNECTING and
+		 * only parks the request on s_waiting.
+		 */
+		ceph_mdsc_get_request(busy);
+		mutex_unlock(&mdsc->mutex);
+		doutc(mdsc->fsc->client, "mds%d waiting for tid %llu\n",
+		      session->s_mds, busy->r_tid);
+		wait_for_dispatch(busy);
+		ceph_mdsc_put_request(busy);
+		mutex_lock(&mdsc->mutex);
+		goto rescan;
+	}
+
+	mutex_unlock(&mdsc->mutex);
+
+	/*
+	 * Same as __wake_requests(): r_aux_item is the
+	 * collector-ownership predicate, so every access to it (the
+	 * list_empty() checks in the collectors above and these pops)
+	 * is serialized by mdsc->mutex.  The send itself runs outside
+	 * the locks.
+	 */
+
+	/* replay unsafe requests */
+	mutex_lock(&mdsc->mutex);
+	while (!list_empty(&unsafe_list)) {
+		bool resend;
+
+		req = list_first_entry(&unsafe_list, struct ceph_mds_request,
+				       r_aux_item);
+		list_del_init(&req->r_aux_item);
+		mutex_unlock(&mdsc->mutex);
+
+		/* an unsafe replay keeps its original message */
+		__send_request(mdsc, session, req, true, true);
+
+		/*
+		 * A teardown or forward may have requested a re-evaluation
+		 * while this replay send was in flight.  Hand the dispatch
+		 * ownership over to the normal path without releasing it:
+		 * a request whose attempt was reset (forward, teardown) is
+		 * sent again, an unsafe one as a replay of its original
+		 * message; otherwise __do_request() finds r_attempts set
+		 * and leaves the request for the next replay.
+		 */
+		resend = test_bit(CEPH_MDS_R_RESEND, &req->r_req_flags);
+		if (!resend)
+			release_dispatch(req);
+		mutex_unlock(&mdsc->mutex);
+		if (resend)
+			__do_request(mdsc, req);
+		ceph_mdsc_put_request(req);
+
+		mutex_lock(&mdsc->mutex);
+	}
+	mutex_unlock(&mdsc->mutex);
+
+	/* replay old requests */
+	mutex_lock(&mdsc->mutex);
+	while (!list_empty(&old_list)) {
+		bool resend;
+
+		req = list_first_entry(&old_list, struct ceph_mds_request,
+				       r_aux_item);
+		list_del_init(&req->r_aux_item);
+		mutex_unlock(&mdsc->mutex);
 
 		ceph_mdsc_release_dir_caps_async(req);
+		__send_request(mdsc, session, req, true, true);
 
-		__send_request(session, req, true);
+		resend = test_bit(CEPH_MDS_R_RESEND, &req->r_req_flags);
+		if (!resend)
+			release_dispatch(req);
+		mutex_unlock(&mdsc->mutex);
+		if (resend)
+			__do_request(mdsc, req);
+		ceph_mdsc_put_request(req);
+
+		mutex_lock(&mdsc->mutex);
 	}
 	mutex_unlock(&mdsc->mutex);
 }
@@ -5348,11 +6066,17 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		err = -ENOENT;
 		goto fail_return;
 	}
+	/*
+	 * Under mdsc->mutex, so that __send_request() either queued its
+	 * attempt before the connection is reset below, and the replay
+	 * sends it again, or sees the reconnect and parks the request
+	 * until the session is open.
+	 */
+	old_state = session->s_state;
+	session->s_state = CEPH_MDS_SESSION_RECONNECTING;
 	mutex_unlock(&mdsc->mutex);
 
 	pr_info_client(cl, "mds%d reconnect start\n", mds);
-	old_state = session->s_state;
-	session->s_state = CEPH_MDS_SESSION_RECONNECTING;
 	session->s_seq = 0;
 
 	doutc(cl, "session %p state %s\n", session,
@@ -5475,11 +6199,10 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 
 	mutex_unlock(&session->s_mutex);
 
-	mutex_lock(&mdsc->mutex);
+	up_read(&mdsc->snap_rwsem);
+
 	__wake_requests(mdsc, &session->s_waiting);
-	mutex_unlock(&mdsc->mutex);
 
-	up_read(&mdsc->snap_rwsem);
 	ceph_pagelist_release(recon_state.pagelist);
 	return 0;
 
@@ -5494,9 +6217,17 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 	 * Restore prior session state so map-driven reconnect logic
 	 * (check_new_map) can retry.  Without this, a transient build
 	 * failure strands the session in RECONNECTING indefinitely.
+	 * Under mdsc->mutex, like the switch to RECONNECTING above.  The
+	 * requests parked on s_waiting meanwhile are woken: back in
+	 * OPEN or HUNG they go out like any new request, and in any
+	 * other state they wait again.  Nothing else would wake them
+	 * while the session stays open.
 	 */
+	mutex_lock(&mdsc->mutex);
 	session->s_state = old_state;
+	mutex_unlock(&mdsc->mutex);
 	mutex_unlock(&session->s_mutex);
+	__wake_requests(mdsc, &session->s_waiting);
 fail_nomsg:
 	ceph_pagelist_release(recon_state.pagelist);
 fail_nopagelist:
@@ -5902,8 +6633,8 @@ static void ceph_mdsc_reset_workfn(struct work_struct *work)
 		}
 		sessions[i]->s_state = CEPH_MDS_SESSION_CLOSED;
 		__unregister_session(mdsc, sessions[i]);
-		__wake_requests(mdsc, &sessions[i]->s_waiting);
 		mutex_unlock(&mdsc->mutex);
+		__wake_requests(mdsc, &sessions[i]->s_waiting);
 
 		mutex_lock(&sessions[i]->s_mutex);
 		cleanup_session_requests(mdsc, sessions[i]);
@@ -5914,9 +6645,7 @@ static void ceph_mdsc_reset_workfn(struct work_struct *work)
 
 		ceph_put_mds_session(sessions[i]);
 
-		mutex_lock(&mdsc->mutex);
 		kick_requests(mdsc, mds);
-		mutex_unlock(&mdsc->mutex);
 
 		torn_down++;
 		pr_info_client(cl, "mds%d session reset complete\n", mds);
@@ -6032,8 +6761,8 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 			/* force close session for stopped mds */
 			ceph_get_mds_session(s);
 			__unregister_session(mdsc, s);
-			__wake_requests(mdsc, &s->s_waiting);
 			mutex_unlock(&mdsc->mutex);
+			__wake_requests(mdsc, &s->s_waiting);
 
 			mutex_lock(&s->s_mutex);
 			cleanup_session_requests(mdsc, s);
@@ -6042,8 +6771,8 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 
 			ceph_put_mds_session(s);
 
-			mutex_lock(&mdsc->mutex);
 			kick_requests(mdsc, i);
+			mutex_lock(&mdsc->mutex);
 			continue;
 		}
 
@@ -6091,9 +6820,9 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 			    oldstate != CEPH_MDS_STATE_STARTING)
 				pr_info_client(cl, "mds%d recovery completed\n",
 					       s->s_mds);
-			kick_requests(mdsc, i);
 			ceph_get_mds_session(s);
 			mutex_unlock(&mdsc->mutex);
+			kick_requests(mdsc, i);
 			mutex_lock(&s->s_mutex);
 			mutex_lock(&mdsc->mutex);
 			ceph_put_mds_session(s);
@@ -6860,11 +7589,63 @@ static void flush_mdlog_and_wait_mdsc_unsafe_requests(struct ceph_mds_client *md
 			continue;
 		}
 
+		if (test_bit(CEPH_MDS_R_DISPATCHING, &req->r_req_flags)) {
+			/*
+			 * An attempt is being built, or a forward has just
+			 * dropped one.  The request may be an async create
+			 * or unlink that has already
+			 * returned to the caller: wait until the attempt is
+			 * queued, then look at the request again, so that
+			 * the flush goes to the session it was queued on
+			 * and is sent after it.
+			 */
+			ceph_mdsc_get_request(req);
+			mutex_unlock(&mdsc->mutex);
+			wait_for_dispatch(req);
+			ceph_mdsc_put_request(req);
+			mutex_lock(&mdsc->mutex);
+			idx = next_tid - 1;
+			continue;
+		}
+
 		{
 			struct ceph_mds_session *s = req->r_session;
 
+			/*
+			 * Parked waiting for an mdsmap, with no session,
+			 * after a forward or a session teardown sent it back
+			 * to the dispatch while its new MDS was not active.
+			 * The caller of a sync request that has no unsafe
+			 * reply yet still waits for it.  But an async create
+			 * or unlink, or a request with an unsafe reply, has
+			 * already returned to its caller, and the MDS it
+			 * goes to has not seen it yet: look at it again every
+			 * second until it is sent (or done), so that the
+			 * flush goes to the session it was sent on.  Stop,
+			 * as ceph_mdsc_sync() does on entry, once the mount
+			 * is shut down (a forced umount, which fails an
+			 * async request), recovering or fenced.
+			 */
 			if (!s) {
-				idx = next_tid;
+				if (!test_bit(CEPH_MDS_R_ASYNC,
+					      &req->r_req_flags) &&
+				    !test_bit(CEPH_MDS_R_GOT_UNSAFE,
+					      &req->r_req_flags)) {
+					idx = next_tid;
+					continue;
+				}
+				ceph_mdsc_get_request(req);
+				mutex_unlock(&mdsc->mutex);
+				doutc(cl, "wait on unsent %llu (want %llu)\n",
+				      req->r_tid, want_tid);
+				wait_for_completion_timeout(&req->r_safe_completion,
+							    HZ);
+				ceph_mdsc_put_request(req);
+				mutex_lock(&mdsc->mutex);
+				if (READ_ONCE(mdsc->fsc->mount_state) >=
+				    CEPH_MOUNT_SHUTDOWN)
+					break;
+				idx = next_tid - 1;
 				continue;
 			}
 
@@ -7014,8 +7795,8 @@ void ceph_mdsc_force_umount(struct ceph_mds_client *mdsc)
 
 		if (session->s_state == CEPH_MDS_SESSION_REJECTED)
 			__unregister_session(mdsc, session);
-		__wake_requests(mdsc, &session->s_waiting);
 		mutex_unlock(&mdsc->mutex);
+		__wake_requests(mdsc, &session->s_waiting);
 
 		mutex_lock(&session->s_mutex);
 		__close_session(mdsc, session);
@@ -7026,11 +7807,11 @@ void ceph_mdsc_force_umount(struct ceph_mds_client *mdsc)
 		mutex_unlock(&session->s_mutex);
 		ceph_put_mds_session(session);
 
-		mutex_lock(&mdsc->mutex);
 		kick_requests(mdsc, mds);
+		mutex_lock(&mdsc->mutex);
 	}
-	__wake_requests(mdsc, &mdsc->waiting_for_map);
 	mutex_unlock(&mdsc->mutex);
+	__wake_requests(mdsc, &mdsc->waiting_for_map);
 }
 
 static void ceph_mdsc_stop(struct ceph_mds_client *mdsc)
@@ -7174,8 +7955,8 @@ void ceph_mdsc_handle_fsmap(struct ceph_mds_client *mdsc, struct ceph_msg *msg)
 err_out:
 	mutex_lock(&mdsc->mutex);
 	mdsc->mdsmap_err = err;
-	__wake_requests(mdsc, &mdsc->waiting_for_map);
 	mutex_unlock(&mdsc->mutex);
+	__wake_requests(mdsc, &mdsc->waiting_for_map);
 }
 
 /*
@@ -7225,12 +8006,13 @@ void ceph_mdsc_handle_mdsmap(struct ceph_mds_client *mdsc, struct ceph_msg *msg)
 	}
 	mdsc->fsc->max_file_size = min((loff_t)mdsc->mdsmap->m_max_file_size,
 					MAX_LFS_FILESIZE);
+	/* a newer map may free this one once the mutex is dropped */
+	epoch = mdsc->mdsmap->m_epoch;
 
+	mutex_unlock(&mdsc->mutex);
 	__wake_requests(mdsc, &mdsc->waiting_for_map);
-	ceph_monc_got_map(&mdsc->fsc->client->monc, CEPH_SUB_MDSMAP,
-			  mdsc->mdsmap->m_epoch);
+	ceph_monc_got_map(&mdsc->fsc->client->monc, CEPH_SUB_MDSMAP, epoch);
 
-	mutex_unlock(&mdsc->mutex);
 	schedule_delayed(mdsc, 0);
 	return;
 
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index ee7c9bb10977..0d0886994dec 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -375,6 +375,34 @@ struct ceph_mds_request {
  * route: it is set before the message is built.
  */
 #define CEPH_MDS_R_QUEUED		(12)
+/*
+ * A dispatch owner has claimed the right to rebuild and send
+ * req->r_request.  Claimed under mdsc->mutex by the context that
+ * decides the request needs a dispatch, in the same critical section
+ * (ceph_mdsc_submit_request(), handle_forward(), kick_requests(),
+ * __wake_requests() via claim_dispatch(), or replay_unsafe_requests()),
+ * and handed over to __do_request() or the replay send; held across
+ * the unlocked send window and released under mdsc->mutex with
+ * release_dispatch().  replay_unsafe_requests() and ceph_mdsc_sync()
+ * wait for it with wait_for_dispatch() instead of skipping a request
+ * in flight.
+ */
+#define CEPH_MDS_R_DISPATCHING		(13)
+/*
+ * Another context observed a session/request state change while a
+ * dispatch owner held the request and wants a re-evaluation.  It is a
+ * request to re-evaluate, not a guarantee that a resend is still
+ * needed: __do_request() drops a request that is no longer registered
+ * or whose r_attempts nobody has zeroed.
+ *
+ * Set under mdsc->mutex, and only while DISPATCHING is held; the owner
+ * consumes it under mdsc->mutex before it releases DISPATCHING and
+ * re-evaluates without releasing.  A producer that finds DISPATCHING
+ * clear claims the dispatch itself instead (handle_forward()), or
+ * leaves it to the kick_requests() that follows
+ * (cleanup_session_requests()).
+ */
+#define CEPH_MDS_R_RESEND		(14)
 	unsigned long	r_req_flags;
 
 	struct mutex r_fill_mutex;
@@ -436,6 +464,31 @@ struct ceph_mds_request {
 	int               r_attempts;   /* resend attempts */
 	int               r_num_fwd;    /* number of forward attempts */
 	int               r_resend_mds; /* mds to resend to next, if any*/
+	u32               r_send_mdsmap_epoch; /* mdsmap epoch to encode */
+	/*
+	 * Copies of r_attempts and r_num_fwd taken under mdsc->mutex by
+	 * the dispatch owner when it claims a send.  The owner encodes
+	 * the message from these in the unlocked send window, while
+	 * cleanup_session_requests() and handle_forward() may rewrite
+	 * r_attempts and r_num_fwd under mdsc->mutex.  Written and read
+	 * only by the CEPH_MDS_R_DISPATCHING owner.
+	 */
+	int               r_send_attempts;
+	int               r_send_num_fwd;
+	/*
+	 * r_resend_mds as it was before the owner cleared it to send.
+	 * An attempt parked for a reconnect never left, and puts it back.
+	 */
+	int               r_send_resend_mds;
+	/*
+	 * Number of wait_for_dispatch() callers (replay on reconnect,
+	 * syncfs) waiting for CEPH_MDS_R_DISPATCHING to be released.  Lets release_dispatch()
+	 * skip wake_up_bit(), and its lookup in the shared bit_wait_table,
+	 * in the common case where nobody waits.  Changed only by the
+	 * waiters, so it stays raised across a release that is followed
+	 * by a new claim, and the next release still wakes them up.
+	 */
+	atomic_t          r_dispatch_waiters;
 	u64		  r_deleg_ino;
 
 	struct list_head  r_wait;
@@ -443,6 +496,13 @@ struct ceph_mds_request {
 	struct completion r_safe_completion;
 	ceph_mds_request_callback_t r_callback;
 	struct list_head  r_unsafe_item;  /* per-session unsafe list item */
+	/*
+	 * Auxiliary walk list for the dispatch collectors; doubles as
+	 * the collector-ownership token.  INIT_LIST_HEAD() is done
+	 * before publication; afterwards, all accesses are serialized
+	 * by mdsc->mutex.
+	 */
+	struct list_head  r_aux_item;
 
 	long long	  r_dir_release_cnt;
 	long long	  r_dir_ordered_cnt;
@@ -666,6 +726,7 @@ extern int ceph_mdsc_do_request(struct ceph_mds_client *mdsc,
 				struct inode *dir,
 				struct ceph_mds_request *req);
 extern void ceph_mdsc_release_dir_caps(struct ceph_mds_request *req);
+extern void ceph_mdsc_wait_for_dispatch(struct ceph_mds_request *req);
 extern void ceph_mdsc_release_dir_caps_async(struct ceph_mds_request *req);
 static inline void ceph_mdsc_get_request(struct ceph_mds_request *req)
 {

-- 
2.53.0

