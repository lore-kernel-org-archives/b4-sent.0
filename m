From: Bernd Schubert <bernd@bsbernd.com>
Date: Tue, 08 Dec 2026 01:26:34 +0100
Subject: [PATCH 3/9] fuse-uring: detach a cmd from its entry before
 completing it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-fuse-fixes-for-7-5-v1-3-eb4f38af7c76@bsbernd.com>
References: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
In-Reply-To: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
To: fuse-devel@lists.linux.dev, Miklos Szeredi <miklos@szeredi.hu>, 
 Bernd Schubert <bschubert@ddn.com>, Luis Henriques <luis@igalia.com>, 
 Shuah Khan <shuah@kernel.org>, Christian Brauner <brauner@kernel.org>
Cc: Miklos Szeredi <mszeredi@redhat.com>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 Pavel Begunkov <asml.silence@gmail.com>, linux-kselftest@vger.kernel.org, 
 Bernd Schubert <bernd@bsbernd.com>, Lee Seong Hyeon <ihopenre@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.17-dev-f0275
X-Developer-Signature: v=1; a=openpgp-sha256; l=4998; i=bernd@bsbernd.com;
 h=from:subject:message-id; bh=FbZV6CuVbMCfIoHvtNO7v0UmGLVEnpi4s4SA+BDXiCI=;
 b=owGbwMvMwCFm9Dnz3fRepz+Mp9WSGLLF/U5ceJZYFWrcyTCRcR+b7ar00kszv+3Odm2a3vjpU
 8a7OQ/WdZSyMIhxMMiKKbJ0SeyxnfKPT1bt6/rrMHNYmUCGMHBxCsBEruxi+Kd21a5bucjUbc5c
 o8tFb46VW7F3LT+wVH6PcdieWOtXZnkM/6NnyhjP2WbQ3dNs8TcowKz6+YOcDr8tbgzPQtjEy3p
 jWAA=
X-Developer-Key: i=bernd@bsbernd.com; a=openpgp;
 fpr=8A18BC3D94FE0E1D26F5AFD732F369EE978D42FC
X-Endpoint-Received: by B4 Relay for bernd@bsbernd.com/default with auth_id=772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Lee Seong Hyeon <ihopenre@gmail.com>

fuse_uring_send() and fuse_uring_entry_teardown() complete the io-uring
cmd after dropping queue->lock. Until io_uring_cmd_done() has removed it
from the cancelable list, the cmd can still be passed to
fuse_uring_cancel(), and its pdu still points at the ring entry.

The entry does not belong to that cmd any more at this point. In the
fuse_uring_send() case the request is already on the processing queue, so
the server can commit it with another cmd right away. If no further
request is queued the entry ends up in FRRS_AVAILABLE again, now with
ent->cmd set to the new cmd.

fuse_uring_cancel() only checks ent->state. A cancel of the old cmd in
that window therefore completes the old cmd, which its sender then
completes a second time, and frees an entry that the new cmd still
points at. The next cancel of the new cmd reads the freed entry:

  BUG: KASAN: slab-use-after-free in fuse_uring_cmd+0x2870/0x2d30
  Read of size 8 at addr ffff888002c81a28 by task init/63
   fuse_uring_cmd+0x2870/0x2d30
   io_uring_try_cancel_uring_cmd+0x17d/0x340
   io_uring_try_cancel_requests+0x6ec/0x770
   io_ring_ctx_cancel+0xfb/0x1d0
   io_ring_ctx_wait_and_kill+0x262/0x660
   io_uring_release+0x36/0x40
  Freed by task 1:
   kfree+0x154/0x420
   fuse_uring_cmd+0x1dd8/0x2d30
   io_uring_try_cancel_uring_cmd+0x17d/0x340

The cancel path takes the ring uring_lock, so the window only exists when
the completing side does not hold it, i.e. when the commit is issued from
io-wq (IOSQE_ASYNC).

Record the queue in the cmd pdu and clear pdu->ent under queue->lock
whenever a cmd is detached from its entry for a completion outside of the
lock. fuse_uring_cancel() takes the lock through the queue, which outlives
all cmds issued on it, and only touches the entry if the cmd is still
attached to it.

