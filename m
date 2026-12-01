From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 01 Dec 2026 13:18:33 +0100
Subject: [PATCH v4 2/4] generic: check the size after a buffered write runs
 out of space
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-ntfs-reproducers-v4-2-a4ba02e7444b@proton.me>
References: <20261201-ntfs-reproducers-v4-0-a4ba02e7444b@proton.me>
In-Reply-To: <20261201-ntfs-reproducers-v4-0-a4ba02e7444b@proton.me>
To: fstests@vger.kernel.org, Zorro Lang <zlang@kernel.org>
Cc: ntfs@lists.linux.dev, Namjae Jeon <linkinjeon@kernel.org>, 
 Hyunchul Lee <hyc.lee@gmail.com>, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 Baolin Liu <liubaolin@kylinos.cn>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5011;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=jaNKLkdhIFRLX3+SPsnBGLwH4YU1MTZiUtphfiiJWQc=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmy+3eKbj0+5sv4U76PsYhfpv+9TKpXztjStfTeTQfqad
 dhc7Yt9HaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZiIgC0jw+THClfbd84UE2K4
 5vLkwL9lqyx//LU7xNdg3dn00fPHD3uG/342u8xYo3vEWeNOrZ8u1f45OWRbssoNZtmkzxIaIpr
 qnAA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a buffered write runs out of space part way through, it returns a
short count and must leave the file size at the end of the bytes it
wrote. ntfs raised the size to the end of the whole request before
copying and kept it after the copy stopped early, so the file grew by
zeroes that were never written. Zhan Xusheng's "ntfs: trim the sizes
after a short write", now in ntfs-next, fixes this.

Add a test that fills a small filesystem, frees a little space, and
issues one larger buffered write. Unlike generic/275, which only checks
that some data was written, it checks the file size before and after a
remount and compares the file contents.

The write starts inside the existing data rather than at EOF. XFS and
ext4 reserve space for a whole new range at once, so a write starting
at EOF fails without writing anything instead of returning a short
count. If the write still fails with ENOSPC before storing any bytes,
the test checks that the file is unchanged and reports notrun.

Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 tests/generic/816     | 92 +++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/generic/816.out |  2 ++
 2 files changed, 94 insertions(+)

diff --git a/tests/generic/816 b/tests/generic/816
new file mode 100755
index 00000000..624b5373
--- /dev/null
+++ b/tests/generic/816
@@ -0,0 +1,92 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Ernest Borowski.  All Rights Reserved.
+#
+# FS QA Test No. 816
+#
+# A buffered write that runs out of space part way must leave the file size
+# at the end of the bytes it wrote.  Fill a small filesystem, free a little
+# space again, and write more than that to a file in one write(2) that starts
+# a little before the end of the file and goes past it.  Check that the size
+# ends at the end of the old data or of the bytes the write returned,
+# whichever is further, before and after a remount, and that the file holds
+# the old data with the bytes written over it.
+#
+. ./common/preamble
+_begin_fstest auto quick rw enospc
+
+. ./common/populate
+
+_fixed_by_fs_commit ntfs xxxxxxxxxxxx \
+	"ntfs: trim the sizes after a short write"
+
+_require_scratch
+_require_no_compress
+
+_scratch_mkfs_sized $((512 * 1024 * 1024)) >> "$seqres.full" 2>&1
+_scratch_mount
+
+blksz=$(_get_file_block_size "$SCRATCH_MNT")
+unit=$((blksz > 65536 ? blksz : 65536))
+old=$((4 * unit))
+len=$((32 * unit))
+# The write starts inside the old data: a filesystem that reserves space for
+# all of a new range at once, as XFS does, then still stores the part over
+# allocated blocks and comes up short instead of failing with nothing written.
+pos=$((old - unit))
+file=$SCRATCH_MNT/file
+
+$XFS_IO_PROG -f -c "pwrite -q -S 0x11 0 $old" -c fsync "$file"
+$XFS_IO_PROG -f -c "pwrite -q -S 0x33 0 $old" -c fsync "$SCRATCH_MNT/spare"
+_fill_fs $((64 * 1024 * 1024)) "$SCRATCH_MNT/fill" "$blksz" 0 \
+	>> "$seqres.full" 2>&1
+rm -f "$SCRATCH_MNT/spare"
+_scratch_sync
+$DF_PROG "$SCRATCH_MNT" >> "$seqres.full"
+
+# One write(2) of $len bytes at $pos.  xfs_io prints the count
+# the write returned, or the error when the write failed.  ENOSPC before the
+# first byte is checked like a short write of zero bytes, any other error
+# fails the test.
+$XFS_IO_PROG -c "pwrite -S 0x22 -b $len $pos $len" "$file" > "$tmp.write" 2>&1
+cat "$tmp.write" >> "$seqres.full"
+written=$(sed -n -e 's/^wrote \([0-9]*\)\/.*/\1/p' "$tmp.write")
+if [ -z "$written" ]; then
+	grep -q "No space left on device" "$tmp.write" || \
+		_fail "write failed: $(cat "$tmp.write")"
+	written=0
+fi
+[ "$written" -lt "$len" ] || _notrun "could not run the filesystem out of space"
+
+end=$((pos + written > old ? pos + written : old))
+errors=0
+check_size()
+{
+	local size
+
+	size=$(_get_filesize "$file")
+	[ "$size" -eq "$end" ] && return
+	echo "$1: size $size after writing $written bytes at $pos"
+	errors=$((errors + 1))
+}
+
+check_size "after the write"
+# shellcheck disable=SC2119 # the mount options argument is optional
+_scratch_cycle_mount
+check_size "after remount"
+
+$XFS_IO_PROG -f -c "pwrite -q -S 0x11 0 $old" "$tmp.expected"
+[ "$written" -gt 0 ] && \
+	$XFS_IO_PROG -c "pwrite -q -S 0x22 $pos $written" "$tmp.expected"
+if ! cmp -s "$file" "$tmp.expected"; then
+	echo "file contents differ"
+	errors=$((errors + 1))
+fi
+
+# A write that failed before storing anything must not change the file either,
+# but it did not test a short write.
+[ "$written" -eq 0 ] && [ "$errors" -eq 0 ] && \
+	_notrun "the write failed with ENOSPC before storing anything"
+
+echo "Silence is golden"
+_exit 0
diff --git a/tests/generic/816.out b/tests/generic/816.out
new file mode 100644
index 00000000..a9d8f943
--- /dev/null
+++ b/tests/generic/816.out
@@ -0,0 +1,2 @@
+QA output created by 816
+Silence is golden

-- 
2.56.1

