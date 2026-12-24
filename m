From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 10:05:43 +0900
Subject: [PATCH fstests] xfs: test that the log tail does not pass
 unflushed metadata
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-xfs-log-tail-test-v1-1-882f431f4957@samsung.com>
X-B4-Tracking: v=1; b=H4sIAOZvLGsC/x2MSQqAMAwAvyI5G7CpG35FPIimGhCVpkhB/LvV4
 8DM3KDshRW67AbPl6gcewKTZzCt474wypwYqKDaEJUYneJ2LBhG2TCwBqyMbWxL7VxWFlJ3enY
 S/2cPTj9HYXieF9tTKTRsAAAA
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: "Darrick J. Wong" <djwong@kernel.org>, linux-xfs@vger.kernel.org, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074342; l=9275;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=k5clDNKziKUT4Jptl7NLbjJyEPwtWViz14VnSGQ96C0=;
 b=jV8ExWcN2p5xxh4mMYK76/YouWpI+5UINJnilyW6Ju3thXDgKYQ+dwdN8XbjcrC9GUevXSjFe
 sdcrMQpL804C61eHmCRXempMvk0oOXt7QCup1wFU/fcoVaZ7oedKsxc
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A log record carries the tail lsn at which recovery starts. If the metadata
that was written back to move the tail is still in a volatile cache when
such a record reaches the disk, a power failure loses it and recovery does
not replay it.

Record a metadata workload with dm-log-writes. For up to 40 pairs of
flushes with a new tail lsn and other writes in between, build the state
that has everything up to the first flush and only the log writes after it.
Check that it mounts and that xfs_repair finds no damage.

