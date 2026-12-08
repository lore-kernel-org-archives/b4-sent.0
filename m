From: Bernd Schubert <bernd@bsbernd.com>
Date: Tue, 08 Dec 2026 01:26:36 +0100
Subject: [PATCH 5/9] selftests/fuse: test an abort while a request send is
 queued
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-fuse-fixes-for-7-5-v1-5-eb4f38af7c76@bsbernd.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=17377; i=bernd@bsbernd.com;
 h=from:subject:message-id; bh=H9mGIo1ggyjWZPv0c+OQMNcpbo9c1j+wzYdzD56tqoc=;
 b=owGbwMvMwCFm9Dnz3fRepz+Mp9WSGLLF/U6UdZ7YWH+lVOJd/fTE/9bxMQ5CIjN8jPVKy9i+J
 K8zkcvoKGVhEONgkBVTZOmS2GM75R+frNrX9ddh5rAygQxh4OIUgIkkSzD8jyzx8WVX4Cu/8Oun
 x9pURzlx5kttkU8VeIRlNoW5265QYmS4ejT61sRMIbk9rmXenCytW7eLVWzgfSmvmn+JMT+rs4g
 DAA==
X-Developer-Key: i=bernd@bsbernd.com; a=openpgp;
 fpr=8A18BC3D94FE0E1D26F5AFD732F369EE978D42FC
X-Endpoint-Received: by B4 Relay for bernd@bsbernd.com/default with auth_id=772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add fuse_uring_test, with a raw fuse-over-io-uring server in the test
process, and a test for the fix that ends the requests of entries whose
send is still queued as task work.

The server ring uses IORING_SETUP_DEFER_TASKRUN, and the server does
not enter it after the READ is dispatched. The send of the READ stays
queued as task work, and the test aborts the connection. Without the
fix the application's read() hangs. With it read() gets -ECONNABORTED.

Signed-off-by: Bernd Schubert <bernd@bsbernd.com>
---
 .../testing/selftests/filesystems/fuse/.gitignore  |   1 +
 tools/testing/selftests/filesystems/fuse/Makefile  |   3 +
 .../selftests/filesystems/fuse/fuse_uring_common.c | 379 +++++++++++++++++++++
 .../selftests/filesystems/fuse/fuse_uring_common.h |  55 +++
 .../selftests/filesystems/fuse/fuse_uring_test.c   |  76 +++++
 5 files changed, 514 insertions(+)

diff --git a/tools/testing/selftests/filesystems/fuse/.gitignore b/tools/testing/selftests/filesystems/fuse/.gitignore
index 7c787313e69b..a2078268ddcc 100644
--- a/tools/testing/selftests/filesystems/fuse/.gitignore
+++ b/tools/testing/selftests/filesystems/fuse/.gitignore
@@ -6,3 +6,4 @@ write_extend_eof_test
 fuse_acl_cache_test
 fuse_symlink_cache_test
 fuse_readdir_cache_test
+fuse_uring_test
diff --git a/tools/testing/selftests/filesystems/fuse/Makefile b/tools/testing/selftests/filesystems/fuse/Makefile
index e3ae3acff113..d1cb8154a82f 100644
--- a/tools/testing/selftests/filesystems/fuse/Makefile
+++ b/tools/testing/selftests/filesystems/fuse/Makefile
@@ -7,6 +7,7 @@ TEST_GEN_PROGS += write_extend_eof_test
 TEST_GEN_PROGS += fuse_acl_cache_test
 TEST_GEN_PROGS += fuse_symlink_cache_test
 TEST_GEN_PROGS += fuse_readdir_cache_test
+TEST_GEN_PROGS += fuse_uring_test
 TEST_GEN_FILES := fuse_mnt
 
 include ../../lib.mk
@@ -32,5 +33,7 @@ $(OUTPUT)/fuse_mnt: LDLIBS += $(VAR_LDLIBS)
 $(OUTPUT)/fuse_acl_cache_test: fuse_common.c fuse_acl_cache_test.c
 $(OUTPUT)/fuse_symlink_cache_test: fuse_common.c fuse_symlink_cache_test.c
 $(OUTPUT)/fuse_readdir_cache_test: fuse_common.c fuse_readdir_cache_test.c
