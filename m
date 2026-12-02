From: Karthick Kumaran <karthickkumaran.asv@gmail.com>
Date: Tue, 01 Dec 2026 17:18:38 -0800
Subject: [PATCH fstests] btrfs: test lost inode flag updates between
 writeback and fileattr_set
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-btrfs-nocompress-race-v1-1-347927b91ad0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MwQrCMBAFf6Xs2YUmpaX4K+Ihbl/qHkxkN4hQ+
 u8Gj8Mwc5DDFE7X4SDDR11r6RAuA8kzlR2sW2eKY1xCHAM/mmXnUqW+3gZ3tiTgaUsrJsGyzkK
 97Srr9/+9UfYGb0738/wBCCyLtnAAAAA=
X-Change-ID: 20261201-btrfs-nocompress-race-3da8e3ce685c
To: fstests@vger.kernel.org
Cc: Karthick Kumaran <karthickkumaran.asv@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796174328; l=7968;
 i=karthickkumaran.asv@gmail.com; s=20261201; h=from:subject:message-id;
 bh=EF68WtTVf0rMaEDE5IRm0EqciH5xVhYgfeXZnwekZZg=;
 b=KBvamTaq5GVOFEZ6yqTwHADImsUER2b58DVA5aMNHw6kjpUlIkcmlo9Fd6a7UbP7agQ/ETK+A
 1CXTSk6REs6BnH01Z/YfOjWiXAuLqt3I7N3feQ92e+4MFckqtd/wHYj
X-Developer-Key: i=karthickkumaran.asv@gmail.com; a=ed25519;
 pk=HwK16Nrj8POCgNqn86RsHS7oXoo+y5CTJNTtHf95UBQ=
X-Endpoint-Received: by B4 Relay for karthickkumaran.asv@gmail.com/20261201 with auth_id=1715
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Race FS_IOC_FSSETXATTR (toggling FS_XFLAG_NODUMP) against compressed
writeback of data that passes the btrfs compression heuristic but does
not compress, so writeback marks the inode NOCOMPRESS from a worker.

Before the kernel fix, btrfs_fileattr_set() wrote back a stale copy of
the inode flags and the NOCOMPRESS bit was lost in about 20% of the
iterations on a 4 CPU VM.  The test checks that the file ends up with
FS_NOCOMP_FL set and with the NODUMP value last set by the ioctl.

Signed-off-by: Karthick Kumaran <karthickkumaran.asv@gmail.com>
---
 .gitignore                  |   1 +
 src/Makefile                |   2 +-
 src/btrfs_nocompress_race.c | 135 ++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/365             |  34 +++++++++++
 tests/btrfs/365.out         |   2 +
 5 files changed, 173 insertions(+), 1 deletion(-)

diff --git a/.gitignore b/.gitignore
index cdcfa06e1119..1dd67d1f9204 100644
--- a/.gitignore
+++ b/.gitignore
@@ -219,6 +219,7 @@ tags
 /src/truncate
 /src/t_btrfs_received_uuid_ioctl
 /src/btrfs_ioctl
+/src/btrfs_nocompress_race
 /src/dio-read-into-mmap
 
 # Symlinked files
diff --git a/src/Makefile b/src/Makefile
index a1fc38d88b8a..cb2356933137 100644
--- a/src/Makefile
+++ b/src/Makefile
@@ -37,7 +37,7 @@ LINUX_TARGETS = dirstress fill fill2 getpagesize holes lstat64 \
 	fscrypt-crypt-util bulkstat_null_ocount splice-test chprojid_fail \
 	detached_mounts_propagation ext4_resize t_readdir_3 splice2pipe \
 	uuid_ioctl t_snapshot_deleted_subvolume fiemap-fault min_dio_alignment \
-	rw_hint btrfs_ioctl refluxfs xfs-exchange-to-eof \
+	rw_hint btrfs_ioctl refluxfs xfs-exchange-to-eof btrfs_nocompress_race \
 	xfs-exchange-to-dirty-eof xfs-swapext-reflink
 
 EXTRA_EXECS = dmerror fill2attr fill2fs fill2fs_check scaleread.sh \
