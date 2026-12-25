From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:18:19 +0900
Subject: [PATCH fstests 2/6] common/xfs: add helpers to mount a realtime
 filesystem on loop devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-test-v1-2-8a91d7182578@samsung.com>
References: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: linux-xfs@vger.kernel.org, "Darrick J. Wong" <djwong@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Dave Chinner <dgc@kernel.org>, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157897; l=6216;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=Dxa2uP7jbjWAcET1VdBBBPM8zMjZ79Y7cGYGRUqZ8dc=;
 b=l0DavcGMpdG99E3OW5/kkSKCmfUeN4fA76Ea/68dhEZVMX8MHJoxGY32LzJthGgDGICoU4z3q
 ziOAu3ztKxlD9ZbHxCnuKGXdk43q7CMOw0MeVJIrJFdN7/vlFuxq4FS
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some realtime tests need a fixed geometry or a device that is larger
than SCRATCH_RTDEV. Add helpers that format and mount a realtime
filesystem on two sparse files in TEST_DIR. They ignore MKFS_OPTIONS
and MOUNT_OPTIONS.

Use them in xfs/185, which left a file in TEST_DIR.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 common/xfs    | 44 ++++++++++++++++++++++++++++++++++++++++++++
 tests/xfs/185 | 45 ++++++++++++++-------------------------------
 2 files changed, 58 insertions(+), 31 deletions(-)

diff --git a/common/xfs b/common/xfs
index d569566..abf3738 100644
--- a/common/xfs
+++ b/common/xfs
@@ -2041,6 +2041,50 @@ _require_xfs_parent()
 	_scratch_unmount
 }
 
