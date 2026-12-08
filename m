From: Bernd Schubert <bernd@bsbernd.com>
Date: Tue, 08 Dec 2026 01:26:35 +0100
Subject: [PATCH 4/9] fuse: io-uring: end the request of a pending send on
 abort
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-fuse-fixes-for-7-5-v1-4-eb4f38af7c76@bsbernd.com>
References: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
In-Reply-To: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
To: fuse-devel@lists.linux.dev, Miklos Szeredi <miklos@szeredi.hu>, 
 Bernd Schubert <bschubert@ddn.com>, Luis Henriques <luis@igalia.com>, 
 Shuah Khan <shuah@kernel.org>, Christian Brauner <brauner@kernel.org>
Cc: Miklos Szeredi <mszeredi@redhat.com>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 Pavel Begunkov <asml.silence@gmail.com>, linux-kselftest@vger.kernel.org, 
 Bernd Schubert <bernd@bsbernd.com>, Justin Oberdorf <joberdorf@ddn.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.17-dev-f0275
X-Developer-Signature: v=1; a=openpgp-sha256; l=8422; i=bernd@bsbernd.com;
 h=from:subject:message-id; bh=Bm9Njt0cTUcWWJJ41oDJKvlcEUtyz2umY9+Njw4MWT4=;
 b=kA0DAAgWMvNp7peNQvwByyZiAGsXTsigQNYhGf6MXVtJlYM86OrT+zghM5pRMHaqhmSdfGGex
 Ih1BAAWCAAdFiEEihi8PZT+Dh0m9a/XMvNp7peNQvwFAmsXTsgACgkQMvNp7peNQvxXRgD+JRsY
 rybQtsbK/cAJfH0Y+hr4q8pE1wKXFMx7gWxoqjAA/1/p+tqdIo5wzcJDJfFXbO8VS3ySfwz0I0I
 nhECC8osD
X-Developer-Key: i=bernd@bsbernd.com; a=openpgp;
 fpr=8A18BC3D94FE0E1D26F5AFD732F369EE978D42FC
X-Endpoint-Received: by B4 Relay for bernd@bsbernd.com/default with auth_id=772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Justin Oberdorf <joberdorf@ddn.com>

fuse_uring_queue_fuse_req() and fuse_uring_queue_bq_req() assigned a
request to a ring entry and dispatched the send as task work in the
server's task. Until that task work ran, the request was on no list.

A stopped server (SIGSTOP, a frozen cgroup) never ran that task work.
The request timeout aborted the connection, but the abort did not end
the request. The caller stayed in request_wait_answer() until the
server was continued or killed. With FUSE_HAS_SYNCFS the caller is
sync(2), so one stopped server blocked every sync on the host.

Reproducer, with libfuse 3.18's example/passthrough_ll:

  echo 10 > /proc/sys/fs/fuse/default_request_timeout
  passthrough_ll -f -o io_uring -o source=/some/dir /mnt/x &
  cat /mnt/x/file          # the ring serves
  kill -STOP $!
  stat /mnt/x/file         # from another shell

With this patch the stat returns ECONNABORTED after the timeout, while
the server is still stopped.

Entries whose send waits in task work get the state
FRRS_FUSE_REQ_PENDING_SEND. The abort ends their requests and marks
the entries FRRS_TEARDOWN. fuse_uring_send_in_task() then releases
the entry without ending the request a second time.

[Bernd:
 - put FRRS_FUSE_REQ_PENDING_SEND entries on their own list,
   ent_pending_send, instead of ent_w_req_queue
 - end their requests in fuse_uring_abort_end_queue_requests() and
   mark the entries FRRS_TEARDOWN, instead of a separate function
   that only cleared the request of the entry
 - fuse_uring_send_in_task() keeps its if/else and decides from the
   entry state, not from the stopped queue; the cmd of an aborted
   entry completes with -ECANCELED
]

Fixes: c2c9af9a0b13 ("fuse: Allow to queue fg requests through io-uring")
Cc: stable@vger.kernel.org
Signed-off-by: Justin Oberdorf <joberdorf@ddn.com>
---
 fs/fuse/dev_uring.c   | 50 ++++++++++++++++++++++++++++++++++++++++++++++++--
 fs/fuse/dev_uring_i.h |  9 +++++++++
 2 files changed, 57 insertions(+), 2 deletions(-)

