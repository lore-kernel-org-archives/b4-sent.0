From: Justin Oberdorf <joberdorf@ddn.com>
Date: Tue, 01 Dec 2026 11:12:18 -0500
Subject: [PATCH] fuse: io-uring: end the request of a pending send on abort
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-fuse-uring-abort-pending-send-v1-1-3386615f48c3@ddn.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBG4auQWTsJ7aKxXsW4gPYHx0UhM9SYE
 O5u0dXLt3k7GVRgdOt2UrzFZCkN7tJReg5lBktuJt/74HzveKoGripl5mFcdOMVJZ+yVs4pRBc
 RryEnao9VMcnn978//rY6vpC2c0rH8QX+dy6VgQAAAA==
X-Change-ID: 20261201-fuse-uring-abort-pending-send-dc6919e986dc
To: Bernd Schubert <bernd@bsbernd.com>, 
 Joanne Koong <joannelkoong@gmail.com>, Miklos Szeredi <miklos@szeredi.hu>, 
 Pavel Begunkov <asml.silence@gmail.com>, Luis Henriques <luis@igalia.com>
Cc: Miklos Szeredi <mszeredi@redhat.com>, 
 Bernd Schubert <bschubert@ddn.com>, fuse-devel@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Justin Oberdorf <joberdorf@ddn.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796141539; l=9850;
 i=joberdorf@ddn.com; s=20261201; h=from:subject:message-id;
 bh=M0Zf7jdrGNwDkIzMSPBXrsgRtCgPBfzP8SWSXlkW5y0=;
 b=dGUslD4AU4wgRne44s76K1f2HPSeIISaoGlkn0W3mNTbL+9v7LhZ+AMcRoHGQ2aPuszo+0ZMv
 Cl8s/7TSKlWDZQAujtf0WdtXV3dAHf1p4Gg5FR0+kP4zTqRodAe/pYC
X-Developer-Key: i=joberdorf@ddn.com; a=ed25519;
 pk=OHc7Su6VhkuLCfrOiCyRlRtlCwAhd27REBDw2juhdE0=
X-Endpoint-Received: by B4 Relay for joberdorf@ddn.com/20261201 with auth_id=1713
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a request is queued through io-uring and a ring entry is available,
fuse_uring_queue_fuse_req() (and fuse_uring_queue_bq_req()) assigns the
request to the entry and dispatches the send as task work in the server's
task (fuse_uring_dispatch_ent -> io_uring_cmd_complete_in_task). Until that
task work runs, the entry sits on ent_w_req_queue and the request is on no
list at all (fuse_uring_add_req_to_ring_ent() detaches it; it is hashed
into fpq->processing only by fuse_uring_send()).

A stopped server never runs that task work: SIGSTOP, a frozen cgroup, a
debugger. That is exactly the server the request timeout is there for, and
fuse_uring_request_expired() does see the entry (ent_list_request_expired()
on ent_w_req_queue) and aborts the connection. But the abort ends nothing
for it: fuse_uring_abort_end_requests() ends only fuse_req_queue and
fuse_uring_teardown_entries() handles only ent_in_userspace and
ent_avail_queue. The caller stays in request_wait_answer() until the server
is continued or killed, and fuse_uring_async_stop_queues() logs
" ent-req-queue ... state=3" every 50 ms meanwhile. An idle server has
every entry available, so this is the common shape of a frozen server, and
the request timeout is ineffective for it. With FUSE_HAS_SYNCFS the caller
is sync(2): one stopped server pins every host-wide sync in D state. The
classic /dev/fuse transport leaves such a request on fiq->pending, which
the abort ends.

Reproducer, with libfuse 3.18's example/passthrough_ll (its io-uring
queues run in the multi-threaded loop) and the timeout from the sysctl, so
no server option is involved:

  echo 10 > /proc/sys/fs/fuse/default_request_timeout
  passthrough_ll -f -o io_uring -o source=/some/dir /mnt/x &
  cat /mnt/x/file          # the ring serves
  kill -STOP $!
  stat /mnt/x/file         # from another shell

v7.4-rc5: the stat hangs; from 5 s after the abort the kernel logs
" ent-req-queue ring=... state=3" every 50 ms; kill -CONT (or -KILL)
frees it - 45 s later in the run traced here. ftrace of that run:
fuse_uring_queue_fuse_req from stat on CPU 5, fuse_chan_abort from the
timeout work 15 s later, and the queue-5 thread's
fuse_uring_send_in_task only after SIGCONT. With this patch the stat
returns ECONNABORTED 15 s after it was issued (the timeout plus one check
period), the server still stopped. Our own server, which negotiates the
timeout at INIT, showed the same with sync(2) as the caller.

