From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 09:47:24 +0100
Subject: [PATCH v6 4/4] btrfs: test a failed truncate of a compressed
 inline extent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-btrfs-dio-cow-rewrite-v6-4-00f4ae09f255@proton.me>
References: <20261221-btrfs-dio-cow-rewrite-v6-0-00f4ae09f255@proton.me>
In-Reply-To: <20261221-btrfs-dio-cow-rewrite-v6-0-00f4ae09f255@proton.me>
To: fstests@vger.kernel.org
Cc: linux-btrfs@vger.kernel.org, Zorro Lang <zlang@kernel.org>, 
 Anand Jain <asj@kernel.org>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=6259;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=w+CZcSJakZXxnuLKezJqydU3iYbYCQtU3jAxuW+S4ck=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN5zOvfGBn79b8kOOTMSX6Fdv5JyzNe55cOK6cPvnH2
 Tu12olzOkpZGMS4GGTFFFk6/t8I8Qn59mlZnFYfzBxWJpAhDFycAjARk3BGhsXZixkTetysf3mE
 2FtfOMN7xswsQ3pFgbZLQwF7xYmkfoa/kpJTPz4ID3svZzF5U/P7H5/9NVaF7NEvU9/rcGtSV40
 SBwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A compressed inline extent cannot be shrunk in place, so a shrinking
truncate reserves space for its last block and zeroes the rest
of the block outside the transaction, after it has set the inode's
disk_i_size to the new size. When that reservation failed with EDQUOT,
the file kept the new size although the inline extent still held the old
data, and after the next inode update a read through mmap of the last
page returned the old bytes past EOF. The test truncates a 3000-byte
file to 1000 bytes at qgroup headrooms from 0 to 192 KiB in steps
of 4 KiB, each on its own file, touches it and remounts. A truncate that
failed must have left the size at 3000, and the last page must hold
zeroes past EOF. Reads right after the truncate must return the data
of the file, not zeroes left in the page cache.

This exercises a bug fixed by the following kernel patch:

  btrfs: keep the size when truncating a compressed inline extent fails

Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 tests/btrfs/369     | 111 ++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/btrfs/369.out |   2 +
 2 files changed, 113 insertions(+)