+$(OUTPUT)/fuse_uring_test: fuse_uring_common.c fuse_uring_test.c
+$(OUTPUT)/fuse_uring_test: LDLIBS := -luring -lpthread
 
 EXTRA_CLEAN := fuse_common.o
diff --git a/tools/testing/selftests/filesystems/fuse/fuse_uring_common.c b/tools/testing/selftests/filesystems/fuse/fuse_uring_common.c
new file mode 100644
index 000000000000..cca6f093bdc1
--- /dev/null
+++ b/tools/testing/selftests/filesystems/fuse/fuse_uring_common.c
@@ -0,0 +1,379 @@
+// SPDX-License-Identifier: GPL-2.0
+/* Minimal fuse-over-io-uring server without libfuse */
+
+#include "fuse_uring_common.h"
+
+#include <errno.h>
+#include <fcntl.h>
+#include <signal.h>
+#include <stdio.h>
+#include <stdlib.h>
+#include <string.h>
+#include <unistd.h>
+#include <sys/ioctl.h>
+#include <sys/mount.h>
+#include <sys/stat.h>
+#include <sys/sysinfo.h>
+#include <sys/wait.h>
+
+/*
+ * FUSE_DEFAULT_MAX_PAGES_PER_REQ of the kernel: without FUSE_MAX_PAGES in the
+ * INIT reply it sizes the ring payload, and REGISTER rejects smaller buffers.
+ */
+#define FUSE_URING_MAX_PAGES 32
+
+/* non-empty, so that read() sends a FUSE_READ */
+#define FUSE_URING_FILE_SIZE 4096
+
+/* the one read() of an application process */
+#define FUSE_URING_APP_READ_SIZE 4096
+
+/* entries per fuse queue */
+#define FUSE_URING_RING_ENTRIES 1
+
+static int reply_init(int dev_fd)
+{
+	char buf[FUSE_MIN_READ_BUFFER];
+	struct fuse_in_header *in = (struct fuse_in_header *)buf;
+	struct fuse_init_in *init_in = (struct fuse_init_in *)(in + 1);
+	struct {
+		struct fuse_out_header out;
+		struct fuse_init_out init;
+	} reply = {};
+
+	if (read(dev_fd, buf, sizeof(buf)) < 0)
+		return -errno;
+
+	reply.out.len = sizeof(reply);
+	reply.out.unique = in->unique;
+	reply.init.major = FUSE_KERNEL_VERSION;
+	reply.init.minor = FUSE_KERNEL_MINOR_VERSION;
+	reply.init.max_readahead = init_in->max_readahead;
+	reply.init.flags = FUSE_INIT_EXT;
+	reply.init.flags2 = FUSE_OVER_IO_URING >> 32;
+	reply.init.time_gran = 1;
+
+	if (write(dev_fd, &reply, sizeof(reply)) != sizeof(reply))
+		return -errno;
+	return 0;
+}
+
+int fuse_uring_ring_init(struct io_uring *ring, unsigned int nr_queues,
+			 unsigned int flags)
+{
+	/* one thread and one io_uring serve all fuse queues, one SQE per queue */
+	unsigned int nr_sqes = nr_queues;
+	int ret;
+
+	/* fuse rejects commands without the 80 byte command area of SQE128 */
+	ret = io_uring_queue_init(nr_sqes, ring, IORING_SETUP_SQE128 | flags);
+	if (ret)
+		return ret;
+
+	/* ring mappings in an application child would keep the ring alive */
+	return io_uring_ring_dontfork(ring);
+}
+
+static struct io_uring_sqe *get_cmd_sqe(struct io_uring *ring, int dev_fd,
+					uint32_t cmd_op,
+					struct fuse_uring_cmd_req **cmd_req)
+{
+	struct io_uring_sqe *sqe = io_uring_get_sqe(ring);
+	struct fuse_uring_cmd_req *req;
+
+	if (!sqe)
+		return NULL;
+
+	io_uring_prep_uring_cmd(sqe, cmd_op, dev_fd);
+	req = (struct fuse_uring_cmd_req *)sqe->cmd;
+
+	/* the 80 byte command area of SQE128 is not zeroed */
+	memset(req, 0, sizeof(*req));
+	*cmd_req = req;
+	return sqe;
+}
+
+static int register_ent(struct fuse_uring_server *srv,
+			struct fuse_uring_ent *ent)
+{
+	struct iovec iov[] = {
+		{ &ent->header, sizeof(ent->header) },
+		{ ent->payload, srv->payload_size },
+	};
+	struct fuse_uring_cmd_req *cmd_req;
+	struct io_uring_sqe *sqe;
+	int ret;
+
+	sqe = get_cmd_sqe(&srv->ring, srv->dev_fd, FUSE_IO_URING_CMD_REGISTER,
+			  &cmd_req);
+	if (!sqe)
+		return -EBUSY;
+
+	/* REGISTER copies iov at submission */
+	sqe->addr = (uintptr_t)iov;
+	sqe->len = 2;
+	cmd_req->qid = ent->qid;
+	io_uring_sqe_set_data(sqe, ent);
+
+	ret = io_uring_submit(&srv->ring);
+	return ret == 1 ? 0 : ret;
+}
+
+int fuse_uring_server_start(struct fuse_uring_server *srv)
+{
+	const char *tmpdir = getenv("TMPDIR");
+	char opts[128];
+	struct statx stx;
+	unsigned int ent_idx;
+	pid_t init_pid;
+	int status;
+	int ret;
+
+	memset(srv, 0, sizeof(*srv));
+	srv->payload_size = FUSE_URING_MAX_PAGES * getpagesize();
+
+	srv->nr_queues = get_nprocs_conf();
+	srv->nr_ents = FUSE_URING_RING_ENTRIES;
+
+	srv->dev_fd = open("/dev/fuse", O_RDWR | O_CLOEXEC);
+	if (srv->dev_fd < 0)
+		return -errno;
+
+	/* mount(2) needs a regular file as mount point for rootmode=100000 */
+	if (!tmpdir)
+		tmpdir = "/tmp";
+	snprintf(srv->mnt, sizeof(srv->mnt), "%s/fuse_uring_XXXXXX", tmpdir);
+	ret = mkstemp(srv->mnt);
+	if (ret < 0)
+		return -errno;
+	close(ret);
+
+	/* mount() returns after the FUSE_INIT reply, which a child sends */
+	if (ioctl(srv->dev_fd, FUSE_DEV_IOC_SYNC_INIT))
+		return -errno;
+	init_pid = fork();
+	if (init_pid < 0)
+		return -errno;
+	if (init_pid == 0)
+		_exit(-reply_init(srv->dev_fd));
+
+	snprintf(opts, sizeof(opts),
+		 "fd=%d,rootmode=100000,user_id=0,group_id=0", srv->dev_fd);
+	ret = mount("fuse_uring_test", srv->mnt, "fuse", MS_NOSUID | MS_NODEV,
+		    opts);
+	if (ret) {
+		ret = -errno;
+
+		/* the child waits in read() for a mount that never comes */
+		kill(init_pid, SIGKILL);
+	}
+	waitpid(init_pid, &status, 0);
+	if (ret)
+		return ret;
+	if (!WIFEXITED(status) || WEXITSTATUS(status))
+		return -EPROTO;
+
+	/* stat() would send FUSE_GETATTR, which waits for the ring */
+	if (statx(AT_FDCWD, srv->mnt, AT_STATX_DONT_SYNC, 0, &stx))
+		return -errno;
+
+	/* kernel dev_t encoding, the connection directory name */
+	srv->conn = stx.stx_dev_major << 20 | stx.stx_dev_minor;
+
+	/* DEFER_TASKRUN: request sends run only when the server enters */
+	ret = fuse_uring_ring_init(&srv->ring, srv->nr_queues,
+				   IORING_SETUP_DEFER_TASKRUN |
+				   IORING_SETUP_SINGLE_ISSUER);
+	if (ret)
+		return ret;
+
+	srv->ents = calloc(srv->nr_queues * srv->nr_ents, sizeof(*srv->ents));
+	if (!srv->ents)
+		return -ENOMEM;
+
+	/* requests wait until every queue has an entry */
+	for (ent_idx = 0; ent_idx < srv->nr_queues * srv->nr_ents; ent_idx++) {
+		struct fuse_uring_ent *ent = &srv->ents[ent_idx];
+
+		ent->qid = ent_idx / srv->nr_ents;
+		ent->payload = malloc(srv->payload_size);
+		if (!ent->payload)
+			return -ENOMEM;
+		ret = register_ent(srv, ent);
+		if (ret)
+			return ret;
+	}
+	return 0;
+}
+
+void fuse_uring_server_stop(struct fuse_uring_server *srv)
+{
+	unsigned int ent_idx;
+
+	io_uring_queue_exit(&srv->ring);
+	fuse_uring_abort(srv);
+	umount2(srv->mnt, MNT_DETACH);
+	unlink(srv->mnt);
+	close(srv->dev_fd);
+	for (ent_idx = 0; ent_idx < srv->nr_queues * srv->nr_ents; ent_idx++)
+		free(srv->ents[ent_idx].payload);
+	free(srv->ents);
+}
+
+static int open_conn_file(struct fuse_uring_server *srv, const char *name,
+			  int flags)
+{
+	char path[128];
+
+	snprintf(path, sizeof(path), "/sys/fs/fuse/connections/%u/%s",
+		 srv->conn, name);
+	return open(path, flags);
+}
+
+int fuse_uring_abort(struct fuse_uring_server *srv)
+{
+	int fd = open_conn_file(srv, "abort", O_WRONLY);
+	int ret = 0;
+
+	if (fd < 0)
+		return -errno;
+	if (write(fd, "1", 1) != 1)
+		ret = -errno;
+	close(fd);
+	return ret;
+}
+
+static struct fuse_in_header *fuse_uring_in_header(struct fuse_uring_ent *ent)
+{
+	return (struct fuse_in_header *)ent->header.in_out;
+}
+
+/* Writes the answer to the request of ent into its buffers, returns the commit id */
+static uint64_t fuse_uring_reply(struct fuse_uring_server *srv,
+			  struct fuse_uring_ent *ent)
+{
+	struct fuse_in_header *in = fuse_uring_in_header(ent);
+	struct fuse_out_header *out = (struct fuse_out_header *)ent->header.in_out;
+	char *payload = (char *)ent->payload + ent->header.ring_ent_in_out.offset;
+	uint32_t opcode = in->opcode;
+	uint64_t unique = in->unique;
+	uint32_t payload_sz = 0;
+	int error = 0;
+
+	switch (opcode) {
+	case FUSE_GETATTR: {
+		struct fuse_attr_out attr_out = {};
+
+		attr_out.attr.ino = FUSE_ROOT_ID;
+		attr_out.attr.mode = S_IFREG | 0644;
+		attr_out.attr.nlink = 1;
+		attr_out.attr.size = FUSE_URING_FILE_SIZE;
+		payload_sz = sizeof(attr_out);
+		memcpy(payload, &attr_out, payload_sz);
+		break;
+	}
+	case FUSE_OPEN: {
+		/* direct IO: read() returns the error of its FUSE_READ */
+		struct fuse_open_out open_out = {
+			.fh = 1,
+			.open_flags = FOPEN_DIRECT_IO,
+		};
+
+		payload_sz = sizeof(open_out);
+		memcpy(payload, &open_out, payload_sz);
+		break;
+	}
+	case FUSE_READ:
+	case FUSE_FLUSH:
+	case FUSE_RELEASE:
+		break;
+	default:
+		error = -ENOSYS;
+	}
+
+	ent->header.ring_ent_in_out.payload_sz = payload_sz;
+	out->len = sizeof(*out) + payload_sz;
+	out->error = error;
+	out->unique = unique;
+	return unique;
+}
+
+/* Answers the request of ent and fetches the next one through ring */
+int fuse_uring_commit(struct fuse_uring_server *srv, struct io_uring *ring,
+		      struct fuse_uring_ent *ent)
+{
+	struct fuse_uring_cmd_req *cmd_req;
+	struct io_uring_sqe *sqe;
+
+	sqe = get_cmd_sqe(ring, srv->dev_fd, FUSE_IO_URING_CMD_COMMIT_AND_FETCH,
+			  &cmd_req);
+	if (!sqe)
+		return -EBUSY;
+	cmd_req->qid = ent->qid;
+	cmd_req->commit_id = fuse_uring_reply(srv, ent);
+	io_uring_sqe_set_data(sqe, ent);
+	return io_uring_submit(ring) == 1 ? 0 : -EIO;
+}
+
+/* Answers every request until one with opcode arrives, returns its entry */
+struct fuse_uring_ent *fuse_uring_serve_until(struct fuse_uring_server *srv,
+					      uint32_t opcode)
+{
+	for (;;) {
+		struct fuse_uring_ent *ent;
+		struct io_uring_cqe *cqe;
+		int res;
+
+		if (io_uring_wait_cqe(&srv->ring, &cqe))
+			return NULL;
+		ent = io_uring_cqe_get_data(cqe);
+		res = cqe->res;
+		io_uring_cqe_seen(&srv->ring, cqe);
+		if (res) {
+			fprintf(stderr, "fetch on qid %u failed: %s\n",
+				ent->qid, strerror(-res));
+			return NULL;
+		}
+
+		if (fuse_uring_in_header(ent)->opcode == opcode)
+			return ent;
+
+		if (fuse_uring_commit(srv, &srv->ring, ent))
+			return NULL;
+	}
+}
+
+/* Reports the errno of one read() of path as exit status, 0 on success */
+static void read_file_and_exit(const char *path)
+{
+	char buf[FUSE_URING_APP_READ_SIZE];
+	int fd;
+
+	/* a /dev/fuse or ring fd kept here would keep the connection alive */
+	close_range(3, ~0U, 0);
+
+	fd = open(path, O_RDONLY);
+	if (fd < 0 || read(fd, buf, sizeof(buf)) < 0)
+		_exit(errno);
+	_exit(0);
+}
+
+/* Forks a process that opens path and reads it once, returns its pid */
+pid_t fuse_uring_start_reader(const char *path)
+{
+	pid_t pid = fork();
+
+	if (pid == 0)
+		read_file_and_exit(path);
+	return pid;
+}
+
+/* Waits for the process of fuse_uring_start_reader(), returns its read() errno */
+int fuse_uring_join_reader(pid_t pid)
+{
+	int status;
+
+	if (waitpid(pid, &status, 0) != pid || !WIFEXITED(status))
+		return -1;
+	return WEXITSTATUS(status);
+}
diff --git a/tools/testing/selftests/filesystems/fuse/fuse_uring_common.h b/tools/testing/selftests/filesystems/fuse/fuse_uring_common.h
new file mode 100644
index 000000000000..5c44c318bdec
--- /dev/null
+++ b/tools/testing/selftests/filesystems/fuse/fuse_uring_common.h
@@ -0,0 +1,55 @@
+/* SPDX-License-Identifier: GPL-2.0 */
+
+#ifndef __SELFTEST_FUSE_URING_COMMON_H__
+#define __SELFTEST_FUSE_URING_COMMON_H__
+
+#define _GNU_SOURCE
+#include <limits.h>
+#include <stdint.h>
+#include <sys/types.h>
+#include <liburing.h>
+#include <linux/fuse.h>
+
+struct fuse_uring_ent {
+	struct fuse_uring_req_header header;
+
+	/* per entry payload buffer */
+	void *payload;
+	unsigned int qid;
+};
+
+/* Raw fuse server: the test thread serves all queues through one ring */
+struct fuse_uring_server {
+	char mnt[PATH_MAX];
+
+	/* directory name in /sys/fs/fuse/connections */
+	unsigned int conn;
+	int dev_fd;
+	size_t payload_size;
+	unsigned int nr_queues;
+
+	/* entries per fuse queue */
+	unsigned int nr_ents;
+	struct io_uring ring;
+	struct fuse_uring_ent *ents;
+};
+
+int fuse_uring_ring_init(struct io_uring *ring, unsigned int nr_queues,
+			 unsigned int flags);
+int fuse_uring_server_start(struct fuse_uring_server *srv);
+void fuse_uring_server_stop(struct fuse_uring_server *srv);
+int fuse_uring_abort(struct fuse_uring_server *srv);
+
+struct fuse_uring_ent *fuse_uring_serve_until(struct fuse_uring_server *srv,
+					      uint32_t opcode);
+int fuse_uring_commit(struct fuse_uring_server *srv, struct io_uring *ring,
+		      struct fuse_uring_ent *ent);
+
+/*
+ * Reader: a process, so that a failed test exits, which aborts the
+ * connection and ends the read().
+ */
+pid_t fuse_uring_start_reader(const char *path);
+int fuse_uring_join_reader(pid_t pid);
+
+#endif /* __SELFTEST_FUSE_URING_COMMON_H__ */
diff --git a/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c b/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c
new file mode 100644
index 000000000000..d9f28cad689e
--- /dev/null
+++ b/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c
@@ -0,0 +1,76 @@
+// SPDX-License-Identifier: GPL-2.0
+/* Tests for fuse-over-io-uring fixes, with a raw server in the test process */
+
+#include "fuse_uring_common.h"
+
+#include <errno.h>
+#include <poll.h>
+#include <stdio.h>
+#include <string.h>
+#include <sys/mount.h>
+#include <unistd.h>
+
+#include "kselftest_harness.h"
+
+FIXTURE(fuse_uring) {};
+
+FIXTURE_SETUP(fuse_uring)
+{
+	char enabled = 'N';
+	FILE *file;
+
+	file = fopen("/sys/module/fuse/parameters/enable_uring", "r");
+	if (file) {
+		enabled = fgetc(file);
+		fclose(file);
+	}
+	if (enabled != 'Y')
+		SKIP(return, "fuse module parameter enable_uring is not Y");
+	if (access("/sys/fs/fuse/connections", F_OK))
+		SKIP(return, "fuse control filesystem not mounted");
+
+	/* a failed test leaves no mount behind */
+	ASSERT_EQ(0, unshare(CLONE_NEWNS));
+	ASSERT_EQ(0, mount("", "/", NULL, MS_REC | MS_PRIVATE, NULL));
+}
+
+FIXTURE_TEARDOWN(fuse_uring)
+{
+}
+
+/*
+ * A fuse server with a DEFER_TASKRUN ring gets a request only when it enters
+ * the ring. Until then the request waits in io_uring task work.
+ *
+ * The test application calls read(). The server does not enter its ring, so
+ * the READ waits in task work. The test then aborts the connection and checks
+ * that read() fails with ECONNABORTED.
+ */
+TEST_F(fuse_uring, abort_pending_send)
+{
+	struct fuse_uring_server srv;
+	struct fuse_uring_ent *ent;
+	struct pollfd pfd;
+	pid_t app;
+
+	ASSERT_EQ(0, fuse_uring_server_start(&srv));
+	app = fuse_uring_start_reader(srv.mnt);
+	ASSERT_LT(0, app);
+
+	ent = fuse_uring_serve_until(&srv, FUSE_OPEN);
+	ASSERT_NE(NULL, ent);
+	ASSERT_EQ(0, fuse_uring_commit(&srv, &srv.ring, ent));
+
+	/* the ring fd polls readable once the send task work is queued */
+	pfd.fd = srv.ring.ring_fd;
+	pfd.events = POLLIN;
+	ASSERT_EQ(1, poll(&pfd, 1, -1));
+	ASSERT_EQ(0, io_uring_cq_ready(&srv.ring));
+
+	ASSERT_EQ(0, fuse_uring_abort(&srv));
+	EXPECT_EQ(ECONNABORTED, fuse_uring_join_reader(app));
+
+	fuse_uring_server_stop(&srv);
+}
+
+TEST_HARNESS_MAIN

-- 
2.55.0

