From: Christopher Lusk <clusk@northecho.dev>
Date: Mon, 21 Dec 2026 20:57:39 -0500
Subject: [PATCH v3] generic: kill a truncate just before it zeroes the EOF
 block
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-generic-kill-zeroing-v3-1-b916184ef4cd@northecho.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3XNQQ6CMBBA0as0s6amLVpaVt7DuKhlgImkNYU0K
 uHuBuLCGN3+xfszjJgIR6jZDAkzjRQD1KwsGPjehQ45NVAzUEJpqYTlHQZM5PmVhoE/MUUKHdf
 GGLu3FUqjoWBwS9jSfWNP54JBT+MU02O7ZLnWNyjVbzBLLrlphBOqUdpd3DHENPXo+7hrMMOKZ
 vUJVX8gtUJYaucrY217+IaWZXkBX8aClAUBAAA=
X-Change-ID: 20261209-generic-kill-zeroing-68889497e186
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: linux-ext4@vger.kernel.org, linux-xfs@vger.kernel.org, 
 Christoph Hellwig <hch@infradead.org>, Zhang Yi <yi.zhang@huawei.com>, 
 Christopher Lusk <clusk@northecho.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797904659; l=7513;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=38FbV8ZdiSLH0lQ3dQ8oizHIinG/Xu1sECfp0JDEEQk=;
 b=0LMt4T2+6bCFQraxEQOr3mwLp+Iy/JsUsJaIY8y+p/WNuLm4lftdPLH1TsWLtdEAqZ2MqOc55
 A2tA4Ogo4CTAEuqUZZW87tWlCeiUow+z5Sj/FpGKSBlrjypTZukT9Os
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With -o buffered_iomap, ext4 zeroes the tail of the EOF block through
iomap_zero_range(), which fails with -EINTR when a fatal signal is
pending, and ext4_setattr() reports that as a filesystem error.

Suspend the dm-delay device so the EOF block's writeback stays in
flight, start a truncate into that block, and SIGKILL it while ext4
waits for the writeback in truncate_pagecache(), just before it zeroes.
The filesystem must stay writable, the data below the new size must be
intact, and fsck must pass.

