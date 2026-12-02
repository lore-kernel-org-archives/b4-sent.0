From: Xiubo Li <xiubo.li@clyso.com>
Date: Wed, 02 Dec 2026 09:24:46 +0100
Subject: [PATCH v9 5/5] ceph: narrow mdsc->mutex scope in
 replay_unsafe_requests
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261202-ceph-mdsc-mutex-optimization-v9-5-f7719b7c4f57@clyso.com>
References: <20261202-ceph-mdsc-mutex-optimization-v9-0-f7719b7c4f57@clyso.com>
In-Reply-To: <20261202-ceph-mdsc-mutex-optimization-v9-0-f7719b7c4f57@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796199886; l=39506;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=jIyZuzATpHrRvCv5FL5phlg38k0iJa1vjZuTvViYfPc=;
 b=3b0CcBSxiya9R6EA/u7bAsVh9luELTC1JjQg0y2MDKmwaAbYsRgiQ1fsOlka5BevDk98kiuli
 VOZmgmAsm3oA3pBR9ud2vmq0T5ceX1z62vsSe0KhXdWHuvjRNUuioq+
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Currently replay_unsafe_requests() holds mdsc->mutex across the
entire function, including the __send_request() calls.  Since
__send_request() is lockless and the async cap-release helper
schedules deferred work, neither needs the mutex.

Collect the unsafe-list entries and the matching old xarray
entries into local lists under mdsc->mutex, taking a reference on
each, then replay them outside the mutex.  Taking a reference
ensures a concurrent reply handler can complete and unregister a
request without invalidating the local list or the iterator.

Unsafe requests remain on session->s_unsafe; r_aux_item serves
only as a walk-list link.  This keeps them tracked as unsafe
until the MDS replies, so a later reconnect can replay them again
and cleanup_session_requests() can still abort them on session
teardown.

Every dispatch has exactly one owner, which holds
CEPH_MDS_R_DISPATCHING from the decision to dispatch until the send
window is closed.  The context that decides a request needs a
dispatch claims the bit under mdsc->mutex in the same critical
section: ceph_mdsc_submit_request() when it registers the request,
handle_forward() when it records the new target, kick_requests() and
__wake_requests() when they collect the request, and
replay_unsafe_requests() when it queues it for replay.  It then hands
the ownership over to __do_request() or to the replay send, which
releases it.  A context that finds the bit already held does not
dispatch the request itself; it sets CEPH_MDS_R_RESEND and the owner
re-evaluates the request before it lets go of the bit.  Claiming late,
in __do_request() itself, would let a delayed forward handler send
the request again after its owner has already consumed the RESEND
(even after a safe reply has unregistered it but before GOT_RESULT is
set), and a delayed kick send a request that has meanwhile been
parked again, with its r_wait node still linked.

__do_request() also rejects stale work under the mutex: it drops a
request that is no longer registered, and one whose r_attempts is
nonzero, since every context that needs a sent request to go out again
(cleanup_session_requests(), handle_forward()) zeroes r_attempts
first, and a new or parked request has never been sent.  It unlinks
r_wait before it opens the send window, so a request in flight is never
left on a wait list.

A dispatch owner holds CEPH_MDS_R_DISPATCHING across its unlocked
send window.  If send_mds_reconnect() resets the
session connection inside that window, the message the owner has
already queued is dropped, so replay_unsafe_requests() must not skip
such a request: it waits for the owner to release the bit, then
rescans and replays the request itself.  The owner never takes
session->s_mutex in the send window, so waiting with it held cannot
deadlock.

release_dispatch() runs for every dispatched request with mdsc->mutex
held, so it must not pay for that rare wait.  The replay counts
itself in r_replay_waiters and issues smp_mb__after_atomic() before
it waits; release_dispatch() clears DISPATCHING, issues
smp_mb__after_atomic(), and calls wake_up_bit() only when the count
is nonzero.  Either the waiter sees DISPATCHING clear or the releaser
sees the count raised, so no wake-up is lost, and the common release
is one atomic clear plus a plain read, without the lookup in the
kernel-wide bit_wait_table that wake_up_bit() does.  Only the waiters
change the count, once their wait has returned: an owner may release,
consume a pending RESEND and claim DISPATCHING again before the
waiter has gone to sleep, and the release of that second claim must
still wake it.

