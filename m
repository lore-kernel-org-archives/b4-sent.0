From: David Crawshaw <david@exe.dev>
Date: Thu, 10 Dec 2026 06:21:12 +0000
Subject: [PATCH v2 3/3] selftests/fuse: test a multi-page write extending
 the file beside writeback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-fuse-wt-eof-v2-3-9d4e15c43dae@exe.dev>
References: <20261210-b4-fuse-wt-eof-v2-0-9d4e15c43dae@exe.dev>
In-Reply-To: <20261210-b4-fuse-wt-eof-v2-0-9d4e15c43dae@exe.dev>
To: Miklos Szeredi <miklos@szeredi.hu>, 
 "Darrick J. Wong" <djwong@kernel.org>, 
 Christian Brauner <brauner@kernel.org>, 
 Joanne Koong <joannelkoong@gmail.com>, Shuah Khan <shuah@kernel.org>
Cc: fuse-devel@lists.linux.dev, linux-kselftest@vger.kernel.org, 
 linux-fsdevel@vger.kernel.org, regressions@lists.linux.dev, 
 Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>, 
 David Crawshaw <david@exe.dev>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796883676; l=5092;
 i=david@exe.dev; s=20261127; h=from:subject:message-id;
 bh=idnkL3bjpijJKKPo/3QT1GYuXdEiP/mBWGWivSeDnzI=;
 b=nchq20CYBVKQ8VU1DgftF+SD+PxZYd7QObYIyJsXLdUba+uP7bgIy0M+lwWieD5bkCYtRu8ps
 KF0r1Jju9BiAwvKzR2ldqpA3qoHoxfuzHHtWok4Gg27n7tZKwwAl4rS
X-Developer-Key: i=david@exe.dev; a=ed25519;
 pk=eQfKiR9S2peqiHuuNGCAaWlxwP+RerhKT2wVxakCrjQ=
X-Endpoint-Received: by B4 Relay for david@exe.dev/20261127 with auth_id=1661
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Have the test server answer FUSE_INIT with FUSE_BIG_WRITES, as libfuse
and most servers do, so that a write spanning several pages is sent as
one FUSE_WRITE, and add a case that hammers such a write: both pages of
a two-page range are dirtied through a shared mapping and written back
with sync_file_range() in one thread, while another thread writes the
range in a way that extends the file inside its second page and
truncates it back.

This is the shape that deadlocked an earlier version of the fix.
The server data is checked afterwards, so the case also covers a
multi-page write being split around the EOF page.

The case is based on the reproducer Eric Yun Lin Chiang described.

Suggested-by: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
Link: https://lore.kernel.org/all/20261210033339.501928-1-ericyunlinchiang@gmail.com/
Signed-off-by: David Crawshaw <david@exe.dev>
---
 .../filesystems/fuse/write_extend_eof_test.c       | 106 ++++++++++++++++++++-
 1 file changed, 105 insertions(+), 1 deletion(-)

diff --git a/tools/testing/selftests/filesystems/fuse/write_extend_eof_test.c b/tools/testing/selftests/filesystems/fuse/write_extend_eof_test.c
index cdefe459359..fbc5b773dd3 100644
--- a/tools/testing/selftests/filesystems/fuse/write_extend_eof_test.c
+++ b/tools/testing/selftests/filesystems/fuse/write_extend_eof_test.c
@@ -19,6 +19,7 @@
 #include <fcntl.h>
 #include <linux/falloc.h>
 #include <pthread.h>
+#include <signal.h>
 #include <stdint.h>
 #include <string.h>
 #include <unistd.h>
@@ -27,6 +28,7 @@
 #include <sys/stat.h>
 #include <sys/syscall.h>
 #include <sys/uio.h>
+#include <sys/wait.h>
 #include <linux/fuse.h>
 
 #include "../../kselftest_harness.h"
@@ -121,7 +123,7 @@ static void *server_thread(void *arg)
 			out.max_write = MAX_WRITE;
 			out.max_background = 16;
 			out.congestion_threshold = 12;
-			out.flags = FUSE_MAX_PAGES;
+			out.flags = FUSE_MAX_PAGES | FUSE_BIG_WRITES;
 			out.max_pages = MAX_WRITE / sysconf(_SC_PAGESIZE);
 			reply(s->fd, ih->unique, 0, &out, sizeof(out));
 			break;
