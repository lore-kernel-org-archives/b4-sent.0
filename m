From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 09:47:22 +0100
Subject: [PATCH v6 2/4] generic: test that a reflink starting with a hole
 keeps the block count
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-btrfs-dio-cow-rewrite-v6-2-00f4ae09f255@proton.me>
References: <20261221-btrfs-dio-cow-rewrite-v6-0-00f4ae09f255@proton.me>
In-Reply-To: <20261221-btrfs-dio-cow-rewrite-v6-0-00f4ae09f255@proton.me>
To: fstests@vger.kernel.org
Cc: linux-btrfs@vger.kernel.org, Zorro Lang <zlang@kernel.org>, 
 Anand Jain <asj@kernel.org>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4210;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=go9H2IK+5YH7P8/PoTDn3AwJIapQIIojpwYKhOGmIgw=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN5zN5uZf1hCfNdFg2tdB25zThr+sqV3tmqelu1N62t
 iI57N3njlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAExEaRnDP4WZirf8l5xO4zro
 wPdu08NncRmC5klbzNXY+15+/h2wUYqR4ZpaNXPyquKJH93mrrBqWu7b4d9/5Z7ayctBpx81iWm
 bswMA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A reflink whose source range starts with a hole drops the destination's
extents under that hole. Btrfs drops them in several transactions when
there are many, and the bytes dropped in a transaction that inserted no
extent stayed in the destination's byte count, so stat() reported too
many blocks and btrfs check reported "nbytes wrong".

The test punches out every other block of a preallocated range, which
leaves 32768 extents, enough to fill about 40 leaves on btrfs even with
64K nodes. It then reflinks a source that is a hole except for its last
block over it, and checks the block count before and after a mount
cycle; the fsck at the end checks it too. Nothing in it is specific to
btrfs. On btrfs the bug needs the no-holes feature, which mkfs.btrfs
enables by default since btrfs-progs 5.15.

This exercises a bug fixed by the following kernel patch:

  btrfs: update nbytes for every round of btrfs_replace_file_extents()

Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 tests/generic/819     | 62 +++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/generic/819.out |  3 +++
 2 files changed, 65 insertions(+)

diff --git a/tests/generic/819 b/tests/generic/819
new file mode 100755
index 00000000..15eeb77a
--- /dev/null
+++ b/tests/generic/819
@@ -0,0 +1,62 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Ernest Borowski.  All Rights Reserved.
+#
+# FS QA Test 819
+#
+# Test that a reflink whose source range starts with a hole keeps the number
+# of blocks used by the destination file right when it drops many extents of
+# the destination. Btrfs drops the extents under the hole in several
+# transactions when the block reserve of one runs out, and the bytes dropped
+# in a transaction that inserted no extent used to stay counted, so stat()
+# reported too many blocks and "btrfs check" reported "nbytes wrong".
+#
+. ./common/preamble
+_begin_fstest auto quick clone punch prealloc
+
+. ./common/reflink
+
+_require_scratch_reflink
+_require_xfs_io_command "falloc"
+_require_xfs_io_command "fpunch"
+_require_test_program "punch-alternating"
+
+_fixed_by_fs_commit btrfs xxxxxxxxxxxx \
+	"btrfs: update nbytes for every round of btrfs_replace_file_extents()"
+
+# Enough file extent items to fill several dozen leaves even with 64K nodes
+# on btrfs, so that dropping them takes more than one transaction. Btrfs
+# only hits this with the no-holes feature, the mkfs default since
+# btrfs-progs 5.15: without it the hole at the start of the source is an
+# extent item that every transaction inserts.
+nr_extents=32768
+
+_scratch_mkfs >> "$seqres.full" 2>&1 || _fail "mkfs failed"
+_scratch_mount
+blksz=$(_get_file_block_size "$SCRATCH_MNT")
+len=$((nr_extents * 2 * blksz))
+_require_fs_space "$SCRATCH_MNT" $((len / 1024 + 65536))
+
+{
+	# The destination has nr_extents separate extents: every other block
+	# of a preallocated range is punched out.
+	$XFS_IO_PROG -f -c "falloc 0 $len" "$SCRATCH_MNT/dst"
+	"$here/src/punch-alternating" "$SCRATCH_MNT/dst"
+	# The source is a hole over the destination's extents, then one block.
+	$XFS_IO_PROG -f -c "pwrite -S 0xab -b $blksz $len $blksz" \
+		"$SCRATCH_MNT/src"
+} >> "$seqres.full"
+# Commit the extents, so that the reflink has to drop them from the tree
+# rather than from a transaction that is still open.
+_scratch_sync
+_reflink_range "$SCRATCH_MNT/src" 0 "$SCRATCH_MNT/dst" 0 $((len + blksz)) \
+	>> "$seqres.full"
+
+# The destination now has only the cloned block.
+echo "blocks after reflink: $(($(stat -c %b "$SCRATCH_MNT/dst") * 512 / blksz))"
+# shellcheck disable=SC2119 # the mount options argument is optional
+_scratch_cycle_mount
+echo "blocks after mount cycle: $(($(stat -c %b "$SCRATCH_MNT/dst") * 512 / blksz))"
+
+# The fsck at the end of the test checks the inode's byte count too.
+_exit 0
diff --git a/tests/generic/819.out b/tests/generic/819.out
new file mode 100644
index 00000000..f93fae74
--- /dev/null
+++ b/tests/generic/819.out
@@ -0,0 +1,3 @@
+QA output created by 819
+blocks after reflink: 1
+blocks after mount cycle: 1

-- 
2.56.1