Without commit fdb5a4114585 ("dm-log-writes: log earlier flushes' writes
when a later flush completes"), the record can list a write after the flush
that made it stable. The test then loses a write that a disk would have
kept, and could fail on a fixed kernel. All runs below had that commit.

An unfixed kernel failed 11 of 11 runs, 7 on loop devices in tmpfs and 4 on
an NVMe partition, with 3 to 14 bad states in a run. A fixed kernel passed
9 of 9 on loop devices. A run took up to a minute, 3 minutes on a debug
kernel, and used up to 1.6 GiB of the log device.

This covers log records in the middle of a checkpoint on an internal log.
It does not cover the other two cases of the kernel fix, an external log
and an old tail that is overwritten too early.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
The kernel fix is "xfs: keep the log tail behind everything that recovery
needs", posted to linux-xfs.

Not run with block sizes above 4 KiB. The test is skipped if the log device
gets full.

The second mount in check_state() is for a log that still looks dirty after
recovery found an overwritten tail. That is a separate problem.
---
 tests/xfs/842     | 207 ++++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/xfs/842.out |   2 +
 2 files changed, 209 insertions(+)

diff --git a/tests/xfs/842 b/tests/xfs/842
new file mode 100755
index 0000000..5cd15ba
--- /dev/null
+++ b/tests/xfs/842
@@ -0,0 +1,207 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Samsung Electronics. All Rights Reserved.
+#
+# FS QA Test No. 842
+#
+# Check that the metadata which was written back to move the tail of the log is
+# stable before a log record with the new tail can reach the disk.
+#
+# Record a metadata workload with dm-log-writes. Between two flushes a disk may
+# keep any of the completed writes when the power fails. Build the state that
+# keeps all log writes and loses the other ones, for up to 40 pairs of flushes
+# with a new tail lsn in between. Log recovery starts at the new tail, so the
+# file system is damaged if the metadata behind it was not flushed.
+#
+. ./common/preamble
+_begin_fstest auto log metadata recoveryloop replay
+
+_cleanup()
+{
+	_kill_fsstress
+	[ -n "$syncd" ] && echo $syncd > /proc/sys/fs/xfs/xfssyncd_centisecs
+	_unmount $mnt &> /dev/null
+	_log_writes_cleanup &> /dev/null
+	cd /
+	rm -r -f $tmp.* $dir
+}
+
+. ./common/dmlogwrites
+
+_fixed_by_kernel_commit XXXXXXXXXXXX \
+	"xfs: don't log a tail lsn before its metadata is stable"
+_wants_kernel_commit fdb5a4114585 \
+	"dm-log-writes: log earlier flushes' writes when a later flush completes"
+
+_require_test
+_require_loop
+_require_scratch_nocheck
+_require_non_zoned_device $SCRATCH_DEV
+_require_no_logdev
+_disable_scratch_realtime
+_require_log_writes_sized $((4 * 1024 * 1024))
+_require_fs_space $TEST_DIR $((1024 * 1024))
+
+dir=$TEST_DIR/$seq
+mnt=$dir/mnt
+replay="$here/src/log-writes/replay-log --log $LOGWRITES_DEV --no-discard"
+max_states=40
+rm -r -f $dir
+mkdir -p $mnt
+
+# Flags of a dm-log-writes entry
+flush_flag=1
+discard_flag=4
+mark_flag=8
+
+mkfs_dry_run()
+{
+	eval "$(_scratch_mkfs_xfs_opts) $MKFS_OPTIONS -N $* $SCRATCH_DEV" \
+		>> $seqres.full 2>&1
+}
+
+# A small log makes the tail move often. Not all mkfs options allow 16 MiB.
+mkfs_args="-K -d size=512m"
+log_size=16m
+if ! mkfs_dry_run $mkfs_args -l size=$log_size; then
+	log_size=$(_scratch_find_xfs_min_logblocks $mkfs_args)b
+	mkfs_dry_run $mkfs_args -l size=$log_size || \
+		_notrun "cannot make a 512 MiB filesystem with a small log"
+fi
+
+# Push the AIL every second. No fsync, because its flushes shorten the time in
+# which writes can be lost.
+syncd=$(cat /proc/sys/fs/xfs/xfssyncd_centisecs)
+echo 100 > /proc/sys/fs/xfs/xfssyncd_centisecs
+
+_log_writes_init $SCRATCH_DEV
+_log_writes_mkfs $mkfs_args -l size=$log_size >> $seqres.full 2>&1
+_log_writes_mount || _fail "mount failed"
+_log_writes_mark mounted
+# Not scaled, the record has to fit on the log device
+_run_fsstress -z -f creat=6 -f mkdir=1 -f rename=2 -f unlink=4 \
+	-n 60000 -p 8 -d $SCRATCH_MNT
+_log_writes_unmount
+_log_writes_mark end
+_log_writes_remove
+
+# Keep the log device open. Its page cache is dropped at the last close, and
+# each replay reads the headers of all entries before its start.
+exec 3< $LOGWRITES_DEV
+
+# List all entries: entry number, position of the data, sector, size, flags
+if ! $replay -vv --find --end-mark end > $tmp.list; then
+	_check_dmesg_for "Ran out of space on the logdev" && \
+		_notrun "LOGWRITES_DEV is too small for the record"
+	_fail "the record is not complete"
+fi
+sed -n -e 's/^seek entry \([0-9]*\)@\([0-9]*\): \([0-9]*\), /\1 \2 \3 /' \
+	-e 's/size \([0-9]*\), flags \(0x[0-9a-f]*\).*/\1 \2/p' \
+	$tmp.list > $tmp.entries
+echo "$(wc -l < $tmp.entries) entries, last one $(tail -n 1 $tmp.entries)" \
+	>> $seqres.full
+mounted=$(_log_writes_mark_to_entry_number mounted)
+
+ss=$($replay | sed -n -e 's/.*sectorsize=\([0-9]*\).*/\1/p')
+logstart=$(_scratch_xfs_get_sb_field logstart)
+logblocks=$(_scratch_xfs_get_sb_field logblocks)
+blocksize=$(_scratch_xfs_get_sb_field blocksize)
+log_daddr=$(_scratch_xfs_db -c "convert fsblock $logstart daddr" | \
+	sed -e 's/.*(\([0-9]*\)).*/\1/')
+log_first=$((log_daddr * 512 / ss))
+log_last=$((log_first + logblocks * blocksize / ss - 1))
+
+truncate -s 512m $dir/stable || _fail "cannot create the image"
+
+# Print the tail lsn if there is a log record header at this position
+record_tail()
+{
+	dd if=$LOGWRITES_DEV bs=$ss skip=$1 count=1 2> /dev/null | \
+		od -An -v -tx1 -N 32 | tr -d ' \n' | \
+		sed -n -e 's/^feedbabe.\{40\}\(.\{16\}\)$/\1/p'
+}
+
+# Something may still look at the new mount, so try again for some seconds
+unmount_image()
+{
+	local i
+
+	for ((i = 0; i < 20; i++)); do
+		_unmount $mnt >> $seqres.full 2>&1 && return
+		sleep 0.5
+	done
+	_fail "cannot unmount the image"
+}
+
+# Check the state between the flushes at entries $1 and $2
+check_state()
+{
+	local what="entries $1 to $2, tail $3 to $4"
+	local i ret
+
+	$replay --replay $dir/stable --start-entry $replayed \
+		--limit $(($1 + 1 - replayed)) >> $seqres.full || \
+		_fail "replay failed"
+	replayed=$(($1 + 1))
+	cp --sparse=always $dir/stable $dir/crash || _fail "copy failed"
+	$replay --replay $dir/crash --start-entry $replayed \
+		--limit $(($2 - replayed)) --start-sector $log_first \
+		--end-sector $log_last >> $seqres.full || _fail "replay failed"
+
+	echo "=== $what ===" >> $seqres.full
+	# If recovery had to skip an overwritten tail, the log can look dirty
+	# after the first mount. Mount again before the final check.
+	for ((i = 0; i < 2; i++)); do
+		if ! _mount $(_common_dev_mount_options -o loop) $dir/crash \
+				$mnt >> $seqres.full 2>&1; then
+			echo "mount failed: $what"
+			return
+		fi
+		unmount_image
+		$XFS_REPAIR_PROG -n -f $dir/crash > $tmp.repair 2>&1
+		ret=$?
+		cat $tmp.repair >> $seqres.full
+		grep -q "valuable metadata changes in a log" $tmp.repair || \
+			break
+	done
+	[ $ret -eq 0 ] || echo "xfs_repair failed: $what"
+}
+
+replayed=0
+states=0
+moved=0
+flush=
+old_tail=
+new_tail=
+other=0
+while read entry pos sector size flags; do
+	if (( flags & flush_flag )); then
+		[ -n "$new_tail" ] && moved=$((moved + 1))
+		if [[ -n "$flush" && -n "$new_tail" && $other -eq 1 ]]; then
+			check_state $flush $entry $old_tail $new_tail
+			states=$((states + 1))
+			[ $states -ge $max_states ] && break
+		fi
+		# Only states of the mounted file system
+		(( entry > mounted )) && flush=$entry
+		old_tail=${new_tail:-$old_tail}
+		new_tail=
+		other=0
+	fi
+	(( size == 0 || flags & (discard_flag | mark_flag) )) && continue
+	if (( sector < log_first || sector > log_last )); then
+		other=1
+		continue
+	fi
+	tail=$(record_tail $pos)
+	if [ -n "$tail" ] && [[ "$tail" > "${new_tail:-$old_tail}" ]]; then
+		new_tail=$tail
+	fi
+done < $tmp.entries
+
+echo "checked $states states, $moved intervals with a new tail" >> $seqres.full
+[ $states -eq 0 ] && _notrun "the log tail did not move between two flushes"
+
+echo "Silence is golden"
+status=0
+exit
diff --git a/tests/xfs/842.out b/tests/xfs/842.out
new file mode 100644
index 0000000..643d052
--- /dev/null
+++ b/tests/xfs/842.out
@@ -0,0 +1,2 @@
+QA output created by 842
+Silence is golden

---
base-commit: 51346b3cce8c5a8b60b1ad890fa8773b558d0369
change-id: 20261224-xfs-log-tail-test-51373828d453

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

