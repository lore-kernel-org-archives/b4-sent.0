From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:18:20 +0900
Subject: [PATCH fstests 3/6] xfs: test the superblocks after a realtime
 growfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-test-v1-3-8a91d7182578@samsung.com>
References: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: linux-xfs@vger.kernel.org, "Darrick J. Wong" <djwong@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Dave Chinner <dgc@kernel.org>, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157897; l=2530;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=RYNlN0gAXTWoRjnxhscYD79zalxki7LWRwCyY91Sz6c=;
 b=HiLQPNdVoWr45qpIs15U1plaD7w4C6IyN3aE/AAQ0SR+4bho/SA9kQHjLdZyuI8PEE8XoqOdF
 NEewkpfVRDNAoIaaF4GH/Gk3ZxK2wbZXYmydog5hiZ33WEu/RGuoiOo
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A broken kernel does not round the new size down to whole rt extents,
and shuts down the filesystem.

A crash after growfs can also leave the new size only in the secondary
superblocks. Test this, too.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 tests/xfs/847     | 53 +++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/xfs/847.out |  2 ++
 2 files changed, 55 insertions(+)

diff --git a/tests/xfs/847 b/tests/xfs/847
new file mode 100755
index 0000000..eab8d9c
--- /dev/null
+++ b/tests/xfs/847
@@ -0,0 +1,53 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Samsung Electronics Co., Ltd. All Rights Reserved.
+#
+# FS QA Test No. 847
+#
+# Grow the realtime section by less than one rt extent. growfs has to round the
+# new size down to whole rt extents. Then check that the superblocks agree after
+# a crash that follows a growfs.
+#
+. ./common/preamble
+_begin_fstest auto quick realtime growfs shutdown
+
+_cleanup()
+{
+	cd /
+	_xfs_rtloop_destroy
+	rm -rf $tmp.*
+}
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: grow the realtime section by whole rt extents"
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: force the log before rt growfs updates the secondary superblocks"
+
+_require_test
+_require_loop
+_require_command "$XFS_GROWFS_PROG" xfs_growfs
+_require_fs_space $TEST_DIR $((1024 * 1024))	# 1GiB in KiB units
+
+echo "Silence is golden"
+
+_xfs_rtloop_mount 1g 1g -b size=4k -r size=100m,extsize=64k || \
+	_notrun "cannot mount a filesystem with a realtime device"
+
+# The old size is 25600 blocks.
+$XFS_GROWFS_PROG -R 25601 $rtloop_mnt 2>&1 >> $seqres.full
+rtblocks=$(_xfs_statfs_field $rtloop_mnt geom.rtblocks)
+test "$rtblocks" = 25600 || echo "expected 25600 blocks, found $rtblocks"
+
+# After log recovery, a broken kernel has the new size only in the secondary
+# superblocks.
+_xfs_rtloop_mount 1g 200m -b size=4k -r size=100m || \
+	_fail "cannot mount the second filesystem"
+$XFS_GROWFS_PROG -r $rtloop_mnt 2>&1 >> $seqres.full
+$XFS_IO_PROG -x -c shutdown $rtloop_mnt
+_unmount $rtloop_mnt
+_mount -o rtdev=$rtloop_rt $rtloop_data $rtloop_mnt
+_unmount $rtloop_mnt
+_check_xfs_filesystem $rtloop_data none $rtloop_rt
+
+# success, all done
+_exit 0
diff --git a/tests/xfs/847.out b/tests/xfs/847.out
new file mode 100644
index 0000000..b7041db
--- /dev/null
+++ b/tests/xfs/847.out
@@ -0,0 +1,2 @@
+QA output created by 847
+Silence is golden

-- 
2.43.0

