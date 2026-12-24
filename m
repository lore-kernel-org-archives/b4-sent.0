From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 21:18:54 +0900
Subject: [PATCH fstests] xfs: test recovery of an exchange of files with
 different sizes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-xfs-exchmaps-recovery-test-v1-1-e1dd86b3a04d@samsung.com>
X-B4-Tracking: v=1; b=H4sIAK0NLWsC/x3MQQqDQAxG4atI1g3UIDO1VyldyPSfmkVVEpER8
 e6ddvnB4x3kMIXTvTnIsKnrPFW0l4bSOExvsL6qSa4SWpGOS3ZGSeNnWJwNad5gO6/wlbs+hBh
 uMfdRqA4WQ9bynz8o+69xep7nF9CRBrd1AAAA
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: "Darrick J. Wong" <djwong@kernel.org>, Kyuwon Cho <kyuwon.cho@skku.edu>, 
 linux-xfs@vger.kernel.org, pdaejun@gmail.com, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798114733; l=3459;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=2uoh2Fh3LiBhxoP0fzkvU+opNyFax3icigGw9a/YUHY=;
 b=MRNqcV6a01+XqLX6R/hxD+s2hyyqhrUFafhTo+DuZuW3FbJH3VKWGxxgIeh5plpOc8bYauOFl
 kKtjk5szVSoCwxxosv/kdF0Cl3tRQthg1aHx449SvwFsbdFqF4/3err
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Log recovery of an exchange of two files of different sizes set a wrong
size on the file that shrank, lost data of the file that grew, or failed
the mount. Stop such an exchange with an error tag after its first
mapping, with either file growing, and check both files after recovery.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
On xfs for-next the mount fails. v7.1-rc5 has none of the three fixes.
There the mount works, but both files have wrong contents. With only
patch 1 of the kernel series [1] the mount still fails, and with only
patch 2 the file that grew loses data. With both patches the test
passes, also with 1k blocks, an external log, and realtime files with 4k
and 64k realtime extents.

[1] https://lore.kernel.org/linux-xfs/20261224-xfs-exchmaps-recovery-sizes-v1-0-6a888d5dd4c2@samsung.com/
---
 tests/xfs/851     | 53 +++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/xfs/851.out |  3 +++
 2 files changed, 56 insertions(+)

diff --git a/tests/xfs/851 b/tests/xfs/851
new file mode 100755
index 0000000..f4baac5
--- /dev/null
+++ b/tests/xfs/851
@@ -0,0 +1,53 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Samsung Electronics Co., Ltd. All Rights Reserved.
+#
+# FS QA Test No. 851
+#
+# Test that log recovery finishes an exchange of two files of different sizes,
+# and that both files have the right size and data afterwards.
+#
+. ./common/preamble
+_begin_fstest auto quick fiexchange log
+
+. ./common/inject
+
+_fixed_by_kernel_commit b71ae66863e4 \
+	"xfs: actually recover intended file sizes in xfs_xmi_item_recover_intent"
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: set the incore file sizes when recovering a mapping exchange"
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: accept exchange intents that start beyond the new EOF"
+
+_require_scratch
+_require_xfs_io_command exchangerange
+_require_xfs_io_error_injection "bmap_finish_one"
+
+_scratch_mkfs >> $seqres.full
+_scratch_mount
+_require_xfs_has_feature "$SCRATCH_MNT" exchange
+
+# File a ends inside its first block. So after the first mapping, the rest of
+# the exchange starts beyond the new EOF of the file that shrinks.
+blksz=$(_get_file_block_size $SCRATCH_MNT)
+_pwrite_byte 0x61 0 100 $SCRATCH_MNT/a >> $seqres.full
+_pwrite_byte 0x62 0 $((8 * blksz)) $SCRATCH_MNT/b >> $seqres.full
+_scratch_sync
+
+# File a grows in the first exchange, file b in the second one.
+for i in 1 2; do
+	old_a=$(md5sum < $SCRATCH_MNT/a)
+	old_b=$(md5sum < $SCRATCH_MNT/b)
+
+	# Stop after the first mapping, so that log recovery does the rest.
+	$XFS_IO_PROG -x -c 'inject bmap_finish_one' \
+		-c "exchangerange $SCRATCH_MNT/b" $SCRATCH_MNT/a
+	_scratch_cycle_mount
+
+	test "$(md5sum < $SCRATCH_MNT/a)" = "$old_b" || \
+		echo "exchange $i: a does not have the data of b"
+	test "$(md5sum < $SCRATCH_MNT/b)" = "$old_a" || \
+		echo "exchange $i: b does not have the data of a"
+done
+
+_exit 0
diff --git a/tests/xfs/851.out b/tests/xfs/851.out
new file mode 100644
index 0000000..ba3aab1
--- /dev/null
+++ b/tests/xfs/851.out
@@ -0,0 +1,3 @@
+QA output created by 851
+exchangerange: Input/output error
+exchangerange: Input/output error

---
base-commit: 51346b3cce8c5a8b60b1ad890fa8773b558d0369
change-id: 20261224-xfs-exchmaps-recovery-test-49667687f972

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

