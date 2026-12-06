From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Sun, 06 Dec 2026 19:15:28 +0100
Subject: [PATCH v2 1/3] btrfs: test that a direct IO rewrite does not keep
 old extent boundaries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-btrfs-dio-cow-rewrite-v2-1-0cf467e5a845@proton.me>
References: <20261206-btrfs-dio-cow-rewrite-v2-0-0cf467e5a845@proton.me>
In-Reply-To: <20261206-btrfs-dio-cow-rewrite-v2-0-0cf467e5a845@proton.me>
To: fstests@vger.kernel.org
Cc: linux-btrfs@vger.kernel.org, Zorro Lang <zlang@kernel.org>, 
 Anand Jain <asj@kernel.org>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5837;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=q/bWJ7L/3zEHpcn/cZGWD95ckj96FYbK3nMJdprDNtA=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzRZfZbWvR4TL8p/HmfWvvHV3ua1dSAaH2VbPWf3z9lt
 i/Vnjajo5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABPZEMjIsGPi7/Cjr6wYp/99
 1iPaur7b+Y/NGe6b+rrGHuY7Nf6/XMHIsPrEi3/mcoe7jLJnnGEy69sWnl7Fdt1UP/Vk/rcQu/p
 //AA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Test that a sequential direct IO rewrite of a file fragmented by small
random direct IO writes allocates one extent per write instead of one
per old extent. Since 7.3, checksummed direct writes no longer fall
back to buffered IO, so on an unpatched kernel the fragmented file of
2048 file extent items still has 2058 after the rewrite.

Also test that a direct write starting in a regular extent still fills
a following preallocated extent in place. Extent items are counted
with dump-tree because fiemap merges extents that are adjacent on disk.

This exercises a regression fixed by the following kernel patch:

  btrfs: do not split COW direct writes at old extent boundaries

Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 tests/btrfs/366     | 113 ++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/366.out |   7 ++++
 2 files changed, 120 insertions(+)