cleanup_session_requests() and handle_forward() may rewrite
r_attempts and r_num_fwd under mdsc->mutex while the owner encodes
the message without it, which would put a retry count of 255 (or
0xffffffff) into the request.  The owner therefore copies both into
r_send_attempts and r_send_num_fwd under mdsc->mutex, and
__prepare_send_request() encodes from the copies.  r_resend_mds is
also reset before the mutex is dropped, so that a forward arriving in
the window is not undone.

An owner that consumes CEPH_MDS_R_RESEND re-dispatches the request in
its own context, keeping the ownership.  For an async create that
context can be the submitting thread, which links the new inode to the
dentry only in ceph_finish_async_create(), after
ceph_mdsc_submit_request() returns.  A forward that arrives during the
first send must therefore not make it wait for
CEPH_DENTRY_ASYNC_CREATE_BIT, which only it can clear.
ceph_mdsc_submit_request() tells do_request() that it runs in the
submitting thread, and there the resend of an async create whose inode
is not linked yet neither waits nor moves the auth cap:
ceph_finish_async_create() adds the cap on req->r_session, which
already names the new session.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 568 ++++++++++++++++++++++++++++++++++++++++++++-------
 fs/ceph/mds_client.h |  55 ++++-
 2 files changed, 546 insertions(+), 77 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 06aa04946243..b74d121a93c5 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -1945,12 +1945,24 @@ static void cleanup_session_requests(struct ceph_mds_client *mdsc,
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
 		if (req->r_session &&
-		    req->r_session->s_mds == session->s_mds)
+		    req->r_session->s_mds == session->s_mds) {
 			req->r_attempts = 0;
+			if (test_bit(CEPH_MDS_R_DISPATCHING,
+				     &req->r_req_flags))
+				set_bit(CEPH_MDS_R_RESEND, &req->r_req_flags);
+		}
 	}
 	mutex_unlock(&mdsc->mutex);
 }
@@ -3581,6 +3593,8 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 	struct ceph_mds_request_head *nhead;
 	struct ceph_msg *msg;
 	int flags = 0, old_max_retry;
+	int attempts = req->r_send_attempts;
+	int num_fwd = req->r_send_num_fwd;
 	bool old_version = !test_bit(CEPHFS_FEATURE_32BITS_RETRY_FWD,
 				     &session->s_features);
 
@@ -3590,16 +3604,19 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 	 * so we limit to retry at most 256 times.
 	 *
 	 * r_attempts was already incremented under mdsc->mutex by the
-	 * caller (__do_request or replay_unsafe_requests), so the
-	 * actual retry count is r_attempts - 1 and we skip the check
-	 * on the first dispatch (r_attempts == 1).
+	 * caller (__do_request or replay_unsafe_requests), which also
+	 * copied it to r_send_attempts, so the actual retry count is
+	 * attempts - 1 and we skip the check on the first dispatch
+	 * (attempts == 1).  Use the copy: r_attempts itself may be
+	 * reset concurrently by cleanup_session_requests() or
+	 * handle_forward() while this runs without mdsc->mutex.
 	 */