diff --git a/src/btrfs_nocompress_race.c b/src/btrfs_nocompress_race.c
new file mode 100644
index 000000000000..7307b278ce62
--- /dev/null
+++ b/src/btrfs_nocompress_race.c
@@ -0,0 +1,135 @@
+// SPDX-License-Identifier: GPL-2.0
+/*
+ * Copyright (c) 2026 Karthick Kumaran
+ *
+ * Race FS_IOC_FSSETXATTR against compressed writeback that marks the inode
+ * NOCOMPRESS, and check that neither update of the inode flags is lost.
+ *
+ * usage: btrfs_nocompress_race <dir> [iterations] [file_kb]
+ * exit: 0 no lost update, 1 lost update detected, 2 setup error
+ */
+#include <errno.h>
+#include <fcntl.h>
+#include <linux/fs.h>
+#include <pthread.h>
+#include <stdatomic.h>
+#include <stdio.h>
+#include <stdlib.h>
+#include <string.h>
+#include <sys/ioctl.h>
+#include <unistd.h>
+
+/*
+ * Random data alone is rejected by btrfs_compress_heuristic() and never
+ * reaches mark_incompressible.  The heuristic samples 16 bytes every 256
+ * bytes of each 128K chunk and says "compress" if the second half of the
+ * sample equals the first half.  So copy each sampled 16-byte block of the
+ * first 64K into the matching position of the second 64K: the heuristic
+ * passes, but zstd can save only ~3K per 128K (less than one 4K block),
+ * so compress_file_range() takes the mark_incompressible path.
+ */
+#define CHUNK (128 * 1024)
+static void make_heuristic_bait(char *buf, size_t size)
+{
+	for (size_t c = 0; c + CHUNK <= size; c += CHUNK)
+		for (size_t off = 0; off < CHUNK / 2; off += 256)
+			memcpy(buf + c + CHUNK / 2 + off, buf + c + off, 16);
+}
+
+static atomic_int stop;
+static int cur_fd;
+static int last_nodump;		/* last NODUMP value successfully set */
+static unsigned long toggles;
+
+static void *attr_thread(void *arg)
+{
+	(void)arg;
+	while (!atomic_load(&stop)) {
+		struct fsxattr fa;
+
+		if (ioctl(cur_fd, FS_IOC_FSGETXATTR, &fa)) {
+			perror("FSGETXATTR");
+			exit(2);
+		}
+		fa.fsx_xflags ^= FS_XFLAG_NODUMP;
+		if (ioctl(cur_fd, FS_IOC_FSSETXATTR, &fa)) {
+			perror("FSSETXATTR");
+			exit(2);
+		}
+		last_nodump = !!(fa.fsx_xflags & FS_XFLAG_NODUMP);
+		toggles++;
+	}
+	return NULL;
+}
+
+int main(int argc, char **argv)
+{
+	if (argc < 2) {
+		fprintf(stderr, "usage: %s <dir> [iterations] [file_kb]\n", argv[0]);
+		return 2;
+	}
+	const char *dir = argv[1];
+	int iters = argc > 2 ? atoi(argv[2]) : 1000;
+	size_t size = (argc > 3 ? atoi(argv[3]) : 256) * 1024UL;
+	char *buf = malloc(size), path[4096];
+	int lost_nocomp = 0, lost_user = 0;
+
+	int ur = open("/dev/urandom", O_RDONLY);
+
+	if (ur < 0 || read(ur, buf, size) != (ssize_t)size) {
+		perror("urandom");
+		return 2;
+	}
+	close(ur);
+	make_heuristic_bait(buf, size);
+
+	for (int i = 0; i < iters; i++) {
+		pthread_t t;
+		unsigned int flags;
+
+		snprintf(path, sizeof(path), "%s/f%06d", dir, i);
+		cur_fd = open(path, O_CREAT | O_TRUNC | O_RDWR, 0644);
+		if (cur_fd < 0) {
+			perror(path);
+			return 2;
+		}
+		/* different data per file (not a sampled byte) */
+		memcpy(buf + 32, &i, sizeof(i));
+		if (pwrite(cur_fd, buf, size, 0) != (ssize_t)size) {
+			perror("pwrite");
+			return 2;
+		}
+
+		last_nodump = 0;
+		atomic_store(&stop, 0);
+		pthread_create(&t, NULL, attr_thread, NULL);
+		/* compress + mark NOCOMPRESS */
+		if (fsync(cur_fd)) {
+			perror("fsync");
+			return 2;
+		}
+		atomic_store(&stop, 1);
+		pthread_join(t, NULL);
+
+		if (ioctl(cur_fd, FS_IOC_GETFLAGS, &flags)) {
+			perror("GETFLAGS");
+			return 2;
+		}
+		if (!(flags & FS_NOCOMP_FL)) {
+			if (lost_nocomp++ < 5)
+				printf("iter %d: NOCOMPRESS lost (flags=0x%x)  <- ioctl overwrote writeback's update\n",
+				       i, flags);
+		}
+		if (!!(flags & FS_NODUMP_FL) != last_nodump) {
+			if (lost_user++ < 5)
+				printf("iter %d: NODUMP=%d but user last set %d  <- writeback overwrote the ioctl's update\n",
+				       i, !!(flags & FS_NODUMP_FL), last_nodump);
+		}
+		close(cur_fd);
+		unlink(path);
+	}
+	printf("nocomp_race: iterations=%d ioctl_toggles=%lu lost_NOCOMPRESS=%d lost_user_update=%d => %s\n",
+	       iters, toggles, lost_nocomp, lost_user,
+	       (lost_nocomp || lost_user) ? "RACE REPRODUCED" : "no lost updates");
+	return (lost_nocomp || lost_user) ? 1 : 0;
+}
diff --git a/tests/btrfs/365 b/tests/btrfs/365
new file mode 100755
index 000000000000..ec3d48e9abe8
--- /dev/null
+++ b/tests/btrfs/365
@@ -0,0 +1,34 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Karthick Kumaran
+#
+# FS QA Test No. 365
+#
+# Race an inode attribute change (FS_IOC_FSSETXATTR toggling NODUMP) against
+# compressed writeback of data that passes the compression heuristic but does
+# not compress.  Writeback marks such inodes NOCOMPRESS from a worker thread,
+# without the inode lock, while btrfs_fileattr_set() used to write back a stale
+# copy of the inode flags, so one of the two updates could be lost.
+#
+. ./common/preamble
+_begin_fstest auto compress attr
+
+_require_scratch
+_require_test_program "btrfs_nocompress_race"
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"btrfs: fix lost inode flag updates between writeback and fileattr_set"
+
+_scratch_mkfs >> $seqres.full 2>&1
+# Plain "compress" (not compress-force), so failed compression sets NOCOMPRESS.
+_scratch_mount -o compress
+
+iterations=$((500 * TIME_FACTOR))
+$here/src/btrfs_nocompress_race $SCRATCH_MNT $iterations 256 >> $seqres.full 2>&1
+ret=$?
+[ $ret -eq 1 ] && echo "lost inode flag update detected, see $seqres.full"
+[ $ret -eq 2 ] && _fail "test helper setup error, see $seqres.full"
+
+echo "Silence is golden"
+status=0
+exit
diff --git a/tests/btrfs/365.out b/tests/btrfs/365.out
new file mode 100644
index 000000000000..70cc2c64d767
--- /dev/null
+++ b/tests/btrfs/365.out
@@ -0,0 +1,2 @@
+QA output created by 365
+Silence is golden

---
base-commit: 71641219a506ac62bfa231592394265ca812670e
change-id: 20261201-btrfs-nocompress-race-3da8e3ce685c

Best regards,
-- 
Karthick Kumaran <karthickkumaran.asv@gmail.com>

