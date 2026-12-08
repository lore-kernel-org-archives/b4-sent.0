From: Bernd Schubert <bernd@bsbernd.com>
Date: Tue, 08 Dec 2026 01:26:37 +0100
Subject: [PATCH 6/9] fuse: reject cross-ring commits for zero-copy queues
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-fuse-fixes-for-7-5-v1-6-eb4f38af7c76@bsbernd.com>
References: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
In-Reply-To: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
To: fuse-devel@lists.linux.dev, Miklos Szeredi <miklos@szeredi.hu>, 
 Bernd Schubert <bschubert@ddn.com>, Luis Henriques <luis@igalia.com>, 
 Shuah Khan <shuah@kernel.org>, Christian Brauner <brauner@kernel.org>
Cc: Miklos Szeredi <mszeredi@redhat.com>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 Pavel Begunkov <asml.silence@gmail.com>, linux-kselftest@vger.kernel.org, 
 Bernd Schubert <bernd@bsbernd.com>, minki Jung <minki@luxferre.cc>
X-Mailer: b4 0.17-dev-f0275
X-Developer-Signature: v=1; a=openpgp-sha256; l=3791; i=bernd@bsbernd.com;
 h=from:subject:message-id; bh=ZIxBUsLi9841uiQOugvUOulL8EU6VgB8J5VdNIJKI50=;
 b=owGbwMvMwCFm9Dnz3fRepz+Mp9WSGLLF/U52NXg0tj3fVPHrx4fCdh73psnZn1cEf/65j/NMb
 uR+Bi67jlIWBjEOBlkxRZYuiT22U/7xyap9XX8dZg4rE8gQBi5OAZjIsRSG/4GvC9Y5Vj223bqs
 xryv+cDrU/LGyxecjRdbv0NVJjdseRLD/4J3p1s7F019E7Y4srds9nUHs5XzPhX+clOuOXvR48n
 uajYA
X-Developer-Key: i=bernd@bsbernd.com; a=openpgp;
 fpr=8A18BC3D94FE0E1D26F5AFD732F369EE978D42FC
X-Endpoint-Received: by B4 Relay for bernd@bsbernd.com/default with auth_id=772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: minki Jung <minki@luxferre.cc>

FUSE zero-copy request pages are registered as a fixed buffer in the
io_uring context that fetches the request. The fetch command completes
before userspace submits COMMIT_AND_FETCH, which sets ent->cmd to the
new command. A commit from another context then unregisters the wrong
buffer table, leaving the original registration accessible after the
client request completes.

Bind a zero-copy queue to the io_uring context that adds it. Reject
REGISTER and COMMIT_AND_FETCH from another context with -EXDEV.

[Bernd:
 - check the io_uring context per queue, not per request, as suggested
   by Joanne Koong
 - compare io_uring_cmd_ctx_handle() and drop the new io_uring instance
   ID
 - also reject REGISTER from another context, as its entries could
   never commit
]

Fixes: 43f8343858eb ("fuse: add zero-copy over io-uring")
Signed-off-by: minki Jung <minki@luxferre.cc>
Signed-off-by: Bernd Schubert <bernd@bsbernd.com>
---
 fs/fuse/dev_uring.c   | 22 ++++++++++++++++++----
 fs/fuse/dev_uring_i.h |  3 +++
 2 files changed, 21 insertions(+), 4 deletions(-)

diff --git a/fs/fuse/dev_uring.c b/fs/fuse/dev_uring.c
index 70ba0096fd0a..54f9fc92306d 100644
--- a/fs/fuse/dev_uring.c
+++ b/fs/fuse/dev_uring.c
@@ -382,7 +382,7 @@ void fuse_uring_conn_init(struct fuse_chan *fch)
 }
 
 static struct fuse_ring_queue *fuse_uring_create_queue(struct fuse_ring *ring,
-						       int qid, bool zero_copy,
+						       int qid, void *zero_copy_ctx,
 						       bool fail_if_exists)
 {
 	struct fuse_chan *fch = ring->chan;
@@ -401,7 +401,8 @@ static struct fuse_ring_queue *fuse_uring_create_queue(struct fuse_ring *ring,
 	queue->qid = qid;
 	queue->ring = ring;
 	spin_lock_init(&queue->lock);
-	queue->zero_copy = zero_copy;
+	queue->zero_copy = zero_copy_ctx != NULL;
+	queue->zero_copy_ctx = zero_copy_ctx;
 
 	INIT_LIST_HEAD(&queue->ent_avail_queue);
 	INIT_LIST_HEAD(&queue->ent_commit_queue);
@@ -1308,6 +1309,12 @@ static int fuse_uring_commit_fetch(struct io_uring_cmd *cmd, int issue_flags,
 	queue = READ_ONCE(ring->queues[qid]);
 	if (!queue)
 		return err;
+
+	/* Another ring would unregister the wrong buffer table. */
+	if (queue->zero_copy &&
+	    queue->zero_copy_ctx != io_uring_cmd_ctx_handle(cmd))
+		return -EXDEV;
+
 	fpq = &queue->fpq;
 
 	if (!READ_ONCE(fch->connected))
@@ -1570,11 +1577,16 @@ static int fuse_uring_register(struct io_uring_cmd *cmd,
 
 	queue = READ_ONCE(ring->queues[qid]);
 	if (!queue) {
-		queue = fuse_uring_create_queue(ring, qid, false, false);
+		queue = fuse_uring_create_queue(ring, qid, NULL, false);
 		if (IS_ERR(queue))
 			return PTR_ERR(queue);
 	}
 
+	/* A commit from another ring would be rejected with -EXDEV. */
+	if (queue->zero_copy &&
+	    queue->zero_copy_ctx != io_uring_cmd_ctx_handle(cmd))
+		return -EXDEV;
+
 	/*
 	 * The created queue above does not need to be destructed in
 	 * case of entry errors below, will be done at ring destruction time.
@@ -1611,7 +1623,9 @@ static int fuse_uring_add_queue(struct io_uring_cmd *cmd, struct fuse_chan *fch)
 	if (zero_copy && !capable(CAP_SYS_ADMIN))
 		return -EPERM;
 
-	queue = fuse_uring_create_queue(ring, qid, zero_copy, true);
+	queue = fuse_uring_create_queue(ring, qid,
+					zero_copy ? io_uring_cmd_ctx_handle(cmd) : NULL,
+					true);
 	if (IS_ERR(queue))
 		return PTR_ERR(queue);
 
diff --git a/fs/fuse/dev_uring_i.h b/fs/fuse/dev_uring_i.h
index 8ea0cb7e30c5..ae42315639e3 100644
--- a/fs/fuse/dev_uring_i.h
+++ b/fs/fuse/dev_uring_i.h
@@ -157,6 +157,9 @@ struct fuse_ring_queue {
 	struct fuse_bufpool *bufpool;
 
 	bool zero_copy;
+
+	/* the io_uring context holding the zero-copy buffer tables */
+	void *zero_copy_ctx;
 };
 
 /*

-- 
2.55.0