+# Make an XFS filesystem with a realtime device on two loop devices in $TEST_DIR
+# and mount it. This sets rtloop_mnt, rtloop_data and rtloop_rt. It ignores
+# MKFS_OPTIONS and MOUNT_OPTIONS because they might not work with the geometry.
+#
+# $1: size of the data device, $2: size of the realtime device, the rest: mkfs
+# options. Returns an error if any step fails. Each call removes the filesystem
+# of the previous one. Call _xfs_rtloop_destroy in _cleanup.
+_xfs_rtloop_mount()
+{
+	local data_img=$TEST_DIR/$seq.data
+	local rt_img=$TEST_DIR/$seq.rt
+
+	_xfs_rtloop_destroy || return 1
+
+	rtloop_mnt=$TEST_DIR/$seq.mnt
+	mkdir $rtloop_mnt || return 1
+	truncate -s $1 $data_img && truncate -s $2 $rt_img || return 1
+	shift 2
+	rtloop_data=$(_create_loop_device $data_img) || return 1
+	rtloop_rt=$(_create_loop_device $rt_img) || return 1
+
+	$MKFS_XFS_PROG -K -r rtdev=$rtloop_rt "$@" $rtloop_data \
+		>> $seqres.full 2>&1 || return 1
+	_mount -o rtdev=$rtloop_rt $rtloop_data $rtloop_mnt \
+		>> $seqres.full 2>&1
+}
+
+# Returns an error if the filesystem is still mounted. This looks up the loop
+# devices by file because a test can stop before it knows their names.
+_xfs_rtloop_destroy()
+{
+	local mnt=$TEST_DIR/$seq.mnt
+	local img dev
+
+	$UMOUNT_PROG $mnt &> /dev/null
+	for img in $TEST_DIR/$seq.data $TEST_DIR/$seq.rt; do
+		for dev in $(losetup -n -O NAME -j $img 2> /dev/null); do
+			losetup -d $dev
+		done
+		rm -f $img
+	done
+	rm -fd $mnt
+}
+
 # Extract a statfs attribute of the given mounted XFS filesystem.
 _xfs_statfs_field()
 {
diff --git a/tests/xfs/185 b/tests/xfs/185
index a224e9f..564bd0f 100755
--- a/tests/xfs/185
+++ b/tests/xfs/185
@@ -22,11 +22,7 @@ _cleanup()
 {
 	cd /
 	rm -r -f $tmp.*
-	umount $SCRATCH_MNT
-	test -n "$ddloop" && _destroy_loop_device "$ddloop"
-	test -n "$rtloop" && _destroy_loop_device "$rtloop"
-	test -n "$ddfile" && rm -f "$ddfile"
-	test -n "$rtfile" && rm -f "$rtfile"
+	_xfs_rtloop_destroy
 }
 
 _require_test
@@ -36,48 +32,35 @@ _require_xfs_io_command "fpunch"
 _require_xfs_io_command "fsmap"
 
 # Synthesize data and rt volumes that as needed to trigger the bug
-ddfile=$TEST_DIR/data
-rtfile=$TEST_DIR/rt
-rm -f "$rtfile" "$ddfile"
-
 ddsize="$((100 * 1048576))"
 rtsize="$((200 * 1048576))"
 
-$XFS_IO_PROG -f -c "truncate $ddsize" $ddfile
-$XFS_IO_PROG -f -c "truncate $rtsize" $rtfile
-ddloop="$(_create_loop_device $ddfile)"
-rtloop="$(_create_loop_device $rtfile)"
-
-test -z "$ddloop" && _fail "Could not create data loop device"
-test -z "$rtloop" && _fail "Could not create rt loop device"
+_xfs_rtloop_mount $ddsize $rtsize || \
+	_notrun "mount with injected rt device failed"
 
 # dataloop must have a smaller device number than rtloop because fsmap sorts
 # the output by device number. stat prints the numbers in hex.
-ddmajor=$((0x$(stat -c '%t' "$ddloop")))
-rtmajor=$((0x$(stat -c '%t' "$rtloop")))
+ddmajor=$((0x$(stat -c '%t' "$rtloop_data")))
+rtmajor=$((0x$(stat -c '%t' "$rtloop_rt")))
 test $ddmajor -le $rtmajor || \
 	_notrun "Data loopdev major $ddmajor larger than rt major $rtmajor"
 
-ddminor=$((0x$(stat -c '%T' "$ddloop")))
-rtminor=$((0x$(stat -c '%T' "$rtloop")))
+ddminor=$((0x$(stat -c '%T' "$rtloop_data")))
+rtminor=$((0x$(stat -c '%T' "$rtloop_rt")))
 test $ddminor -le $rtminor || \
 	_notrun "Data loopdev minor $ddminor larger than rt minor $rtminor"
 
-$MKFS_XFS_PROG -r rtdev=$rtloop $ddloop  >> $seqres.full
-mount -o rtdev=$rtloop $ddloop $SCRATCH_MNT >> $seqres.full || \
-	_notrun "mount with injected rt device failed"
-
 # Create a file that we'll use to seed fsmap entries for the rt device,
 # and force the root directory to create only data device files
-rtfile="$SCRATCH_MNT/rtfile"
+rtfile="$rtloop_mnt/rtfile"
 $XFS_IO_PROG -R -f -c 'stat -v' $rtfile | grep -q 'fsxattr.*xflags.*realtime' || \
 	_notrun "could not create realtime file"
-$XFS_IO_PROG -c 'chattr -t' $SCRATCH_MNT
+$XFS_IO_PROG -c 'chattr -t' $rtloop_mnt
 rtextsize="$(stat -c '%o' $rtfile)"
 
 # Make sure the data device is smaller than the rt device by at least a few
 # realtime extents.
-ddbytes="$(stat -f -c '%S * %b' $SCRATCH_MNT | bc)"
+ddbytes="$(stat -f -c '%S * %b' $rtloop_mnt | bc)"
 rtbytes="$(stat -f -c '%S * %b' $rtfile | bc)"
 
 test "$ddbytes" -lt "$((rtbytes + (10 * rtextsize) ))" || \
@@ -95,9 +78,9 @@ $XFS_IO_PROG -c "falloc 0 $((alloc_rtx * rtextsize))" $rtfile
 # log a bunch of geometry data to the full file for debugging
 echo "rtbytes $rtbytes rtfreebytes $rtfreebytes rtextsize $rtextsize" >> $seqres.full
 echo "allocrtx $alloc_rtx falloc $((alloc_rtx * rtextsize))" >> $seqres.full
-$XFS_IO_PROG -c statfs $SCRATCH_MNT >> $seqres.full
+$XFS_IO_PROG -c statfs $rtloop_mnt >> $seqres.full
 
-total_rtx=$(_xfs_statfs_field $SCRATCH_MNT geom.rtextents)
+total_rtx=$(_xfs_statfs_field $rtloop_mnt geom.rtextents)
 expected_end="$(( (total_rtx * rtextsize - 1) / 512 ))"
 
 # Print extent mapping of rtfile in format:
@@ -169,10 +152,10 @@ END {
 }'
 
 $XFS_IO_PROG -c 'bmap -elpv' $rtfile >> $seqres.full
-$XFS_IO_PROG -c 'fsmap' $SCRATCH_MNT >> $seqres.full
+$XFS_IO_PROG -c 'fsmap' $rtloop_mnt >> $seqres.full
 
 fsmap() {
-	$XFS_IO_PROG -c 'fsmap' $SCRATCH_MNT | \
+	$XFS_IO_PROG -c 'fsmap' $rtloop_mnt | \
 		grep -v 'EXT:' | \
 		tr ':.[]' '    ' | \
 		while read junk major minor physoff physend junk; do

-- 
2.43.0

