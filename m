From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Sun, 06 Dec 2026 19:15:30 +0100
Subject: [PATCH v2 3/3] btrfs: test a shrinking truncate close to the
 qgroup limit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-btrfs-dio-cow-rewrite-v2-3-0cf467e5a845@proton.me>
References: <20261206-btrfs-dio-cow-rewrite-v2-0-0cf467e5a845@proton.me>
In-Reply-To: <20261206-btrfs-dio-cow-rewrite-v2-0-0cf467e5a845@proton.me>
To: fstests@vger.kernel.org
Cc: linux-btrfs@vger.kernel.org, Zorro Lang <zlang@kernel.org>, 
 Anand Jain <asj@kernel.org>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3551;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=6WQ5G9zBqcA1698a8fT3Y3sNumZnV0jeS28Af2oCuZ0=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzRZfYsPA+WXHwro/fvsf+XS4v/SH38/YO3IaO0/Kmfz
 cqLIsG5HaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZjIyuMM/6OZ95dPvqLVqfN8
 uebC3duvRlYGLhB83P3yYOD6LxMDrZcz/I/YmqNl9EvcVq7iIG+ew7M3k6fsC3V08HNP3+j+Rfb
 wKwYA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a shrinking truncate fails with EDQUOT after the ordered extent of
the dirty block at the new EOF has lowered disk_i_size, file extent
items past the new EOF stay in place. A later write past EOF then makes
btrfs check report "nbytes wrong". The test truncates one file per
qgroup headroom from 0 to 192 KiB, writes past the new EOF, and lets
the fsck at the end check the byte counts.

Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 tests/btrfs/368     | 65 +++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/368.out |  2 ++
 2 files changed, 67 insertions(+)

diff --git a/tests/btrfs/368 b/tests/btrfs/368
new file mode 100755
index 00000000..2356d4f4
--- /dev/null
+++ b/tests/btrfs/368
@@ -0,0 +1,65 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Ernest Borowski.  All Rights Reserved.
+#
+# FS QA Test 368
+#
+# Test that a shrinking truncate close to the qgroup limit keeps the number
+# of bytes used by the file right. The truncate used to fail with EDQUOT
+# after the ordered extent of the dirty block at the new EOF had lowered
+# disk_i_size to the new size, which left the file extent items past the
+# new EOF in place. A later write past EOF then added its length to the
+# inode's byte count without subtracting the extents it replaced, and
+# "btrfs check" reported "nbytes wrong".
+#
+. ./common/preamble
+_begin_fstest auto quick qgroup limit
+
+. ./common/filter
+
+_require_scratch
+_require_qgroup_rescan
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"btrfs: do not enforce qgroup limits on truncate transactions"
+
+_scratch_mkfs >> "$seqres.full" 2>&1 || _fail "mkfs failed"
+_scratch_mount
+blksz=$(_get_block_size "$SCRATCH_MNT")
+$BTRFS_UTIL_PROG quota enable "$SCRATCH_MNT" >> "$seqres.full"
+_qgroup_rescan "$SCRATCH_MNT" >> "$seqres.full"
+
+old_size=$((64 * blksz))
+# Inside a block, so that the truncate writes that block back first.
+new_size=$((24 * blksz + 2160))
+
+# The truncate fails only when the qgroup headroom fits the write of the
+# block at the new EOF but not the truncate's transaction, a window that
+# depends on the node size: try every headroom up to 192 KiB, each on its
+# own file.
+for ((headroom = 0; headroom <= 196608; headroom += 4096)); do
+	f=$SCRATCH_MNT/file.$headroom
+	$XFS_IO_PROG -f -c "pwrite -S 0xcd 0 $old_size" -c fsync "$f" \
+		>> "$seqres.full"
+	sync
+	rfer=$($BTRFS_UTIL_PROG qgroup show --raw "$SCRATCH_MNT" |
+		awk '$1 == "0/5" { print $2 }')
+	$BTRFS_UTIL_PROG qgroup limit $((rfer + headroom)) 0/5 "$SCRATCH_MNT"
+	# Errors are expected here: either step can hit the limit.
+	{
+		$XFS_IO_PROG -c "pwrite -S 0xef $((new_size / blksz * blksz)) $blksz" "$f"
+		$XFS_IO_PROG -c "truncate $new_size" "$f"
+	} >> "$seqres.full" 2>&1
+	echo "headroom $headroom: size $(stat -c %s "$f")" >> "$seqres.full"
+	$BTRFS_UTIL_PROG qgroup limit none 0/5 "$SCRATCH_MNT"
+	# A write past the new EOF, over the old extents if they are still
+	# there.
+	size=$(stat -c %s "$f")
+	$XFS_IO_PROG -c "pwrite -S 0x11 $(((size + blksz - 1) / blksz * blksz)) 1M" \
+		-c fsync "$f" >> "$seqres.full"
+done
+
+# The fsck at the end of the test checks the files' byte counts.
+echo "Silence is golden"
+status=0
+exit
diff --git a/tests/btrfs/368.out b/tests/btrfs/368.out
new file mode 100644
index 00000000..57f74658
--- /dev/null
+++ b/tests/btrfs/368.out
@@ -0,0 +1,2 @@
+QA output created by 368
+Silence is golden

-- 
2.56.1