Fixes: b6236c8407cb ("fuse: {io-uring} Prevent mount point hang on fuse-server termination")
Fixes: 198f45eeb9f7 ("fuse-uring: fix moving cancelled entry to ent_in_userspace list")
Cc: stable@vger.kernel.org
Signed-off-by: Lee Seong Hyeon <ihopenre@gmail.com>
---
 fs/fuse/dev_uring.c | 36 ++++++++++++++++++++++++++++++------
 1 file changed, 30 insertions(+), 6 deletions(-)

diff --git a/fs/fuse/dev_uring.c b/fs/fuse/dev_uring.c
index 2697607fb906..c8d4652614d5 100644
--- a/fs/fuse/dev_uring.c
+++ b/fs/fuse/dev_uring.c
@@ -30,7 +30,9 @@ bool fuse_uring_enabled(void)
 }
 
 struct fuse_uring_pdu {
+	/* protected by queue->lock once the cmd is cancelable */
 	struct fuse_ring_ent *ent;
+	struct fuse_ring_queue *queue;
 };
 
 struct fuse_zero_copy_bvs {
@@ -82,6 +84,22 @@ static void uring_cmd_set_ring_ent(struct io_uring_cmd *cmd,
 		io_uring_cmd_to_pdu(cmd, struct fuse_uring_pdu);
 
 	pdu->ent = ring_ent;
+	pdu->queue = ring_ent->queue;
+}
+
+/*
+ * The cmd is about to be completed outside of queue->lock and stays on the
+ * io-uring cancelable list until then. Detach it from the entry, which may
+ * get a new cmd (or be freed) before the completion is done.
+ */
+static void uring_cmd_clear_ring_ent(struct io_uring_cmd *cmd,
+				     struct fuse_ring_queue *queue)
+{
+	struct fuse_uring_pdu *pdu =
+		io_uring_cmd_to_pdu(cmd, struct fuse_uring_pdu);
+
+	lockdep_assert_held(&queue->lock);
+	pdu->ent = NULL;
 }
 
 static struct fuse_ring_ent *uring_cmd_to_ring_ent(struct io_uring_cmd *cmd)
@@ -418,6 +436,8 @@ static void fuse_uring_entry_teardown(struct fuse_ring_ent *ent)
 	spin_lock(&queue->lock);
 	cmd = ent->cmd;
 	ent->cmd = NULL;
+	if (cmd)
+		uring_cmd_clear_ring_ent(cmd, queue);
 	req = ent->fuse_req;
 	ent->fuse_req = NULL;
 	if (req) {
@@ -581,17 +601,20 @@ void fuse_uring_stop_queues(struct fuse_ring *ring)
 static void fuse_uring_cancel(struct io_uring_cmd *cmd,
 			      unsigned int issue_flags)
 {
-	struct fuse_ring_ent *ent = uring_cmd_to_ring_ent(cmd);
-	struct fuse_ring_queue *queue;
+	struct fuse_uring_pdu *pdu =
+		io_uring_cmd_to_pdu(cmd, struct fuse_uring_pdu);
+	struct fuse_ring_queue *queue = pdu->queue;
+	struct fuse_ring_ent *ent;
 	bool need_cmd_done = false;
 
 	/*
-	 * direct access on ent - it must not be destructed as long as
-	 * IO_URING_F_CANCEL might come up
+	 * The queue outlives every cmd that was issued on it. The entry does
+	 * not: it is only valid while this cmd is still attached to it, which
+	 * is what pdu->ent tells under queue->lock.
 	 */
-	queue = ent->queue;
 	spin_lock(&queue->lock);
-	if (ent->state == FRRS_AVAILABLE) {
+	ent = pdu->ent;
+	if (ent && ent->state == FRRS_AVAILABLE) {
 		list_del_init(&ent->list);
 		need_cmd_done = true;
 		ent->cmd = NULL;
@@ -1230,6 +1253,7 @@ static void fuse_uring_send(struct fuse_ring_ent *ent, struct io_uring_cmd *cmd,
 	ent->state = FRRS_USERSPACE;
 	list_move_tail(&ent->list, &queue->ent_in_userspace);
 	ent->cmd = NULL;
+	uring_cmd_clear_ring_ent(cmd, queue);
 	fuse_uring_add_to_pq(ent);
 	spin_unlock(&queue->lock);
 

-- 
2.55.0

