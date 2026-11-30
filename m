From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 30 Nov 2026 10:34:48 +0100
Subject: [PATCH v3 4/4] generic: test a short copy into a hole of reused
 blocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-ntfs-reproducers-v3-4-11c111ad6b18@proton.me>
References: <20261130-ntfs-reproducers-v3-0-11c111ad6b18@proton.me>
In-Reply-To: <20261130-ntfs-reproducers-v3-0-11c111ad6b18@proton.me>
To: fstests@vger.kernel.org, Zorro Lang <zlang@kernel.org>
Cc: ntfs@lists.linux.dev, Namjae Jeon <linkinjeon@kernel.org>, 
 Hyunchul Lee <hyc.lee@gmail.com>, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=7282;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=wryLUm3S9tl1unKJ8PI3zI1F2HaepzbEHo5IIBNXv1I=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmxeZ5NDzvYFPT37Oh5c5i5cuULyfcNnvgWt3Kl+je1eT
 2VvLNjYUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgIls8WT4X+UYy7K/v+m2Rnpw
 WoF41adDPXUcQffvpE1+/KOKdRfjREaGye6fuKY/TLl0X39ZtFH5yRfaos7nV1/3DFBwU/Pz/hz
 ODQA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a buffered write into a hole stops part way through a block because
its source buffer runs into an unreadable page, only the bytes copied
are dirty. A filesystem that allocates in units larger than the blocks
it tracks as dirty, as ntfs does, has to zero the rest of the
allocation, or reads return what the reused clusters held before. On
ntfs the rest of the cluster read back the old file contents after an
fsync and a remount, with 4 KiB and with 64 KiB clusters; the fix is
"ntfs: zero the rest of a new cluster after a short buffered write" from
the ntfs delayed allocation series, not merged yet. Fill a 512 MiB
filesystem with data, so that the blocks the hole gets held data before,
free the blocks of a filled file by truncating it to zero and back,
write its last byte, write two and a half blocks into the hole from a
buffer whose readable part ends in the first, second or third block, and
compare the file with the expected contents after a remount. The write
has to return a count between one and the readable length. Each fill
pass has to run out of space and fail in no other way, and each sync has
to succeed, or some blocks may never have held data. The test does not
run when the scratch filesystem is mounted with online discard, which
may zero the freed blocks; it reads the options in effect, as some
filesystems turn discard on by default.

Link: https://lore.kernel.org/all/20261124-b4-ntfs-delalloc-fixes-v2-0-f394c800ec03@proton.me/
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 tests/generic/818     | 114 ++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/generic/818.out |   2 +
 2 files changed, 116 insertions(+)