-	if (req->r_attempts > 1) {
+	if (attempts > 1) {
 		old_max_retry = sizeof_field(struct ceph_mds_request_head,
 					     num_retry);
 		old_max_retry = 1 << (old_max_retry * BITS_PER_BYTE);
-		if ((old_version && (req->r_attempts - 1) >= old_max_retry) ||
-		    ((uint32_t)(req->r_attempts - 1) >= U32_MAX)) {
+		if ((old_version && (attempts - 1) >= old_max_retry) ||
+		    ((uint32_t)(attempts - 1) >= U32_MAX)) {
 			pr_warn_ratelimited_client(cl, "request tid %llu seq overflow\n",
 						   req->r_tid);
 			return -EMULTIHOP;
@@ -3615,7 +3632,7 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 			req->r_sent_on_mseq = -1;
 	}
 	doutc(cl, "%p tid %lld %s (attempt %d)\n", req, req->r_tid,
-	      ceph_mds_op_name(req->r_op), req->r_attempts);
+	      ceph_mds_op_name(req->r_op), attempts);
 
 	if (test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags)) {
 		void *p;
@@ -3637,10 +3654,10 @@ static int __prepare_send_request(struct ceph_mds_session *session,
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
@@ -3675,12 +3692,12 @@ static int __prepare_send_request(struct ceph_mds_session *session,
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
@@ -3704,11 +3721,65 @@ static int __send_request(struct ceph_mds_session *session,
 	return err;
 }
 
+/*
+ * Release dispatch ownership of @req and wake up anyone waiting for
+ * it: replay_unsafe_requests() waits for an in-flight dispatch to
+ * finish before it replays the request itself.
+ */
+static void release_dispatch(struct ceph_mds_request *req)
+{
+	clear_bit_unlock(CEPH_MDS_R_DISPATCHING, &req->r_req_flags);
+	/*
+	 * Pairs with smp_mb__after_atomic() in replay_unsafe_requests():
+	 * either the waiter sees DISPATCHING clear, or this sees
+	 * r_replay_waiters raised and wakes it up.  The plain read keeps
+	 * the common, no-waiter path free of the shared bit_wait_table.
+	 * r_replay_waiters is left for the waiters to drop: a waiter that
+	 * has not gone to sleep yet when this dispatch is followed by a
+	 * new claim (a consumed CEPH_MDS_R_RESEND) must still be woken by
+	 * the next release.  wake_up_bit() wakes every waiter, since
+	 * wait_on_bit() waiters are not exclusive.
+	 */
+	smp_mb__after_atomic();
+	if (atomic_read(&req->r_replay_waiters))
+		wake_up_bit(&req->r_req_flags, CEPH_MDS_R_DISPATCHING);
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
+static void do_request(struct ceph_mds_client *mdsc,
+		       struct ceph_mds_request *req, bool submitter)
 {
 	struct ceph_client *cl = mdsc->fsc->client;
 	struct ceph_mds_session *session = NULL;
@@ -3716,37 +3787,76 @@ static void __do_request(struct ceph_mds_client *mdsc,
 	int err = 0;
 	bool random;
 
+restart:
+	/* re-entry from the resend loop below: reset per-pass state */
+	session = NULL;
+	err = 0;
 	mutex_lock(&mdsc->mutex);
 
 	/*
-	 * r_attempts is bumped under mdsc->mutex just before the mutex
-	 * is dropped to send the request, and it is only ever written
-	 * back to 0 by the forward handler or cleanup_session_requests()
-	 * (both under the mutex) before re-dispatching through a new
-	 * __do_request() call.  Consequently, r_attempts > 0 at this
-	 * point always means another __do_request() instance has already
-	 * passed the point of no return for this request, i.e. a racing
-	 * kick_requests() or __wake_requests() picked up the same
-	 * request from the xarray or a wait list and is about to send
-	 * it.  Bail out to prevent a double dispatch.
+	 * r_attempts only counts protocol send attempts now.  Dispatch
+	 * ownership is claimed separately via CEPH_MDS_R_DISPATCHING
+	 * under mdsc->mutex, by the context that hands the request over
+	 * to this function, and held across the unlocked prepare/send
+	 * window: only one context may rebuild and send req->r_request
+	 * at a time.  A racing kick_requests(), __wake_requests() or
+	 * handle_forward() that finds the claim set does not dispatch
+	 * the request itself.
 	 *
-	 * Note: kick_requests() also filters on r_attempts > 0 during
-	 * its collection pass, but that is a one-time snapshot taken
-	 * under the mutex.  Between that snapshot and the actual
-	 * __do_request() call the mutex is dropped and re-acquired, so
-	 * the protection is not atomic — this per-request gate closes
-	 * the remaining window.
+	 * cleanup_session_requests() and handle_forward() may zero
+	 * r_attempts while the owner is in flight; instead of racing,
+	 * they set CEPH_MDS_R_RESEND and the owner consumes it when
+	 * releasing ownership below.
 	 */
-	if (req->r_attempts > 0) {
-		mutex_unlock(&mdsc->mutex);
-		return;
-	}
+	WARN_ON_ONCE(!test_bit(CEPH_MDS_R_DISPATCHING, &req->r_req_flags));
+	/*
+	 * Owning the dispatch supersedes any pending resend request: the
+	 * dispatch about to happen below is the re-evaluation.  RESEND
+	 * set later, while the send window is open, is consumed by the
+	 * release path at the bottom.
+	 */
+	clear_bit(CEPH_MDS_R_RESEND, &req->r_req_flags);
 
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
-		mutex_unlock(&mdsc->mutex);
-		return;
+		/*
+		 * The request is done (or dead) and must not be sent
+		 * again; release the dispatch ownership.
+		 */
+		release_dispatch(req);
+		goto no_dispatch;
+	}
+	if (test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags)) {
+		/*
+		 * Unsafe requests are replayed only by
+		 * replay_unsafe_requests() during MDS reconnect, never
+		 * through the normal dispatch path.
+		 */
+		release_dispatch(req);
+		goto no_dispatch;
+	}
+	if (req->r_attempts) {
+		doutc(cl, "tid %llu already sent (attempt %d), dropping\n",
+		      req->r_tid, req->r_attempts);
+		release_dispatch(req);
+		goto no_dispatch;
 	}
 
 	if (READ_ONCE(mdsc->fsc->mount_state) == CEPH_MOUNT_FENCE_IO) {
@@ -3776,10 +3886,10 @@ static void __do_request(struct ceph_mds_client *mdsc,
 			trace_ceph_mdsc_suspend_request(mdsc, session, req,
 							ceph_mdsc_suspend_reason_no_mdsmap);
 			spin_lock(&mdsc->wait_list_lock);
+			list_del_init(&req->r_wait);
 			list_add(&req->r_wait, &mdsc->waiting_for_map);
 			spin_unlock(&mdsc->wait_list_lock);
-			mutex_unlock(&mdsc->mutex);
-			return;
+			goto out_session;
 		}
 		if (!(mdsc->fsc->mount_options->flags &
 		      CEPH_MOUNT_OPT_MOUNTWAIT) &&
@@ -3802,10 +3912,10 @@ static void __do_request(struct ceph_mds_client *mdsc,
 		trace_ceph_mdsc_suspend_request(mdsc, session, req,
 						ceph_mdsc_suspend_reason_no_active_mds);
 		spin_lock(&mdsc->wait_list_lock);
+		list_del_init(&req->r_wait);
 		list_add(&req->r_wait, &mdsc->waiting_for_map);
 		spin_unlock(&mdsc->wait_list_lock);
-		mutex_unlock(&mdsc->mutex);
-		return;
+		goto out_session;
 	}
 
 	/* get, open session */
@@ -3853,6 +3963,7 @@ static void __do_request(struct ceph_mds_client *mdsc,
 				trace_ceph_mdsc_suspend_request(mdsc, session, req,
 								ceph_mdsc_suspend_reason_rejected);
 				spin_lock(&mdsc->wait_list_lock);
+				list_del_init(&req->r_wait);
 				list_add(&req->r_wait, &mdsc->waiting_for_map);
 				spin_unlock(&mdsc->wait_list_lock);
 			} else {
@@ -3873,12 +3984,30 @@ static void __do_request(struct ceph_mds_client *mdsc,
 		trace_ceph_mdsc_suspend_request(mdsc, session, req,
 						ceph_mdsc_suspend_reason_session);
 		spin_lock(&mdsc->wait_list_lock);
+		list_del_init(&req->r_wait);
 		list_add(&req->r_wait, &session->s_waiting);
 		spin_unlock(&mdsc->wait_list_lock);
 		goto out_session;
 	}
 
+	/*
+	 * Everything that handle_forward() and cleanup_session_requests()
+	 * may rewrite under mdsc->mutex while the send window is open is
+	 * read or reset here, before the mutex is dropped: a forward
+	 * that arrives in the window sets a new r_resend_mds and
+	 * CEPH_MDS_R_RESEND, and must not be undone by this dispatch.
+	 */
 	req->r_attempts++;
+	req->r_send_attempts = req->r_attempts;
+	req->r_send_num_fwd = req->r_num_fwd;
+	req->r_resend_mds = -1;   /* forget any previous mds hint */
+	/*
+	 * A request being sent must not stay on a wait list, where a
+	 * later __wake_requests() would find it again.
+	 */
+	spin_lock(&mdsc->wait_list_lock);
+	list_del_init(&req->r_wait);
+	spin_unlock(&mdsc->wait_list_lock);
 	/*
 	 * The message is built without mdsc->mutex, and a new mdsmap
 	 * may replace and free mdsc->mdsmap meanwhile: take the epoch
@@ -3888,8 +4017,6 @@ static void __do_request(struct ceph_mds_client *mdsc,
 	mutex_unlock(&mdsc->mutex);
 
 	/* send request */
-	req->r_resend_mds = -1;   /* forget any previous mds hint */
-
 	if (req->r_request_started == 0)   /* note request start time */
 		req->r_request_started = jiffies;
 
@@ -3900,8 +4027,20 @@ static void __do_request(struct ceph_mds_client *mdsc,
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
@@ -3966,30 +4105,96 @@ static void __do_request(struct ceph_mds_client *mdsc,
 		complete_request(mdsc, req);
 		__unregister_request(mdsc, req);
 	}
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
 	mutex_unlock(&mdsc->mutex);
 	return;
 }
 
+/*
+ * Dispatch @req, whose dispatch ownership the caller has claimed with
+ * claim_dispatch() and holds a reference on.
+ */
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
+	struct ceph_mds_request *req, *nreq;
+	LIST_HEAD(wake_list);
 
+	/*
+	 * Serialize the splice against the park decision in
+	 * __do_request(): both take mdsc->mutex, so a request cannot
+	 * be parked on @head after we have drained it, and everything
+	 * parked before we take the mutex is moved here.
+	 */
+	mutex_lock(&mdsc->mutex);
 	spin_lock(&mdsc->wait_list_lock);
-	list_splice_init(head, &tmp_list);
+	list_for_each_entry_safe(req, nreq, head, r_wait) {
+		list_del_init(&req->r_wait);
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
 	spin_unlock(&mdsc->wait_list_lock);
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
 
-	while (!list_empty(&tmp_list)) {
-		req = list_entry(tmp_list.next,
-				 struct ceph_mds_request, r_wait);
-		list_del_init(&req->r_wait);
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
@@ -3999,7 +4204,7 @@ static void __wake_requests(struct ceph_mds_client *mdsc,
 static void kick_requests(struct ceph_mds_client *mdsc, int mds)
 {
 	struct ceph_client *cl = mdsc->fsc->client;
-	struct ceph_mds_request *req, *nreq;
+	struct ceph_mds_request *req;
 	unsigned long idx;
 	LIST_HEAD(kick_list);
 
@@ -4015,6 +4220,13 @@ static void kick_requests(struct ceph_mds_client *mdsc, int mds)
 			continue; /* only new requests */
 		if (req->r_session &&
 		    req->r_session->s_mds == mds) {
+			/*
+			 * Claim the dispatch while r_attempts == 0 is
+			 * still known to hold; a request owned by another
+			 * context is re-evaluated by that owner.
+			 */
+			if (!claim_dispatch(mdsc, req))
+				continue;
 			ceph_mdsc_get_request(req);
 			spin_lock(&mdsc->wait_list_lock);
 			list_del_init(&req->r_wait);
@@ -4025,13 +4237,26 @@ static void kick_requests(struct ceph_mds_client *mdsc, int mds)
 	mutex_unlock(&mdsc->mutex);
 
 	/* replay without the mutex */
-	list_for_each_entry_safe(req, nreq, &kick_list, r_aux_item) {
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
 		doutc(cl, " kicking tid %llu\n", req->r_tid);
 		trace_ceph_mdsc_resume_request(mdsc, req);
-		list_del_init(&req->r_aux_item);
 		__do_request(mdsc, req);
 		ceph_mdsc_put_request(req);
+
+		mutex_lock(&mdsc->mutex);
 	}
+	mutex_unlock(&mdsc->mutex);
 }
 
 int ceph_mdsc_submit_request(struct ceph_mds_client *mdsc, struct inode *dir,
@@ -4091,10 +4316,12 @@ int ceph_mdsc_submit_request(struct ceph_mds_client *mdsc, struct inode *dir,
 	doutc(cl, "submit_request on %p for inode %p\n", req, dir);
 	mutex_lock(&mdsc->mutex);
 	__register_request(mdsc, req, dir);
+	/* a new request: nobody else can own its dispatch yet */
+	set_bit(CEPH_MDS_R_DISPATCHING, &req->r_req_flags);
 	mutex_unlock(&mdsc->mutex);
 
 	trace_ceph_mdsc_submit_request(mdsc, req);
-	__do_request(mdsc, req);
+	do_request(mdsc, req, true);
 	err = req->r_err;
 	return err;
 }
@@ -4491,6 +4718,7 @@ static void handle_forward(struct ceph_mds_client *mdsc,
 	void *p = msg->front.iov_base;
 	void *end = p + msg->front.iov_len;
 	bool aborted = false;
+	bool dispatch = false;
 
 	ceph_decode_need(&p, end, 2*sizeof(u32), bad);
 	next_mds = ceph_decode_32(&p);
@@ -4532,13 +4760,23 @@ static void handle_forward(struct ceph_mds_client *mdsc,
 		req->r_num_fwd = fwd_seq;
 		req->r_resend_mds = next_mds;
 		put_request_session(req);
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
-	else if (!test_bit(CEPH_MDS_R_ABORTED, &req->r_req_flags))
+	else if (dispatch)
 		__do_request(mdsc, req);
 	ceph_mdsc_put_request(req);
 	return;
@@ -4913,22 +5151,90 @@ void ceph_mdsc_release_dir_caps_async(struct ceph_mds_request *req)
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
+	 * Replay sends __send_request() directly, so it must claim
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
+	spin_lock(&mdsc->wait_list_lock);
+	list_del_init(&req->r_wait);
+	spin_unlock(&mdsc->wait_list_lock);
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
+	 * replay them without it: __send_request() is lockless and
+	 * ceph_mdsc_release_dir_caps_async() schedules work.
+	 */
 	mutex_lock(&mdsc->mutex);
-	list_for_each_entry_safe(req, nreq, &session->s_unsafe, r_unsafe_item) {
-		req->r_attempts++;
-		req->r_send_mdsmap_epoch = mdsc->mdsmap->m_epoch;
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
 	}
 
 	/*
@@ -4936,21 +5242,130 @@ static void replay_unsafe_requests(struct ceph_mds_client *mdsc,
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
 
-		ceph_mdsc_release_dir_caps_async(req);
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
+		/*
+		 * Ask release_dispatch() for a wake-up.  The count stays
+		 * raised until this waiter has seen the bit clear, so a
+		 * release that comes before the waiter sleeps and is
+		 * followed by a new claim does not use up the wake-up:
+		 * the next release wakes it again.
+		 */
+		atomic_inc(&busy->r_replay_waiters);
+		/*
+		 * Order the count before the DISPATCHING test in
+		 * wait_on_bit(); pairs with smp_mb__after_atomic() in
+		 * release_dispatch().
+		 */
+		smp_mb__after_atomic();
+		wait_on_bit(&busy->r_req_flags, CEPH_MDS_R_DISPATCHING,
+			    TASK_UNINTERRUPTIBLE);
+		atomic_dec(&busy->r_replay_waiters);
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
+		__send_request(session, req, true);
 
-		req->r_attempts++;
-		req->r_send_mdsmap_epoch = mdsc->mdsmap->m_epoch;
+		mutex_lock(&mdsc->mutex);
+		/*
+		 * A teardown or forward may have requested a re-evaluation
+		 * while this replay send was in flight.  Hand the dispatch
+		 * ownership over to the normal path without releasing it:
+		 * if the request has become unsafe meanwhile,
+		 * __do_request() sees GOT_UNSAFE and bails out, leaving
+		 * the request queued for the next replay; otherwise it is
+		 * sent again normally.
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
+
+		ceph_mdsc_release_dir_caps_async(req);
 		__send_request(session, req, true);
+
+		mutex_lock(&mdsc->mutex);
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
@@ -5510,9 +5925,10 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 
 	mutex_unlock(&session->s_mutex);
 
+	up_read(&mdsc->snap_rwsem);
+
 	__wake_requests(mdsc, &session->s_waiting);
 
-	up_read(&mdsc->snap_rwsem);
 	ceph_pagelist_release(recon_state.pagelist);
 	return 0;
 
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index 72048568db8a..12e9e17f8a58 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -360,6 +360,34 @@ struct ceph_mds_request {
 #define CEPH_MDS_R_ASYNC		(8) /* async request */
 #define CEPH_MDS_R_FSCRYPT_FILE		(9) /* must marshal fscrypt_file field */
 #define CEPH_MDS_R_LOOKUP_HANDOFF	(10) /* r_dentry in-lookup, owned by the reply */
+/*
+ * A dispatch owner has claimed the right to rebuild and send
+ * req->r_request.  Claimed under mdsc->mutex by the context that
+ * decides the request needs a dispatch, in the same critical section
+ * (ceph_mdsc_submit_request(), handle_forward(), kick_requests(),
+ * __wake_requests() via claim_dispatch(), or replay_unsafe_requests()),
+ * and handed over to __do_request() or the replay send; held across
+ * the unlocked send window and released under mdsc->mutex with
+ * release_dispatch().  replay_unsafe_requests() waits for it with
+ * wait_on_bit() instead of skipping a request in flight, and flags the
+ * wait in r_replay_waiters.
+ */
+#define CEPH_MDS_R_DISPATCHING		(11)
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
+#define CEPH_MDS_R_RESEND		(12)
 	unsigned long	r_req_flags;
 
 	struct mutex r_fill_mutex;
@@ -422,6 +450,25 @@ struct ceph_mds_request {
 	int               r_num_fwd;    /* number of forward attempts */
 	int               r_resend_mds; /* mds to resend to next, if any*/
 	u32               r_send_mdsmap_epoch; /* mdsmap epoch to encode */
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
+	 * Number of replay_unsafe_requests() callers waiting for
+	 * CEPH_MDS_R_DISPATCHING to be released.  Lets release_dispatch()
+	 * skip wake_up_bit(), and its lookup in the shared bit_wait_table,
+	 * in the common case where nobody waits.  Changed only by the
+	 * waiters, so it stays raised across a release that is followed
+	 * by a new claim, and the next release still wakes them up.
+	 */
+	atomic_t          r_replay_waiters;
 	u32               r_sent_on_mseq; /* cap mseq request was sent at*/
 	u64		  r_deleg_ino;
 
@@ -430,7 +477,13 @@ struct ceph_mds_request {
 	struct completion r_safe_completion;
 	ceph_mds_request_callback_t r_callback;
 	struct list_head  r_unsafe_item;  /* per-session unsafe list item */
-	struct list_head  r_aux_item;     /* auxiliary local list item */
+	/*
+	 * Auxiliary walk list for the dispatch collectors; doubles as
+	 * the collector-ownership token.  INIT_LIST_HEAD() is done
+	 * before publication; afterwards, all accesses are serialized
+	 * by mdsc->mutex.
+	 */
+	struct list_head  r_aux_item;
 
 	long long	  r_dir_release_cnt;
 	long long	  r_dir_ordered_cnt;

-- 
2.53.0