Without the fix, ext4 with buffered_iomap fails every run ("EXT4-fs
error ... in ext4_setattr: error 4"); with it, it passes. ext4 without
buffered_iomap and xfs pass either way.

Signed-off-by: Christopher Lusk <clusk@northecho.dev>
---
Reproducer for "iomap: don't stop zeroing for a fatal signal unless
requested" (v6):
https://lore.kernel.org/r/20261217-b4-ext4-eintr-v6-0-f54730d2cbb5@northecho.dev

The test and this message were drafted with LLM assistance; I reviewed,
tested and edited them.
---
Changes in v3:
- Run sync_range in the background with a timeout, so that it can't
  hang the run if it blocks on the suspended device (Sashiko).
- Exclude the sync mount option (Sashiko).
- _cleanup() kills before it resumes the device (Sashiko).
- Wait for two polls in D state, and check that the truncate died from
  SIGKILL (Sashiko).
- Link to v2: https://lore.kernel.org/r/20261217-generic-kill-zeroing-v2-1-8e36ac7899f5@northecho.dev

Changes in v2:
- Exclude data=journal, where sync_range starts no writeback (Sashiko).
- Size the file at two blocks or two pages, so it isn't stored inline
  (Sashiko).
- Check the length as well as the contents after the remount (Sashiko).
- Stop polling when the truncate exits, and reap it before failing
  (Sashiko).
- _fixed_by_kernel_commit: the fix's subject gains "unless requested".
- Link to v1: https://lore.kernel.org/r/20261212-generic-kill-zeroing-v1-1-8d0a02d26aba@northecho.dev
---
 tests/generic/816     | 146 ++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/generic/816.out |   2 +
 2 files changed, 148 insertions(+)

diff --git a/tests/generic/816 b/tests/generic/816
new file mode 100755
index 0000000..bf413ec
--- /dev/null
+++ b/tests/generic/816
@@ -0,0 +1,146 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Christopher Lusk.  All Rights Reserved.
+#
+# FS QA Test 816
+#
+# Kill a shrinking truncate while it waits for the writeback of the EOF
+# block. ext4 waits there (in truncate_pagecache()) before it zeroes the
+# tail of that block, so the fatal signal is pending when it zeroes. The
+# truncate may fail or complete, but the filesystem must stay writable, the
+# data below the new size must be intact, and fsck must pass.
+#
+# ext4 mounted with -o buffered_iomap reported the -EINTR that
+# iomap_zero_range() returned for a pending fatal signal as a filesystem
+# error; other configurations are controls.
+#
+. ./common/preamble
+_begin_fstest auto quick rw
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"iomap: don't stop zeroing for a fatal signal unless requested"
+
+_cleanup()
+{
+	# Kill before resuming, while the processes are still blocked. Only wait
+	# for them if their writeback can complete.
+	[ -n "$syncpid$pid" ] && kill -KILL $syncpid $pid > /dev/null 2>&1
+	$DMSETUP_PROG resume $DELAY_NAME > /dev/null 2>&1 && \
+		wait > /dev/null 2>&1
+	cd /
+	rm -f $tmp.*
+	_cleanup_delay > /dev/null 2>&1
+}
+
+. ./common/dmdelay
+
+_require_scratch
+_require_dm_target delay
+_require_xfs_io_command "sync_range"
+# With data=journal, sync_range starts no writeback for journalled data.
+_exclude_scratch_mount_option "data=journal"
+# With sync, the write below is written back before the device is suspended.
+_exclude_scratch_mount_option "sync"
+
+# Print the state of process $1, or nothing once it has been reaped.
+proc_state()
+{
+	$AWK_PROG '{ print $3 }' /proc/$1/stat 2> /dev/null
+}
+
+echo "Silence is golden"
+
+_scratch_mkfs >> $seqres.full 2>&1
+_init_delay
+_mount_delay
+
+# Two blocks or two pages, whichever is larger, so that the file isn't
+# stored inline and its writeback goes to the device.
+len=$(_get_file_block_size $SCRATCH_MNT)
+[ $len -lt $(_get_page_size) ] && len=$(_get_page_size)
+len=$((2 * len))
+
+file=$SCRATCH_MNT/file
+$XFS_IO_PROG -f -c "pwrite -S 0x58 0 $len" -c fsync $file >> $seqres.full
+
+# Dirty the file again and start its writeback with the device suspended, so
+# that the writeback stays in flight until the device is resumed.
+$XFS_IO_PROG -c "pwrite -S 0x59 0 $len" $file >> $seqres.full
+$DMSETUP_PROG suspend --nolockfs $DELAY_NAME || _fail "suspend failed"
+# Run sync_range in the background: if the filesystem needed other I/O to
+# start the writeback, a foreground sync_range would never return.
+$XFS_IO_PROG -c "sync_range -w 0 $len" $file &
+syncpid=$!
+for ((i = 0; i < 100; i++)); do
+	case "$(proc_state $syncpid)" in
+	Z|"") break ;;
+	esac
+	sleep 0.1
+done
+[ $i -lt 100 ] || _fail "sync_range blocked on the suspended device"
+wait $syncpid
+synced=$?
+syncpid=
+[ $synced = 0 ] || _fail "sync_range failed"
+
+# Shrink the file to a size inside the first block. The truncate waits for
+# that block's writeback; kill it while it waits. Look for two polls in a
+# row in D state, so that a short uninterruptible sleep elsewhere isn't taken
+# for that wait.
+$XFS_IO_PROG -c "truncate 100" $file &
+pid=$!
+dpolls=0
+for ((i = 0; i < 100 && dpolls < 2; i++)); do
+	sleep 0.1
+	state=$(proc_state $pid)
+	case "$state" in
+	D) dpolls=$((dpolls + 1)) ;;
+	Z|"") break ;;
+	*) dpolls=0 ;;
+	esac
+done
+echo "truncate state after $i polls: $state" >> $seqres.full
+if [ $dpolls -lt 2 ]; then
+	# If the truncate has exited, reap it so _cleanup() doesn't kill its pid.
+	case "$state" in
+	Z|"") wait $pid; pid= ;;
+	esac
+	_fail "the truncate did not block on the writeback"
+fi
+# bash reports the killed job when it reaps it, so keep that in $seqres.full.
+{
+	kill -KILL $pid
+	killed=$?
+	$DMSETUP_PROG resume $DELAY_NAME
+	resumed=$?
+	[ $resumed = 0 ] && wait $pid
+	waited=$?
+} >> $seqres.full 2>&1
+[ $resumed = 0 ] || _fail "resume failed"
+pid=
+[ $killed = 0 ] || _fail "kill failed"
+# 137 is death by SIGKILL; anything else means the truncate had returned.
+[ $waited = 137 ] || _fail "the truncate wasn't killed (status $waited)"
+
+size=$(stat -c %s $file)
+echo "size after the killed truncate: $size" >> $seqres.full
+case $size in
+100|$len) ;;
+*) echo "unexpected size $size" ;;
+esac
+
+# The filesystem must still take writes.
+$XFS_IO_PROG -f -c "pwrite -S 0x5a 0 4096" -c fsync $SCRATCH_MNT/after \
+	>> $seqres.full || echo "write after the killed truncate failed"
+
+# The data below the new size must be intact.
+_unmount_delay
+_mount_delay
+[ "$(head -c 100 $file | tr -cd Y | wc -c)" = 100 ] || \
+	echo "data below EOF changed"
+
+_unmount_delay
+_cleanup_delay
+
+status=0
+exit
diff --git a/tests/generic/816.out b/tests/generic/816.out
new file mode 100644
index 0000000..a9d8f94
--- /dev/null
+++ b/tests/generic/816.out
@@ -0,0 +1,2 @@
+QA output created by 816
+Silence is golden

---
base-commit: 51346b3cce8c5a8b60b1ad890fa8773b558d0369
change-id: 20261209-generic-kill-zeroing-68889497e186

Best regards,
-- 
Christopher Lusk <clusk@northecho.dev>