diff --git a/tests/generic/818 b/tests/generic/818
new file mode 100755
index 00000000..6211c901
--- /dev/null
+++ b/tests/generic/818
@@ -0,0 +1,114 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Ernest Borowski <ernest.borowski.git@proton.me>.  All Rights Reserved.
+#
+# FS QA Test No. 818
+#
+# A buffered write into a hole whose copy from user space stops part way
+# through a block, because the source buffer runs into an unreadable page,
+# must leave everything it did not write reading as zeroes once the data is on
+# the disk.  The blocks the hole gets may have held data before, so a block
+# that is allocated but only partly written would expose that old data.
+#
+# Fill a small filesystem with data, so that every block the hole can get held
+# data before.  Then fill a file and fsync it, truncate it to zero and back to
+# its size so that its old blocks are free again, write its last byte, and
+# write two and a half blocks at a block boundary from a buffer with only part
+# of it readable.  After an fsync and a remount the file must hold the bytes
+# the write returned and zeroes around them.
+#
+. ./common/preamble
+_begin_fstest auto quick rw
+
+_fixed_by_fs_commit ntfs xxxxxxxxxxxx \
+	"ntfs: zero the rest of a new cluster after a short buffered write"
+
+_require_scratch
+# Compressed data would not fill the filesystem.
+_require_no_compress
+_require_test_program "pwrite-short-copy"
+
+_scratch_mkfs_sized $((512 * 1024 * 1024)) >> "$seqres.full" 2>&1
+_scratch_mount
+
+# Online discard can make freed blocks read back as zeroes, which hides the
+# missing zeroing.  Some filesystems turn it on by default, so look at the
+# options the filesystem is mounted with, not at MOUNT_OPTIONS.
+if findmnt -rn -o OPTIONS "$SCRATCH_MNT" | tr ',' '\n' | \
+		grep -E -q '^discard(=|$)'; then
+	_notrun "online discard is enabled on the scratch filesystem"
+fi
+
+blksz=$(_get_file_block_size "$SCRATCH_MNT")
+size=$((32 * blksz))
+off=$((8 * blksz))
+len=$((2 * blksz + blksz / 2))
+file=$SCRATCH_MNT/file
+
+# Write file $2 with writes of $1 bytes until the filesystem is full.  A pass
+# that fails in another way, or that does not fill the filesystem, would leave
+# blocks that never held data, and the test would then prove nothing.
+fill_pass()
+{
+	local out
+
+	out=$($XFS_IO_PROG -f -c "pwrite -S 0xcd -b $1 0 512m" "$2" 2>&1)
+	echo "$out" >> "$seqres.full"
+	# A write that runs out of space part way comes back short, and xfs_io
+	# then stops without an error message; a write with no space left
+	# fails with ENOSPC, and so may creating the file after a full pass.
+	# shellcheck disable=SC2016 # $2 is the awk field, not a shell variable
+	if ! echo "$out" | grep -q -E "^(pwrite|$2): No space left on device\$" &&
+	   ! echo "$out" | $AWK_PROG '/^wrote [0-9]+\/[0-9]+ bytes/ {
+			split($2, n, "/"); if (n[1] + 0 < n[2] + 0) short = 1 }
+			END { exit !short }'; then
+		_fail "writes of $1 bytes to $2 did not run out of space"
+	fi
+	if echo "$out" | grep -E "^(pwrite|$2): " | grep -q -v 'No space left on device'; then
+		_fail "writes of $1 bytes to $2 failed, see $seqres.full"
+	fi
+	_scratch_sync || _fail "syncfs after writes of $1 bytes failed"
+}
+
+# Write until ENOSPC, in large and then in single blocks, so that the only free
+# space left is what the file and the spare file free again.  _fill_fs is not
+# used, as it may preallocate, which writes no data.  The syncs let delayed
+# allocation give back what it reserved, so that the next pass writes it.
+$XFS_IO_PROG -f -c "pwrite -q -S 0xab 0 $size" -c fsync "$file"
+$XFS_IO_PROG -f -c "pwrite -q -S 0x33 0 $((2 * size))" -c fsync \
+	"$SCRATCH_MNT/spare"
+fill_pass 1m "$SCRATCH_MNT/fill1"
+fill_pass "$blksz" "$SCRATCH_MNT/fill2"
+rm -f "$SCRATCH_MNT/spare"
+_scratch_sync || _fail "syncfs after removing the spare file failed"
+$DF_PROG "$SCRATCH_MNT" >> "$seqres.full"
+
+# _scratch_cycle_mount sets $ret, so the write's result is kept in $written.
+# Short copies that end in the first, second and third block of the write.
+for copy in $((blksz / 4)) $((blksz + blksz / 4)) $((2 * blksz + blksz / 8)); do
+	$XFS_IO_PROG -f -c "pwrite -q -S 0xab 0 $size" -c fsync \
+		-c "truncate 0" -c "truncate $size" \
+		-c "pwrite -q -S 0x01 $((size - 1)) 1" "$file"
+	written=$("$here/src/pwrite-short-copy" "$file" "$off" "$len" "$copy") || \
+		_fail "pwrite-short-copy failed"
+	echo "copy $copy: write of $len bytes at $off returned $written" >> "$seqres.full"
+	# The first $copy bytes of the buffer are readable, so the write must
+	# store some of them and stop at the first unreadable byte.
+	if [ "$written" -le 0 ] || [ "$written" -gt "$copy" ]; then
+		echo "copy $copy: write of $len bytes at $off returned $written"
+		continue
+	fi
+	$XFS_IO_PROG -c fsync "$file"
+	# shellcheck disable=SC2119 # the mount options argument is optional
+	_scratch_cycle_mount
+
+	rm -f "$tmp.expected"
+	$XFS_IO_PROG -f -c "truncate $size" \
+		-c "pwrite -q -S 0x01 $((size - 1)) 1" \
+		-c "pwrite -q -S 0x5c $off $written" "$tmp.expected"
+	cmp -s "$file" "$tmp.expected" || \
+		echo "copy $copy: file contents differ after a short copy"
+done
+
+echo "Silence is golden"
+_exit 0
diff --git a/tests/generic/818.out b/tests/generic/818.out
new file mode 100644
index 00000000..cb099786
--- /dev/null
+++ b/tests/generic/818.out
@@ -0,0 +1,2 @@
+QA output created by 818
+Silence is golden

-- 
2.56.1