diff --git a/tests/btrfs/369 b/tests/btrfs/369
new file mode 100755
index 00000000..f2daa05c
--- /dev/null
+++ b/tests/btrfs/369
@@ -0,0 +1,111 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Ernest Borowski.  All Rights Reserved.
+#
+# FS QA Test 369
+#
+# Test that a shrinking truncate of a file whose only extent is a compressed
+# inline extent keeps the file's size when it fails at the qgroup limit.
+# Such an extent cannot be shrunk in place, so the truncate zeroes the rest
+# of its block outside the transaction, after it had already set the
+# inode's on-disk size to the new size. When the zeroing failed with
+# EDQUOT, the file kept that new size although the inline extent still
+# held the old data. The next inode update wrote the size to the inode
+# item, and a read through mmap of the last page returned the old bytes
+# past EOF.
+#
+# A failed truncate must also not leave the file with its old size but zeroes
+# in the page cache in place of the data past the new size.
+#
+# The first problem only shows on a kernel that has "btrfs: do not enforce
+# qgroup limits on truncate transactions". Without it the truncate already
+# fails when it starts its transaction, and the test fails because of the
+# zeroes in the page cache.
+#
+. ./common/preamble
+_begin_fstest auto quick qgroup limit compress
+
+_require_scratch
+_require_qgroup_rescan
+_require_xfs_io_command "fiemap"
+_require_xfs_io_command "mmap"
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"btrfs: keep the size when truncating a compressed inline extent fails"
+
+_scratch_mkfs >> "$seqres.full" 2>&1 || _fail "mkfs failed"
+# max_inline=2048 is the default; name it so a MOUNT_OPTIONS value does not
+# turn off inline extents.
+_scratch_mount "-o compress=zlib,max_inline=2048"
+blksz=$(_get_block_size "$SCRATCH_MNT")
+$BTRFS_UTIL_PROG quota enable "$SCRATCH_MNT" >> "$seqres.full"
+_qgroup_rescan "$SCRATCH_MNT" >> "$seqres.full"
+
+old_size=3000
+new_size=1000
+max_headroom=196608
+[ "$blksz" -gt "$old_size" ] || _notrun "needs blocks larger than $old_size bytes"
+
+# The zeroing fails only when the qgroup headroom is too small for the
+# reservation of the block, which depends on the node size: try every
+# headroom up to 192 KiB in steps of 4 KiB, each on its own file.
+for ((headroom = 0; headroom <= max_headroom; headroom += 4096)); do
+	f=$SCRATCH_MNT/file.$headroom
+	# One compressed inline extent.
+	$XFS_IO_PROG -f -c "pwrite -S 0xab 0 $old_size" "$f" >> "$seqres.full"
+	# Qgroup numbers are only updated when the transaction commits.
+	_scratch_sync
+	if [ "$headroom" = 0 ]; then
+		# FIEMAP_EXTENT_INLINE (0x200) and FIEMAP_EXTENT_ENCODED (0x8)
+		# shellcheck disable=SC2016 # $NF is an awk field
+		flags=$($XFS_IO_PROG -c "fiemap -v" "$f" |
+			$AWK_PROG '$1 == "0:" { print $NF }')
+		(( (flags & 0x208) == 0x208 )) ||
+			_notrun "no compressed inline extent (fiemap flags $flags)"
+	fi
+	# shellcheck disable=SC2016 # $1 and $2 are awk fields
+	rfer=$($BTRFS_UTIL_PROG qgroup show --raw "$SCRATCH_MNT" |
+		$AWK_PROG '$1 == "0/5" { print $2 }')
+	$BTRFS_UTIL_PROG qgroup limit $((rfer + headroom)) 0/5 "$SCRATCH_MNT"
+	if $XFS_IO_PROG -c "truncate $new_size" "$f" >> "$seqres.full" 2>&1; then
+		echo ok > "$tmp.result.$headroom"
+	else
+		echo failed > "$tmp.result.$headroom"
+	fi
+	echo "headroom $headroom: truncate $(cat "$tmp.result.$headroom")," \
+		"size $(stat -c %s "$f")" >> "$seqres.full"
+	$BTRFS_UTIL_PROG qgroup limit none 0/5 "$SCRATCH_MNT"
+	# Whatever size the file has now, all of it is 0xab (octal 253).
+	wrong=$(tr -d '\253' < "$f" | wc -c)
+	[ "$wrong" = 0 ] ||
+		echo "headroom $headroom: $wrong wrong bytes in the page cache"
+	# Any inode update writes the in-memory size to the inode item.
+	touch "$f"
+done
+
+# shellcheck disable=SC2119 # it takes no arguments here
+_scratch_cycle_mount
+
+for ((headroom = 0; headroom <= max_headroom; headroom += 4096)); do
+	f=$SCRATCH_MNT/file.$headroom
+	size=$(stat -c %s "$f")
+	if [ "$(cat "$tmp.result.$headroom")" = failed ]; then
+		[ "$size" = $old_size ] ||
+			echo "headroom $headroom: failed truncate left size $size"
+	else
+		[ "$size" = $new_size ] ||
+			echo "headroom $headroom: truncate left size $size"
+	fi
+	# The kernel maps the whole last page: past EOF it must hold zeroes.
+	# shellcheck disable=SC2016 # awk fields and variables
+	stale=$($XFS_IO_PROG -r -c "mmap -r 0 4096" \
+		-c "mread -v $size $((4096 - size))" "$f" |
+		$AWK_PROG '{ for (i = 2; i <= 17 && i <= NF; i++)
+			if ($i ~ /^[0-9a-f][0-9a-f]$/ && $i != "00") n++ }
+			END { print n + 0 }')
+	[ "$stale" = 0 ] ||
+		echo "headroom $headroom: $stale old bytes past EOF at size $size"
+done
+
+echo "Silence is golden"
+_exit 0
diff --git a/tests/btrfs/369.out b/tests/btrfs/369.out
new file mode 100644
index 00000000..65fd0b64
--- /dev/null
+++ b/tests/btrfs/369.out
@@ -0,0 +1,2 @@
+QA output created by 369
+Silence is golden

-- 
2.56.1