Fix it in two halves that hand the entry over under the queue lock:

 - Entries dispatched to task work get a state of their own,
   FRRS_FUSE_REQ_PENDING_SEND, set under the queue lock by the two
   dispatching paths. The synchronous send in
   fuse_uring_get_next_fuse_req() keeps FRRS_FUSE_REQ: it copies at once in
   the server's own syscall.

 - fuse_uring_abort_end_requests() detaches and ends the requests of every
   FRRS_FUSE_REQ_PENDING_SEND entry (fuse_dev_end_requests(), as for
   fuse_req_queue). The entries stay for their task work.

 - fuse_uring_send_in_task() takes the queue lock first: on a live queue it
   claims the entry (state FRRS_FUSE_REQ) and proceeds as before; on a
   stopped queue, or on cancel, it releases the entry the way the cancel
   branch did, ending the request only if the abort has not.

ent_list_request_expired() tolerates an entry whose request the abort took
(a concurrent fusectl abort can race the timeout check there).

The entry's cmd still completes only when its task work runs, so
fuse_uring_wait_stopped_queues() keeps its semantics: killing the stopped
server is what releases the ring, as before.

Fixes: c2c9af9a0b13 ("fuse: Allow to queue fg requests through io-uring")
Cc: stable@vger.kernel.org
Signed-off-by: Justin Oberdorf <joberdorf@ddn.com>
---
Single patch; the description is in the commit message.
---
 fs/fuse/dev_uring.c   | 89 ++++++++++++++++++++++++++++++++++++++++++---------
 fs/fuse/dev_uring_i.h |  6 ++++
 2 files changed, 80 insertions(+), 15 deletions(-)

diff --git a/fs/fuse/dev_uring.c b/fs/fuse/dev_uring.c
index 460776cd69cd..874ea0c2a561 100644
--- a/fs/fuse/dev_uring.c
+++ b/fs/fuse/dev_uring.c
@@ -194,6 +194,40 @@ static void fuse_uring_abort_end_queue_requests(struct fuse_ring_queue *queue)
 	fuse_dev_end_requests(&req_list);
 }
 
+/*
+ * End the requests of entries whose send is still pending as task work in
+ * the server's task (fuse_uring_dispatch_ent). That task work does not run
+ * while the server is stopped (SIGSTOP, a frozen cgroup) - exactly the case
+ * the request timeout aborts the connection for - and nothing else would end
+ * these requests: they are on no list, only reachable through their entry.
+ * The entries stay for their task work, which finds the queue stopped and
+ * releases them (fuse_uring_send_in_task).
+ */
+static void fuse_uring_abort_end_pending_send_requests(struct fuse_ring_queue *queue)
+{
+	struct fuse_ring_ent *ent;
+	struct fuse_req *req;
+	LIST_HEAD(req_list);
+
+	spin_lock(&queue->lock);
+	list_for_each_entry(ent, &queue->ent_w_req_queue, list) {
+		if (ent->state != FRRS_FUSE_REQ_PENDING_SEND)
+			continue;
+
+		req = ent->fuse_req;
+		if (WARN_ON_ONCE(!req))
+			continue;
+
+		ent->fuse_req = NULL;
+		/* detached since fuse_uring_add_req_to_ring_ent() */
+		list_add_tail(&req->list, &req_list);
+	}
+	spin_unlock(&queue->lock);
+
+	/* must not hold queue lock to avoid order issues with fi->lock */
+	fuse_dev_end_requests(&req_list);
+}
+
 void fuse_uring_abort_end_requests(struct fuse_ring *ring)
 {
 	int qid;
@@ -213,6 +247,7 @@ void fuse_uring_abort_end_requests(struct fuse_ring *ring)
 		spin_unlock(&fch->bg_lock);
 		spin_unlock(&queue->lock);
 		fuse_uring_abort_end_queue_requests(queue);
+		fuse_uring_abort_end_pending_send_requests(queue);
 	}
 }
 
