From: Bernd Schubert <bernd@bsbernd.com>
Date: Tue, 08 Dec 2026 01:26:38 +0100
Subject: [PATCH 7/9] selftests/fuse: test a zero-copy commit from another
 ring
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-fuse-fixes-for-7-5-v1-7-eb4f38af7c76@bsbernd.com>
References: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
In-Reply-To: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
To: fuse-devel@lists.linux.dev, Miklos Szeredi <miklos@szeredi.hu>, 
 Bernd Schubert <bschubert@ddn.com>, Luis Henriques <luis@igalia.com>, 
 Shuah Khan <shuah@kernel.org>, Christian Brauner <brauner@kernel.org>
Cc: Miklos Szeredi <mszeredi@redhat.com>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 Pavel Begunkov <asml.silence@gmail.com>, linux-kselftest@vger.kernel.org, 
 Bernd Schubert <bernd@bsbernd.com>
X-Mailer: b4 0.17-dev-f0275
X-Developer-Signature: v=1; a=openpgp-sha256; l=7802; i=bernd@bsbernd.com;
 h=from:subject:message-id; bh=4zOe+3FPobzMrT4jWp2GDRHRaZBbDaOVJGiCoL71vF8=;
 b=owGbwMvMwCFm9Dnz3fRepz+Mp9WSGLLF/U6+NS7nP7hsf/p2pify8+RvbUoKuCzMsslLcRl/Q
 FvHmiNzO0pZGMQ4GGTFFFm6JPbYTvnHJ6v2df11mDmsTCBDGLg4BWAiTV4M/wPCrCQEnXUZ0mZf
 urI5vGHjUjHjRAd1MeWT+qqT64S99zD8T3lSKL7s4OG4defXZJ2edLbz2Cce8eNWzkU3VwQuP2T
 ixQQA
X-Developer-Key: i=bernd@bsbernd.com; a=openpgp;
 fpr=8A18BC3D94FE0E1D26F5AFD732F369EE978D42FC
X-Endpoint-Received: by B4 Relay for bernd@bsbernd.com/default with auth_id=772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add zero_copy_cross_ring for "fuse: reject cross-ring commits for
zero-copy requests", and zero-copy queues to the test server.

The test fetches a zero-copy READ on the server ring and commits it
from another ring. The commit must fail with -EXDEV. Without the fix
it succeeds and unregisters the buffer of the other ring.

Signed-off-by: Bernd Schubert <bernd@bsbernd.com>
---
 .../selftests/filesystems/fuse/fuse_uring_common.c | 65 +++++++++++++++++++++-
 .../selftests/filesystems/fuse/fuse_uring_common.h |  6 +-
 .../selftests/filesystems/fuse/fuse_uring_test.c   | 34 ++++++++++-
 3 files changed, 99 insertions(+), 6 deletions(-)

diff --git a/tools/testing/selftests/filesystems/fuse/fuse_uring_common.c b/tools/testing/selftests/filesystems/fuse/fuse_uring_common.c
index cca6f093bdc1..8eae2535b33a 100644
--- a/tools/testing/selftests/filesystems/fuse/fuse_uring_common.c
+++ b/tools/testing/selftests/filesystems/fuse/fuse_uring_common.c
@@ -93,17 +93,62 @@ static struct io_uring_sqe *get_cmd_sqe(struct io_uring *ring, int dev_fd,
 	return sqe;
 }
 
