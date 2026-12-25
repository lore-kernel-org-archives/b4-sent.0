From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:18:21 +0900
Subject: [PATCH fstests 4/6] xfs: test realtime growfs with realtime groups
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-test-v1-4-8a91d7182578@samsung.com>
References: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: linux-xfs@vger.kernel.org, "Darrick J. Wong" <djwong@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Dave Chinner <dgc@kernel.org>, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157897; l=4667;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=zNE0eSNQd85Bv25gXKgeiv9vfKY9OAkpgPQiM97FUBQ=;
 b=nWTJcD23av2F65F3Hvy6JWkj/0l74lUu0k8pBuyzBZryb4OMODkQQBS9F0X+6MsdHS59Xgy4K
 ANjWEunnHrwA5BgUoDVgIJOMpSsCG7Azei58qAcL2cUdu90YO2TBRdj
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a broken kernel, growfs with realtime groups can

- return success although the group count does not fit into 32 bits,

- access memory past the end of the rt summary cache, if the new group
  is smaller than the others (KASAN reports it),

- give up the metadata btree reservation, if there is no space for a
  larger one,

- add an empty group for less than one rt extent.

Test these four cases.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 tests/xfs/849     | 86 +++++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/xfs/849.out |  2 ++
 2 files changed, 88 insertions(+)

diff --git a/tests/xfs/849 b/tests/xfs/849
new file mode 100755
index 0000000..4ce3b88
--- /dev/null
+++ b/tests/xfs/849
@@ -0,0 +1,86 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Samsung Electronics Co., Ltd. All Rights Reserved.
+#
+# FS QA Test No. 849
+#
+# Grow a realtime section that has realtime groups: to 2^32 groups, by a group
+# that is smaller than the others, with little free space, and by one group and
+# less than one rt extent.
+#
+. ./common/preamble
+_begin_fstest auto quick realtime growfs dangerous
+
+_cleanup()
+{
+	cd /
+	_xfs_rtloop_destroy
+	rm -rf $tmp.*
+}
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: size the rt summary cache for the whole bitmap in growfs"
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: grow the realtime section by whole rt extents"
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: check the new rtgroup count in 64 bits in growfs"
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: keep the metadata btree reservation if it can't be resized"
+
+_require_test
+_require_loop
+_require_command "$XFS_GROWFS_PROG" xfs_growfs
+_require_fs_space $TEST_DIR $((1024 * 1024))	# 1GiB in KiB units
+
+echo "Silence is golden"
+
+# Grow to 2^32 groups. The group count in the superblock has 32 bits.
+_xfs_rtloop_mount 1g 32t -b size=4k -m metadir=1 -r size=16k,rgsize=8k || \
+	_notrun "cannot mount a 32TiB realtime device with realtime groups"
+$XFS_GROWFS_PROG -R $((1 << 33)) $rtloop_mnt >> $seqres.full 2>&1 && \
+	echo "growfs to 2^32 groups succeeded"
+
+# Add a group that is smaller than the first one and allocate all of it. The
+# first allocation of a file starts in the next group each time. The second file
+# does not fit in the new group, so the allocator looks at every bitmap block
+# there. A broken kernel accesses memory past the end of the rt summary cache,
+# which needs a memory checker like KASAN to see. falloc does not work with
+# reflink if always_cow is set.
+_xfs_rtloop_mount 1g 4648m -b size=4k -m metadir=1,reflink=0 \
+		-r size=4g,rgsize=4g || \
+	_fail "cannot mount the filesystem with a large group"
+$XFS_GROWFS_PROG -r $rtloop_mnt >> $seqres.full
+for i in 1 2; do
+	$XFS_IO_PROG -f -R -c "falloc 0 600m" $rtloop_mnt/$i
+done
+# The new group is 552m and starts at sector 8388608.
+$XFS_IO_PROG -c "bmap" $rtloop_mnt/2 | grep -q ": 8388608\.\.9519103$" || \
+	echo "the second file did not fill the new group"
+
+# Grow when the free space is too small for the larger reservation of the
+# realtime rmap btrees. A broken kernel then also gives up the old reservation,
+# and the free space grows.
+_xfs_rtloop_mount 1g 16g -b size=4k -m metadir=1,reflink=0 \
+		-r size=1g,rgsize=256m || \
+	_fail "cannot mount the filesystem with four groups"
+free=$(stat -f -c %f $rtloop_mnt)
+$XFS_IO_PROG -f -c "falloc 0 $(((free - 25600) * 4))k" $rtloop_mnt/a
+before=$(stat -f -c %f $rtloop_mnt)
+$XFS_GROWFS_PROG -r $rtloop_mnt >> $seqres.full
+after=$(stat -f -c %f $rtloop_mnt)
+echo "free blocks: $before before growfs, $after after" >> $seqres.full
+test $after -le $before || echo "growfs freed $((after - before)) blocks"
+
+# Grow by one group and less than one rt extent. A broken kernel also adds an
+# empty group, and the superblock counts too many free extents.
+_xfs_rtloop_mount 1g 2g -b size=4k -m metadir=1 \
+		-r size=1g,rgsize=512m,extsize=8k || \
+	_fail "cannot mount the filesystem with small groups"
+$XFS_GROWFS_PROG -R 393217 $rtloop_mnt 2>&1 >> $seqres.full
+rtblocks=$(_xfs_statfs_field $rtloop_mnt geom.rtblocks)
+test "$rtblocks" = 393216 || echo "expected 393216 blocks, found $rtblocks"
+_unmount $rtloop_mnt
+_check_xfs_filesystem $rtloop_data none $rtloop_rt
+
+# success, all done
+_exit 0
diff --git a/tests/xfs/849.out b/tests/xfs/849.out
new file mode 100644
index 0000000..beb08d9
--- /dev/null
+++ b/tests/xfs/849.out
@@ -0,0 +1,2 @@
+QA output created by 849
+Silence is golden

-- 
2.43.0