diff --git a/fs/fuse/dev_uring.c b/fs/fuse/dev_uring.c
index c8d4652614d5..70ba0096fd0a 100644
--- a/fs/fuse/dev_uring.c
+++ b/fs/fuse/dev_uring.c
@@ -199,6 +199,7 @@ static void fuse_uring_req_end(struct fuse_ring_ent *ent, struct fuse_req *req,
 /* Abort all list queued request on the given ring queue */
 static void fuse_uring_abort_end_queue_requests(struct fuse_ring_queue *queue)
 {
+	struct fuse_ring_ent *ent;
 	struct fuse_req *req;
 	LIST_HEAD(req_list);
 
@@ -206,6 +207,18 @@ static void fuse_uring_abort_end_queue_requests(struct fuse_ring_queue *queue)
 	list_for_each_entry(req, &queue->fuse_req_queue, list)
 		clear_bit(FR_PENDING, &req->flags);
 	list_splice_init(&queue->fuse_req_queue, &req_list);
+
+	/*
+	 * The send task work of these entries does not run while the server
+	 * is stopped (SIGSTOP, a frozen cgroup), and their requests are on no
+	 * other list. The entries stay for that task work, which releases
+	 * them (fuse_uring_send_in_task).
+	 */
+	list_for_each_entry(ent, &queue->ent_pending_send, list) {
+		list_add_tail(&ent->fuse_req->list, &req_list);
+		ent->fuse_req = NULL;
+		ent->state = FRRS_TEARDOWN;
+	}
 	spin_unlock(&queue->lock);
 
 	/* must not hold queue lock to avoid order issues with fi->lock */
@@ -243,7 +256,10 @@ static bool ent_list_request_expired(struct fuse_chan *fch, struct list_head *li
 	if (!ent)
 		return false;
 
+	/* NULL once an abort ended the request of a pending send */
 	req = ent->fuse_req;
+	if (!req)
+		return false;
 
 	return time_is_before_jiffies(req->create_time +
 				      fch->timeout.req_timeout);
@@ -267,6 +283,7 @@ bool fuse_uring_request_expired(struct fuse_chan *fch)
 		if (fuse_request_expired(fch, &queue->fuse_req_queue) ||
 		    fuse_request_expired(fch, &queue->fuse_req_bg_queue) ||
 		    ent_list_request_expired(fch, &queue->ent_w_req_queue) ||
+		    ent_list_request_expired(fch, &queue->ent_pending_send) ||
 		    ent_list_request_expired(fch, &queue->ent_in_userspace)) {
 			spin_unlock(&queue->lock);
 			return true;
@@ -295,6 +312,7 @@ void fuse_uring_destruct(struct fuse_chan *fch)
 		WARN_ON(!list_empty(&queue->ent_avail_queue));
 		WARN_ON(!list_empty(&queue->ent_w_req_queue));
 		WARN_ON(!list_empty(&queue->ent_commit_queue));
+		WARN_ON(!list_empty(&queue->ent_pending_send));
 		WARN_ON(!list_empty(&queue->ent_in_userspace));
 
 		list_for_each_entry_safe(ent, next, &queue->ent_released,
@@ -388,6 +406,7 @@ static struct fuse_ring_queue *fuse_uring_create_queue(struct fuse_ring *ring,
 	INIT_LIST_HEAD(&queue->ent_avail_queue);
 	INIT_LIST_HEAD(&queue->ent_commit_queue);
 	INIT_LIST_HEAD(&queue->ent_w_req_queue);
+	INIT_LIST_HEAD(&queue->ent_pending_send);
 	INIT_LIST_HEAD(&queue->ent_in_userspace);
 	INIT_LIST_HEAD(&queue->fuse_req_queue);
 	INIT_LIST_HEAD(&queue->fuse_req_bg_queue);
@@ -541,6 +560,10 @@ static void fuse_uring_log_ent_state(struct fuse_ring *ring)
 			pr_info(" ent-commit-queue ring=%p qid=%d ent=%p state=%d\n",
 				ring, qid, ent, ent->state);
 		}
+		list_for_each_entry(ent, &queue->ent_pending_send, list) {
+			pr_info(" ent-pending-send ring=%p qid=%d ent=%p state=%d\n",
+				ring, qid, ent, ent->state);
+		}
 		spin_unlock(&queue->lock);
 	}
 	ring->stop_debug_log = 1;
@@ -1793,9 +1816,25 @@ static void fuse_uring_send_in_task(struct io_tw_req tw_req, io_tw_token_t tw)
 	struct io_uring_cmd *cmd = io_uring_cmd_from_tw(tw_req);
 	struct fuse_ring_ent *ent = uring_cmd_to_ring_ent(cmd);
 	struct fuse_ring_queue *queue = ent->queue;
+	bool aborted;
 	int err;
 
-	if (!tw.cancel) {
+	/*
+	 * Claim the entry: once claimed, an abort leaves it and its request
+	 * to this path; before, the abort ends the request.
+	 */
+	spin_lock(&queue->lock);
+	aborted = ent->state == FRRS_TEARDOWN;
+	if (!aborted) {
+		if (WARN_ON_ONCE(ent->state != FRRS_FUSE_REQ_PENDING_SEND))
+			pr_warn("%s qid=%d state=%d\n", __func__, queue->qid,
+				ent->state);
+		ent->state = FRRS_FUSE_REQ;
+		list_move_tail(&ent->list, &queue->ent_w_req_queue);
+	}
+	spin_unlock(&queue->lock);
+
+	if (!tw.cancel && !aborted) {
 		err = fuse_uring_prepare_send(ent, ent->fuse_req, issue_flags);
 		if (err) {
 			if (!fuse_uring_get_next_fuse_req(ent, queue,
@@ -1814,7 +1853,8 @@ static void fuse_uring_send_in_task(struct io_tw_req tw_req, io_tw_token_t tw)
 
 		io_uring_cmd_done(cmd, err, issue_flags);
 
-		fuse_uring_req_end(ent, ent->fuse_req, err, issue_flags);
+		if (!aborted)
+			fuse_uring_req_end(ent, ent->fuse_req, err, issue_flags);
 		kfree(ent);
 		if (atomic_dec_and_test(&queue->ring->queue_refs))
 			wake_up_all(&queue->ring->stop_waitq);
@@ -1879,6 +1919,9 @@ void fuse_uring_queue_fuse_req(struct fuse_iqueue *fiq, struct fuse_req *req)
 	}
 
 	fuse_uring_add_req_to_ring_ent(ent, req);
+	/* sent by the server's task work; an abort before that ends the req */
+	ent->state = FRRS_FUSE_REQ_PENDING_SEND;
+	list_move_tail(&ent->list, &queue->ent_pending_send);
 	spin_unlock(&queue->lock);
 	fuse_uring_dispatch_ent(ent);
 	return;
@@ -1930,6 +1973,9 @@ bool fuse_uring_queue_bq_req(struct fuse_req *req)
 				       list);
 	if (ent && req && !fuse_uring_prep_buffer(ent, req)) {
 		fuse_uring_add_req_to_ring_ent(ent, req);
+		/* sent by the server's task work; an abort before that ends the req */
+		ent->state = FRRS_FUSE_REQ_PENDING_SEND;
+		list_move_tail(&ent->list, &queue->ent_pending_send);
 		spin_unlock(&queue->lock);
 		fuse_uring_dispatch_ent(ent);
 	} else {
diff --git a/fs/fuse/dev_uring_i.h b/fs/fuse/dev_uring_i.h
index 263d0f8b9714..8ea0cb7e30c5 100644
--- a/fs/fuse/dev_uring_i.h
+++ b/fs/fuse/dev_uring_i.h
@@ -28,6 +28,12 @@ enum fuse_ring_req_state {
 	/* The ring entry got assigned a fuse req */
 	FRRS_FUSE_REQ,
 
+	/*
+	 * The ring entry got assigned a fuse req and the send is pending as
+	 * task work in the server's task (fuse_uring_dispatch_ent)
+	 */
+	FRRS_FUSE_REQ_PENDING_SEND,
+
 	/* The ring entry is in or on the way to user space */
 	FRRS_USERSPACE,
 
@@ -123,6 +129,9 @@ struct fuse_ring_queue {
 	struct list_head ent_w_req_queue;
 	struct list_head ent_commit_queue;
 
+	/* entries in state FRRS_FUSE_REQ_PENDING_SEND */
+	struct list_head ent_pending_send;
+
 	/* entries in userspace */
 	struct list_head ent_in_userspace;
 

-- 
2.55.0

