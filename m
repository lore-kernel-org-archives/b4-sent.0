From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 08:27:29 +0900
Subject: [PATCH fstests] xfs: test log recovery of freed realtime inodes
 with large hints
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-free-inode-hint-test-v1-1-db505bb98ad5@samsung.com>
X-B4-Tracking: v=1; b=H4sIAGCqLWsC/x2MQQqDQBAEvyJzzkAckzXkK8GDuD1xLqvsLEEQ/
 +7GYzXVtZMjG5zezU4ZP3NbUoX21tA0j+kLtliZ5C6hFXnyps6aUfe0RPBsqXCBF0an8dVJCA/
 pqd7XDLXtSn9I/e84DcdxAulLVUNzAAAA
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: linux-xfs@vger.kernel.org, "Darrick J. Wong" <djwong@kernel.org>, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798154848; l=3046;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=4Zv+j46XBlVBNYW3FFcpuepEW22xdbF44NToGyAZNKo=;
 b=xzxHC6w/9VnrSLvVFo4bUCGh1kxlVSA0UKJ1SsW+ToB3nkRDGlcoBYGG1XZkms7dthREAIB3q
 y+N/7TiY7v0D4s7oyEzQGk3RX9q4mcp+9/k89lplw7l6qEdz8LsvWJE
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Freeing a realtime inode clears the realtime flag but leaves the extent
size hint. If the hint is larger than half an AG, log recovery rejects
the freed inode and the mount fails. Check this for extsize and, with
realtime reflink, for cowextsize.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Fails without the kernel fix and passes with it (xfsprogs 7.1.1).
xfs_repair rejects the same freed inode until libxfs gets the fix, so
the test reuses the inodes before the final check.
---
 tests/xfs/845     | 55 +++++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/xfs/845.out |  2 ++
 2 files changed, 57 insertions(+)

diff --git a/tests/xfs/845 b/tests/xfs/845
new file mode 100755
index 0000000..cf33778
--- /dev/null
+++ b/tests/xfs/845
@@ -0,0 +1,55 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Samsung Electronics Co., Ltd. All Rights Reserved.
+#
+# FS QA Test No. 845
+#
+# Check that log recovery accepts a freed inode that was a realtime file with an
+# extent size hint larger than half an AG. Freeing an inode clears the realtime
+# flag, but the hint stays in the inode.
+#
+. ./common/preamble
+_begin_fstest auto quick realtime shutdown log
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: fix extent size hint checks for freed realtime inodes"
+
+_require_realtime
+_require_scratch
+_require_scratch_shutdown
+_require_xfs_io_command "extsize"
+_require_xfs_io_command "cowextsize"
+_require_xfs_spaceman_command "prealloc"
+
+# Keep the AGs small. A hint is limited to 2^21 - 1 blocks and 4 GiB.
+_scratch_mkfs_sized $((1024 * 1024 * 1024)) >> $seqres.full
+_scratch_mount
+
+# Just over half an AG, rounded up to the rt extent size
+agblocks=$(_xfs_statfs_field $SCRATCH_MNT geom.agblocks)
+rextsize=$(_xfs_statfs_field $SCRATCH_MNT geom.rtextsize)
+blocks=$(( (agblocks / 2 + rextsize) / rextsize * rextsize ))
+bytes=$((blocks * $(_get_block_size $SCRATCH_MNT)))
+
+$XFS_IO_PROG -R -f -c "extsize $bytes" $SCRATCH_MNT/a
+if _xfs_has_feature $SCRATCH_MNT reflink; then
+	$XFS_IO_PROG -R -f -c "cowextsize $bytes" $SCRATCH_MNT/b
+else
+	echo "no reflink, skip cowextsize" >> $seqres.full
+fi
+
+# Free the inodes. prealloc -s also waits for background inactivation.
+rm -f $SCRATCH_MNT/a $SCRATCH_MNT/b
+$XFS_SPACEMAN_PROG -c 'prealloc -s' $SCRATCH_MNT
+
+_scratch_shutdown -f
+_scratch_cycle_mount
+
+# xfs_repair has the same check. Reuse the inodes, so that this test only
+# depends on the kernel.
+touch $SCRATCH_MNT/a $SCRATCH_MNT/b
+_scratch_unmount
+
+echo "Silence is golden"
+# success, all done
+_exit 0
diff --git a/tests/xfs/845.out b/tests/xfs/845.out
new file mode 100644
index 0000000..5e81781
--- /dev/null
+++ b/tests/xfs/845.out
@@ -0,0 +1,2 @@
+QA output created by 845
+Silence is golden

---
base-commit: 51346b3cce8c5a8b60b1ad890fa8773b558d0369
change-id: 20261225-xfs-free-inode-hint-test-e3fd83266427

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