diff --git a/tests/btrfs/366 b/tests/btrfs/366
new file mode 100755
index 00000000..91031208
--- /dev/null
+++ b/tests/btrfs/366
@@ -0,0 +1,113 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Ernest Borowski.  All Rights Reserved.
+#
+# FS QA Test 366
+#
+# Test that a sequential direct IO rewrite of a file that small random direct
+# IO writes have fragmented gets large extents again. Direct IO COW writes
+# used to end each mapping at the end of the existing extent, so the rewrite
+# allocated one new extent per old one and the file stayed fragmented. Also
+# test that a direct IO write that starts in a regular extent still fills the
+# preallocated extent that follows it in place.
+#
+. ./common/preamble
+_begin_fstest auto quick rw prealloc
+
+_require_scratch
+# Zoned btrfs has no preallocation and limits extents to the zone append
+# size, which can be smaller than the 1M writes.
+_require_non_zoned_device "$SCRATCH_DEV"
+_require_btrfs_command inspect-internal dump-tree
+_require_xfs_io_command "falloc"
+# Compression would make extents of at most 128K, and with nodatacow the
+# random writes would not fragment the file at all.
+_require_btrfs_no_compress
+_require_btrfs_no_nodatacow
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"btrfs: do not split COW direct writes at old extent boundaries"
+
+# Count the file extent items of a file. Fiemap is no use here: it merges
+# extents that are next to each other on disk, and the allocator places the
+# small extents of a split rewrite next to each other.
+count_file_extent_items()
+{
+	local ino
+
+	ino=$(stat -c "%i" "$1")
+
+	# dump-tree reads the tree from the device. Unmount first, so that it
+	# sees all of it and no blocks that an earlier dump-tree left in the
+	# page cache of the block device.
+	_scratch_unmount
+	$BTRFS_UTIL_PROG inspect-internal dump-tree -t 5 "$SCRATCH_DEV" | \
+		grep -c "key ($ino EXTENT_DATA "
+	_scratch_mount
+}
+
+_scratch_mkfs >> "$seqres.full" 2>&1 || _fail "mkfs failed"
+_scratch_mount
+
+blksz=$(_get_block_size "$SCRATCH_MNT")
+nr_blocks=2048
+size=$((nr_blocks * blksz))
+
+# A file of 2048 blocks written with 1M direct writes.
+$XFS_IO_PROG -f -d -c "pwrite -S 0xab -b 1M 0 $size" "$SCRATCH_MNT/foo" \
+	>> "$seqres.full"
+
+# Overwrite every other block with direct IO. Each write gets a new extent,
+# so the file has 2048 file extent items after this.
+cmds=()
+for ((i = 0; i < nr_blocks; i += 2)); do
+	cmds+=(-c "pwrite -S 0xcd -b $blksz $((i * blksz)) $blksz")
+done
+{
+	$XFS_IO_PROG -d "${cmds[@]}" "$SCRATCH_MNT/foo"
+	echo "Extent items after the random writes:" \
+		"$(count_file_extent_items "$SCRATCH_MNT/foo")"
+} >> "$seqres.full"
+
+# Rewrite the whole file sequentially with 1M direct writes. Each write must
+# get one extent, not one per extent it replaces.
+$XFS_IO_PROG -d -c "pwrite -S 0xef -b 1M 0 $size" "$SCRATCH_MNT/foo" \
+	>> "$seqres.full"
+nr_extents=$(count_file_extent_items "$SCRATCH_MNT/foo")
+echo "Extent items after the rewrite: $nr_extents" >> "$seqres.full"
+max_extents=$((size / (1024 * 1024)))
+if [ "$nr_extents" -gt "$max_extents" ]; then
+	echo "file has $nr_extents extent items after the rewrite, expected at most $max_extents"
+fi
+
+# A file with a 1M regular extent followed by a 1M preallocated extent.
+$XFS_IO_PROG -f -d -c "pwrite -S 0xab -b 1M 0 1M" -c "falloc 1M 1M" \
+	"$SCRATCH_MNT/bar" >> "$seqres.full"
+# The helper runs dump-tree on the mounted device; unmounting drops what an
+# earlier dump-tree left in the page cache of the block device.
+_scratch_unmount
+_scratch_mount
+prealloc_bytenr=$(_btrfs_get_file_extent_item_bytenr "$SCRATCH_MNT/bar" 1048576)
+echo "Preallocated extent at disk bytenr $prealloc_bytenr" >> "$seqres.full"
+
+# One direct write over both extents. It must COW the regular extent and
+# write into the preallocated one, not allocate new space for it.
+$XFS_IO_PROG -d -c "pwrite -S 0xcd -b 2M 0 2M" "$SCRATCH_MNT/bar" \
+	>> "$seqres.full"
+_scratch_unmount
+_scratch_mount
+bytenr=$(_btrfs_get_file_extent_item_bytenr "$SCRATCH_MNT/bar" 1048576)
+if [ "$bytenr" != "$prealloc_bytenr" ]; then
+	echo "extent at 1M has disk bytenr ${bytenr:-none}, expected the preallocated $prealloc_bytenr"
+fi
+
+# Check the data after reading it back from disk.
+_scratch_unmount
+_scratch_mount
+echo "File foo:"
+od -A n -t x1 "$SCRATCH_MNT/foo"
+echo "File bar:"
+od -A n -t x1 "$SCRATCH_MNT/bar"
+
+# success, all done
+_exit 0
diff --git a/tests/btrfs/366.out b/tests/btrfs/366.out
new file mode 100644
index 00000000..a78c3307
--- /dev/null
+++ b/tests/btrfs/366.out
@@ -0,0 +1,7 @@
+QA output created by 366
+File foo:
+ ef ef ef ef ef ef ef ef ef ef ef ef ef ef ef ef
+*
+File bar:
+ cd cd cd cd cd cd cd cd cd cd cd cd cd cd cd cd
+*

-- 
2.56.1

