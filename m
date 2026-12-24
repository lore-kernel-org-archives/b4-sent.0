From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 12:41:33 +0900
Subject: [PATCH] generic: test fsync after a freeze and thaw
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-fsync-after-thaw-v1-1-9453be44347b@samsung.com>
X-B4-Tracking: v=1; b=H4sIAG2ULGsC/x3MTQqAIBBA4avIrBtIy4iuEi3ExpqNhUo/iHdPW
 n6L9zJECkwRJpEh0MWRD18hGwF2N34j5LUaVKsGqVSPLr7eonGJAqbd3Gi17Vs3at2NEmp2BnL
 8/Mt5KeUDkOUJFWIAAAA=
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: linux-ext4@vger.kernel.org, Jan Kara <jack@suse.cz>, 
 Zhang Yi <yi.zhang@huawei.com>, pdaejun@gmail.com, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798083693; l=3040;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=XRBxI440urbL92kQ2EB6U2805WjseaLT6lh9THtn8Lw=;
 b=imC6qLTZe5ToPCZn61H1/F2OriDeMgAMPsrLp5rVkOFGm+KsiJu1Y1VrufFni+7WBiCyTTnJr
 rBC0VAHt4e5Dg3kIoAOG/13vGWHBGuo1UNJGSUSKCHemc1uJ6cIKMro
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Freezing ext4 empties the journal. With -O fast_commit, data fsynced
right after the thaw was then lost in a crash, because recovery ignored
the fast commit. Commit 543341eba8f4 ("jbd2: don't start a fast commit
while the journal is marked empty") fixed it.

Check that data fsynced right after a thaw survives a shutdown.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
The test fails on ext4 with -O fast_commit without the fix and passes
with it. It also passes on ext4 without fast_commit, xfs, btrfs and
f2fs.
---
 tests/generic/821     | 54 +++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/generic/821.out |  4 ++++
 2 files changed, 58 insertions(+)

diff --git a/tests/generic/821 b/tests/generic/821
new file mode 100755
index 0000000..e110780
--- /dev/null
+++ b/tests/generic/821
@@ -0,0 +1,54 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Samsung Electronics Co., Ltd. All Rights Reserved.
+#
+# FS QA Test No. 821
+#
+# Freezing a file system writes everything back, and the journal may be
+# emptied on the way. Check that data written and fsynced right after the
+# thaw is still there after a shutdown. ext4 with fast commits lost it, as a
+# fast commit right after a journal flush was not replayed. The ext4 bug needs
+# -O fast_commit in MKFS_OPTIONS.
+#
+. ./common/preamble
+_begin_fstest auto quick freeze shutdown log
+
+# Override the default cleanup function.
+_cleanup()
+{
+	cd /
+	xfs_freeze -u $SCRATCH_MNT 2>/dev/null
+	rm -r -f $tmp.*
+}
+
+. ./common/filter
+
+_fixed_by_fs_commit ext4 543341eba8f4 \
+	"jbd2: don't start a fast commit while the journal is marked empty"
+
+_require_scratch
+_require_freeze
+_require_xfs_io_shutdown
+
+_scratch_mkfs >> $seqres.full 2>&1
+_require_metadata_journaling $SCRATCH_DEV
+_scratch_mount
+
+# Create the file before the freeze. ext4 refuses fast commits until a full
+# journal commit has been done since the mount, and this gives the freeze
+# something to commit.
+echo old > $SCRATCH_MNT/a
+
+xfs_freeze -f $SCRATCH_MNT || _fail "failed to freeze"
+xfs_freeze -u $SCRATCH_MNT || _fail "failed to thaw"
+
+# Shut down in the same process, to leave little time for a full journal commit,
+# which would hide the loss.
+$XFS_IO_PROG -x -c "pwrite -S 0xab 0 64k" -c "fsync" -c "shutdown" \
+	$SCRATCH_MNT/a | _filter_xfs_io
+_scratch_cycle_mount
+
+md5sum $SCRATCH_MNT/a | _filter_scratch
+
+# success, all done
+_exit 0
diff --git a/tests/generic/821.out b/tests/generic/821.out
new file mode 100644
index 0000000..49e9dbc
--- /dev/null
+++ b/tests/generic/821.out
@@ -0,0 +1,4 @@
+QA output created by 821
+wrote 65536/65536 bytes at offset 0
+XXX Bytes, X ops; XX:XX:XX.X (XXX YYY/sec and XXX ops/sec)
+b6936734ef093dabc4e17f0c29fa4718  SCRATCH_MNT/a

---
base-commit: 51346b3cce8c5a8b60b1ad890fa8773b558d0369
change-id: 20261224-fsync-after-thaw-c5c40f855381

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