+/* For commands that complete at submission: ADD_QUEUE, ADD_BUFPOOL */
+static int submit_cmd_and_wait(struct fuse_uring_server *srv, uint32_t cmd_op,
+			       const struct fuse_uring_cmd_req *req)
+{
+	struct fuse_uring_cmd_req *cmd_req;
+	struct io_uring_cqe *cqe;
+	int ret;
+
+	if (!get_cmd_sqe(&srv->ring, srv->dev_fd, cmd_op, &cmd_req))
+		return -EBUSY;
+	*cmd_req = *req;
+
+	ret = io_uring_submit_and_wait(&srv->ring, 1);
+	if (ret < 0)
+		return ret;
+	ret = io_uring_peek_cqe(&srv->ring, &cqe);
+	if (ret)
+		return ret;
+	ret = cqe->res;
+	io_uring_cqe_seen(&srv->ring, cqe);
+	return ret;
+}
+
 static int register_ent(struct fuse_uring_server *srv,
-			struct fuse_uring_ent *ent)
+			struct fuse_uring_ent *ent, unsigned int ent_idx)
 {
 	struct iovec iov[] = {
 		{ &ent->header, sizeof(ent->header) },
 		{ ent->payload, srv->payload_size },
 	};
+	struct fuse_uring_cmd_req req = { .qid = ent->qid };
 	struct fuse_uring_cmd_req *cmd_req;
 	struct io_uring_sqe *sqe;
 	int ret;
 
+	if (srv->zero_copy) {
+		/* zero-copy needs a bufpool, entries then carry no payload */
+		iov[1].iov_base = NULL;
+		iov[1].iov_len = 0;
+
+		/* ADD_QUEUE fails for a queue that exists */
+		if (ent_idx % srv->nr_ents == 0) {
+			req.flags = FUSE_URING_ZERO_COPY;
+			ret = submit_cmd_and_wait(srv, FUSE_IO_URING_CMD_ADD_QUEUE, &req);
+			if (ret)
+				return ret;
+		}
+
+		req.flags = 0;
+		req.bufpool.uaddr = (uintptr_t)ent->payload;
+		req.bufpool.len = srv->payload_size;
+		ret = submit_cmd_and_wait(srv, FUSE_IO_URING_CMD_ADD_BUFPOOL, &req);
+		if (ret)
+			return ret;
+	}
+
 	sqe = get_cmd_sqe(&srv->ring, srv->dev_fd, FUSE_IO_URING_CMD_REGISTER,
 			  &cmd_req);
 	if (!sqe)
@@ -113,13 +158,17 @@ static int register_ent(struct fuse_uring_server *srv,
 	sqe->addr = (uintptr_t)iov;
 	sqe->len = 2;
 	cmd_req->qid = ent->qid;
+
+	/* slot of the server's buffer table that gets the request pages */
+	if (srv->zero_copy)
+		cmd_req->ent_zero_copy_buf_index = ent_idx;
 	io_uring_sqe_set_data(sqe, ent);
 
 	ret = io_uring_submit(&srv->ring);
 	return ret == 1 ? 0 : ret;
 }
 
-int fuse_uring_server_start(struct fuse_uring_server *srv)
+int fuse_uring_server_start(struct fuse_uring_server *srv, bool zero_copy)
 {
 	const char *tmpdir = getenv("TMPDIR");
 	char opts[128];
@@ -130,6 +179,7 @@ int fuse_uring_server_start(struct fuse_uring_server *srv)
 	int ret;
 
 	memset(srv, 0, sizeof(*srv));
+	srv->zero_copy = zero_copy;
 	srv->payload_size = FUSE_URING_MAX_PAGES * getpagesize();
 
 	srv->nr_queues = get_nprocs_conf();
@@ -187,6 +237,13 @@ int fuse_uring_server_start(struct fuse_uring_server *srv)
 	if (ret)
 		return ret;
 
+	if (zero_copy) {
+		ret = io_uring_register_buffers_sparse(&srv->ring,
+						       srv->nr_queues * srv->nr_ents);
+		if (ret)
+			return ret;
+	}
+
 	srv->ents = calloc(srv->nr_queues * srv->nr_ents, sizeof(*srv->ents));
 	if (!srv->ents)
 		return -ENOMEM;
@@ -199,7 +256,7 @@ int fuse_uring_server_start(struct fuse_uring_server *srv)
 		ent->payload = malloc(srv->payload_size);
 		if (!ent->payload)
 			return -ENOMEM;
-		ret = register_ent(srv, ent);
+		ret = register_ent(srv, ent, ent_idx);
 		if (ret)
 			return ret;
 	}
@@ -279,6 +336,8 @@ static uint64_t fuse_uring_reply(struct fuse_uring_server *srv,
 			.open_flags = FOPEN_DIRECT_IO,
 		};
 
+		if (srv->zero_copy)
+			open_out.open_flags |= FOPEN_IO_URING_ZERO_COPY;
 		payload_sz = sizeof(open_out);
 		memcpy(payload, &open_out, payload_sz);
 		break;
diff --git a/tools/testing/selftests/filesystems/fuse/fuse_uring_common.h b/tools/testing/selftests/filesystems/fuse/fuse_uring_common.h
index 5c44c318bdec..4071de517bbd 100644
--- a/tools/testing/selftests/filesystems/fuse/fuse_uring_common.h
+++ b/tools/testing/selftests/filesystems/fuse/fuse_uring_common.h
@@ -5,6 +5,7 @@
 
 #define _GNU_SOURCE
 #include <limits.h>
+#include <stdbool.h>
 #include <stdint.h>
 #include <sys/types.h>
 #include <liburing.h>
@@ -13,7 +14,7 @@
 struct fuse_uring_ent {
 	struct fuse_uring_req_header header;
 
-	/* per entry payload buffer */
+	/* per entry payload buffer, or the bufpool of a zero-copy queue */
 	void *payload;
 	unsigned int qid;
 };
@@ -25,6 +26,7 @@ struct fuse_uring_server {
 	/* directory name in /sys/fs/fuse/connections */
 	unsigned int conn;
 	int dev_fd;
+	bool zero_copy;
 	size_t payload_size;
 	unsigned int nr_queues;
 
@@ -36,7 +38,7 @@ struct fuse_uring_server {
 
 int fuse_uring_ring_init(struct io_uring *ring, unsigned int nr_queues,
 			 unsigned int flags);
-int fuse_uring_server_start(struct fuse_uring_server *srv);
+int fuse_uring_server_start(struct fuse_uring_server *srv, bool zero_copy);
 void fuse_uring_server_stop(struct fuse_uring_server *srv);
 int fuse_uring_abort(struct fuse_uring_server *srv);
 
diff --git a/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c b/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c
index d9f28cad689e..b25ef6b5f19f 100644
--- a/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c
+++ b/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c
@@ -53,7 +53,7 @@ TEST_F(fuse_uring, abort_pending_send)
 	struct pollfd pfd;
 	pid_t app;
 
-	ASSERT_EQ(0, fuse_uring_server_start(&srv));
+	ASSERT_EQ(0, fuse_uring_server_start(&srv, false));
 	app = fuse_uring_start_reader(srv.mnt);
 	ASSERT_LT(0, app);
 
@@ -73,4 +73,36 @@ TEST_F(fuse_uring, abort_pending_send)
 	fuse_uring_server_stop(&srv);
 }
 
+/* The zero-copy buffer of a request is registered in the ring that fetched it */
+TEST_F(fuse_uring, zero_copy_cross_ring)
+{
+	struct fuse_uring_server srv;
+	struct fuse_uring_ent *ent;
+	struct io_uring other_ring;
+	struct io_uring_cqe *cqe;
+	pid_t app;
+
+	ASSERT_EQ(0, fuse_uring_server_start(&srv, true));
+
+	/* other_ring sends the commit of one queue */
+	ASSERT_EQ(0, fuse_uring_ring_init(&other_ring, 1, 0));
+	app = fuse_uring_start_reader(srv.mnt);
+	ASSERT_LT(0, app);
+
+	ent = fuse_uring_serve_until(&srv, FUSE_READ);
+	ASSERT_NE(NULL, ent);
+	ASSERT_TRUE(ent->header.ring_ent_in_out.flags & FUSE_URING_ENT_ZERO_COPY);
+
+	/* a rejected commit completes at submission, an accepted one stays as fetch */
+	ASSERT_EQ(0, fuse_uring_commit(&srv, &other_ring, ent));
+	ASSERT_EQ(0, io_uring_peek_cqe(&other_ring, &cqe));
+	EXPECT_EQ(-EXDEV, cqe->res);
+	io_uring_cqe_seen(&other_ring, cqe);
+
+	ASSERT_EQ(0, fuse_uring_abort(&srv));
+	io_uring_queue_exit(&other_ring);
+	fuse_uring_server_stop(&srv);
+	fuse_uring_join_reader(app);
+}
+
 TEST_HARNESS_MAIN

-- 
2.55.0