@@ -225,7 +260,10 @@ static bool ent_list_request_expired(struct fuse_chan *fch, struct list_head *li
 	if (!ent)
 		return false;
 
+	/* NULL once an abort ended the request of a pending send */
 	req = ent->fuse_req;
+	if (!req)
+		return false;
 
 	return time_is_before_jiffies(req->create_time +
 				      fch->timeout.req_timeout);
@@ -1745,9 +1783,19 @@ static void fuse_uring_send_in_task(struct io_tw_req tw_req, io_tw_token_t tw)
 	struct io_uring_cmd *cmd = io_uring_cmd_from_tw(tw_req);
 	struct fuse_ring_ent *ent = uring_cmd_to_ring_ent(cmd);
 	struct fuse_ring_queue *queue = ent->queue;
+	struct fuse_req *req;
 	int err;
 
-	if (!tw.cancel) {
+	spin_lock(&queue->lock);
+	WARN_ON_ONCE(ent->state != FRRS_FUSE_REQ_PENDING_SEND);
+	if (!tw.cancel && !queue->stopped) {
+		/*
+		 * Claim the entry: from here on an abort leaves it and its
+		 * request to this path (fuse_uring_abort_end_pending_send_requests).
+		 */
+		ent->state = FRRS_FUSE_REQ;
+		spin_unlock(&queue->lock);
+
 		err = fuse_uring_prepare_send(ent, ent->fuse_req, issue_flags);
 		if (err) {
 			if (!fuse_uring_get_next_fuse_req(ent, queue,
@@ -1756,21 +1804,28 @@ static void fuse_uring_send_in_task(struct io_tw_req tw_req, io_tw_token_t tw)
 			err = 0;
 		}
 		fuse_uring_send(ent, cmd, err, issue_flags);
-	} else {
-		err = -ECANCELED;
-
-		spin_lock(&queue->lock);
-		list_del_init(&ent->list);
-		fuse_uring_recycle_buffer(ent);
-		spin_unlock(&queue->lock);
-
-		io_uring_cmd_done(cmd, err, issue_flags);
-
-		fuse_uring_req_end(ent, ent->fuse_req, err, issue_flags);
-		kfree(ent);
-		if (atomic_dec_and_test(&queue->ring->queue_refs))
-			wake_up_all(&queue->ring->stop_waitq);
+		return;
 	}
+
+	/*
+	 * The task is dying (cancel) or the connection got aborted before the
+	 * send ran: release the entry. The abort may have ended the request
+	 * already (fuse_req is NULL then); end it here otherwise.
+	 */
+	err = tw.cancel ? -ECANCELED : -ENOTCONN;
+	req = ent->fuse_req;
+	list_del_init(&ent->list);
+	fuse_uring_recycle_buffer(ent);
+	spin_unlock(&queue->lock);
+
+	io_uring_cmd_done(cmd, err, issue_flags);
+
+	if (req)
+		fuse_uring_req_end(ent, req, tw.cancel ? err : -ECONNABORTED,
+				   issue_flags);
+	kfree(ent);
+	if (atomic_dec_and_test(&queue->ring->queue_refs))
+		wake_up_all(&queue->ring->stop_waitq);
 }
 
 static struct fuse_ring_queue *fuse_uring_task_to_queue(struct fuse_ring *ring)
@@ -1831,6 +1886,8 @@ void fuse_uring_queue_fuse_req(struct fuse_iqueue *fiq, struct fuse_req *req)
 	}
 
 	fuse_uring_add_req_to_ring_ent(ent, req);
+	/* sent by the server's task work; an abort before that ends the req */
+	ent->state = FRRS_FUSE_REQ_PENDING_SEND;
 	spin_unlock(&queue->lock);
 	fuse_uring_dispatch_ent(ent);
 	return;
@@ -1882,6 +1939,8 @@ bool fuse_uring_queue_bq_req(struct fuse_req *req)
 				       list);
 	if (ent && req && !fuse_uring_prep_buffer(ent, req)) {
 		fuse_uring_add_req_to_ring_ent(ent, req);
+		/* sent by the server's task work; an abort before that ends the req */
+		ent->state = FRRS_FUSE_REQ_PENDING_SEND;
 		spin_unlock(&queue->lock);
 		fuse_uring_dispatch_ent(ent);
 	} else {
diff --git a/fs/fuse/dev_uring_i.h b/fs/fuse/dev_uring_i.h
index 263d0f8b9714..95c182d5087b 100644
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
 

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261201-fuse-uring-abort-pending-send-dc6919e986dc

Best regards,
--  
Justin Oberdorf <joberdorf@ddn.com>

