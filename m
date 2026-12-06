From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Sun, 06 Dec 2026 19:15:29 +0100
Subject: [PATCH v2 2/3] btrfs: test that a reflink starting with a hole
 keeps nbytes right
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-btrfs-dio-cow-rewrite-v2-2-0cf467e5a845@proton.me>
References: <20261206-btrfs-dio-cow-rewrite-v2-0-0cf467e5a845@proton.me>
In-Reply-To: <20261206-btrfs-dio-cow-rewrite-v2-0-0cf467e5a845@proton.me>
To: fstests@vger.kernel.org
Cc: linux-btrfs@vger.kernel.org, Zorro Lang <zlang@kernel.org>, 
 Anand Jain <asj@kernel.org>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3257;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=TnAuYjvhq6tUKjXtocZ8rQuw/z9G+2XHGVB8XPLdmyQ=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzRZfbXeJK/XnALnBqSrcy/J5CtueBa2IvdOxZuFah+/
 ET95qrijlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAEwk4zPDP+P8d3fuiMXyr/ij
 emrGze9pHgVX9+3a97N1EfsD/2+OesZAFbHKOrs3+9ilvF7x4vK+rt3zjgqYGLjdtMw2v1K+SzC
 eBwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A reflink whose source range starts with a hole drops the destination's
extents under that hole in several transactions when there are many.
The bytes dropped in a transaction that inserts no extent stayed in the
destination's byte count, so stat() reported too many blocks and btrfs
check reported "nbytes wrong". The test reflinks such a source over a
file with 8000 small extents and checks the block count before and
after a mount cycle; the fsck at the end checks it too.

Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 tests/btrfs/367     | 58 +++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/367.out |  3 +++
 2 files changed, 61 insertions(+)

diff --git a/tests/btrfs/367 b/tests/btrfs/367
new file mode 100755
index 00000000..39d96091
--- /dev/null
+++ b/tests/btrfs/367
@@ -0,0 +1,58 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Ernest Borowski.  All Rights Reserved.
+#
+# FS QA Test 367
+#
+# Test that a reflink whose source range starts with a hole keeps the number
+# of bytes used by the destination file right when it drops many extents of
+# the destination. The extents under the hole are dropped in several
+# transactions when the block reserve of one runs out, and the bytes dropped
+# in a transaction that inserted no extent used to stay counted, so stat()
+# reported too many blocks and "btrfs check" reported "nbytes wrong".
+#
+. ./common/preamble
+_begin_fstest auto quick clone
+
+. ./common/filter
+. ./common/reflink
+
+_require_scratch_reflink
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"btrfs: update nbytes for every round of btrfs_replace_file_extents()"
+
+# Enough file extent items to fill several dozen leaves, so that dropping
+# them takes more than one transaction.
+nr_extents=8000
+
+_scratch_mkfs >> "$seqres.full" 2>&1 || _fail "mkfs failed"
+_scratch_mount
+blksz=$(_get_block_size "$SCRATCH_MNT")
+_require_fs_space "$SCRATCH_MNT" $((nr_extents * 2 * blksz / 1024 + 1024))
+len=$((nr_extents * 2 * blksz))
+
+# The destination has nr_extents separate extents: every other block is
+# written.
+cmds=()
+for ((i = 0; i < nr_extents * 2; i += 2)); do
+	cmds+=(-c "pwrite -S 0xcd -b $blksz $((i * blksz)) $blksz")
+done
+{
+	$XFS_IO_PROG -f "${cmds[@]}" -c fsync "$SCRATCH_MNT/dst"
+	# The source is a hole over the destination's extents, then one block.
+	$XFS_IO_PROG -f -c "pwrite -S 0xab -b $blksz $len $blksz" -c fsync \
+		"$SCRATCH_MNT/src"
+	$XFS_IO_PROG -c "reflink $SCRATCH_MNT/src 0 0 $((len + blksz))" \
+		"$SCRATCH_MNT/dst"
+} >> "$seqres.full"
+
+# The destination now has only the cloned block.
+echo "blocks after reflink: $(($(stat -c %b "$SCRATCH_MNT/dst") * 512 / blksz))"
+_scratch_unmount
+_scratch_mount
+echo "blocks after mount cycle: $(($(stat -c %b "$SCRATCH_MNT/dst") * 512 / blksz))"
+
+# The fsck at the end of the test checks the inode's byte count too.
+status=0
+exit
diff --git a/tests/btrfs/367.out b/tests/btrfs/367.out
new file mode 100644
index 00000000..90847750
--- /dev/null
+++ b/tests/btrfs/367.out
@@ -0,0 +1,3 @@
+QA output created by 367
+blocks after reflink: 1
+blocks after mount cycle: 1

-- 
2.56.1