@@ -543,4 +545,106 @@ TEST_F(fuse, extend_beside_writeback)
 	ASSERT_EQ(0, memcmp(self->srv->file[0].data + wr, "data", 4));
 }
 
+struct hammer_args {
+	int fd;
+	char *map;		/* the page before the EOF page, and the EOF page */
+	long page;
+	off_t base;		/* start of the page before the EOF page */
+	int stop;
+};
+
+static void *hammer_writeback(void *arg)
+{
+	struct hammer_args *a = arg;
+
+	while (!__atomic_load_n(&a->stop, __ATOMIC_SEQ_CST)) {
+		a->map[0] = 1;
+		a->map[a->page] = 1;
+		sync_file_range(a->fd, a->base, 2 * a->page,
+				SYNC_FILE_RANGE_WRITE);
+	}
+	return NULL;
+}
+
+/*
+ * A multi-page write that extends the file inside the EOF page, beside
+ * writeback of both pages, must not deadlock: the write may keep the EOF
+ * page locked over the request while writeback holds the preceding page
+ * under writeback and waits for the EOF page's lock.
+ */
+TEST_F(fuse, extend_beside_writeback_multipage)
+{
+	struct hammer_args a;
+	off_t base, eof, len;
+	char *buf;
+	pid_t pid;
+	int status, i;
+
+	pollute_eof_tail(_metadata, self);
+	eof = self->eof;
+	base = (eof & ~(self->page - 1)) - self->page;
+	len = self->page + self->page / 4;	/* ends in the EOF page */
+	ASSERT_LT(eof, base + 100 + len);
+	ASSERT_LT(base + 100 + len, base + 2 * self->page);
+
+	buf = malloc(len);
+	ASSERT_NE(NULL, buf);
+	memset(buf, 'B', len);
+
+	a.fd = self->fd;
+	a.page = self->page;
+	a.base = base;
+	a.stop = 0;
+	a.map = mmap(NULL, 2 * self->page, PROT_READ | PROT_WRITE, MAP_SHARED,
+		     self->fd, base);
+	ASSERT_NE(MAP_FAILED, a.map);
+
+	/*
+	 * In a child, so that a deadlock (tasks stuck in D state) leaves
+	 * the child behind and fails this test instead of hanging it.
+	 */
+	pid = fork();
+	ASSERT_GE(pid, 0);
+	if (pid == 0) {
+		pthread_t t;
+
+		if (pthread_create(&t, NULL, hammer_writeback, &a))
+			_exit(2);
+		for (i = 0; i < 4000; i++) {
+			a.map[1] = 2;
+			a.map[a.page + 1] = 2;
+			if (pwrite(a.fd, buf, len, base + 100) != len)
+				_exit(3);
+			if (ftruncate(a.fd, eof))
+				_exit(4);
+		}
+		__atomic_store_n(&a.stop, 1, __ATOMIC_SEQ_CST);
+		pthread_join(t, NULL);
+		_exit(0);
+	}
+
+	for (i = 0; i < 3000; i++) {	/* 30 s */
+		if (waitpid(pid, &status, WNOHANG) == pid)
+			break;
+		usleep(10 * 1000);
+	}
+	munmap(a.map, 2 * self->page);
+	free(buf);
+	if (i == 3000) {
+		kill(pid, SIGKILL);
+		ASSERT_TRUE(0) TH_LOG("write beside writeback did not finish in 30 s (deadlock?)");
+	}
+	ASSERT_EQ(1, WIFEXITED(status));
+	ASSERT_EQ(0, WEXITSTATUS(status));
+
+	/* The last write's data, but for the two bytes the stores race on. */
+	ASSERT_EQ(0, fsync(self->fd));
+	ASSERT_EQ(eof, self->srv->file[0].size);
+	for (i = base + 100; i < eof; i++) {
+		if (i == base + self->page || i == base + self->page + 1)
+			continue;
+		ASSERT_EQ('B', self->srv->file[0].data[i]) TH_LOG("at %d", i);
+	}
+}
+
 TEST_HARNESS_MAIN

-- 
2.43.0

