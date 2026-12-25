From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:18:22 +0900
Subject: [PATCH fstests 5/6] xfs: test shutdown while growfs adds a
 realtime group
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-test-v1-5-8a91d7182578@samsung.com>
References: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: linux-xfs@vger.kernel.org, "Darrick J. Wong" <djwong@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Dave Chinner <dgc@kernel.org>, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157897; l=3169;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=Dni20H9ruvFXiYcKXChg+DHy9T9CbQOk1VV5x7/IaPM=;
 b=XUOJWZghqWSVCbMGzJL4nobr/DWpo+lSFBuIKT/tiUZ/b6ePwJ9ek6NlO/m+xBrr27i8ZKBU9
 sNldB0Am9VdCZUi/Tz9mT+vqeglCC+8IOueNRV6n0RDDus3HOWdLhoQ
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

growfs adds a realtime group in many transactions, and the superblock
counts the group after the first one. Shut down the filesystem after
that. A broken kernel frees the group anyway. Unmount can then crash.

The test asks the kernel for the group, because an unmount that skips
missing groups does not crash.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 tests/xfs/848     | 67 +++++++++++++++++++++++++++++++++++++++++++++++++++++++
 tests/xfs/848.out |  2 ++
 2 files changed, 69 insertions(+)

diff --git a/tests/xfs/848 b/tests/xfs/848
new file mode 100755
index 0000000..3233ce9
--- /dev/null
+++ b/tests/xfs/848
@@ -0,0 +1,67 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Samsung Electronics Co., Ltd. All Rights Reserved.
+#
+# FS QA Test No. 848
+#
+# Shut down the filesystem while growfs adds a realtime group. The superblock
+# counts the group after the first of many transactions. A broken kernel frees
+# the group anyway when growfs fails. Unmount can then crash.
+#
+. ./common/preamble
+_begin_fstest auto quick realtime growfs shutdown dangerous
+
+_cleanup()
+{
+	cd /
+	test -n "$growfs_pid" && wait $growfs_pid
+	_xfs_rtloop_destroy
+	rm -rf $tmp.*
+}
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: keep an rtgroup that the superblock counts when growfs fails"
+
+_require_test
+_require_loop
+_require_command "$XFS_GROWFS_PROG" xfs_growfs
+_require_fs_space $TEST_DIR $((1024 * 1024))	# 1GiB in KiB units
+
+echo "Silence is golden"
+
+_xfs_rtloop_mount 1g 512g -b size=4k -m metadir=1 \
+		-r size=256g,rgsize=256g || \
+	_notrun "cannot mount a filesystem with realtime groups"
+
+$XFS_GROWFS_PROG -r $rtloop_mnt > $tmp.growfs 2>&1 &
+growfs_pid=$!
+rtblocks=67108864
+while test "$rtblocks" = 67108864 && test -n "$(jobs -r)"; do
+	rtblocks=$(_xfs_statfs_field $rtloop_mnt geom.rtblocks)
+done
+
+# Check that the kernel still has the new group when growfs has failed. The
+# directory cannot be opened after the shutdown, so the same xfs_io does this.
+# With an unknown terminal, xfs_io can print a complaint of libedit.
+{
+	echo "shutdown"
+	while kill -0 $growfs_pid 2> /dev/null; do sleep 0.1; done
+	echo "rginfo -r 1"
+} | TERM=dumb $XFS_IO_PROG -x $rtloop_mnt >> $seqres.full
+wait $growfs_pid
+cat $tmp.growfs >> $seqres.full
+
+# growfs prints the new size even if it fails. The bug needs a group that is
+# only partly added.
+rtblocks=$(sed -n 's/^realtime blocks changed from 67108864 to //p' $tmp.growfs)
+test "$rtblocks" = 134217728 && \
+	_notrun "growfs added the whole group before the shutdown"
+test -n "$rtblocks" || echo "growfs did not add a group"
+
+_unmount $rtloop_mnt
+
+# Do not check the filesystem here. After log recovery the superblock might not
+# count the new group although its inodes exist, and xfs_repair reports them.
+
+# success, all done
+_exit 0
diff --git a/tests/xfs/848.out b/tests/xfs/848.out
new file mode 100644
index 0000000..23f6740
--- /dev/null
+++ b/tests/xfs/848.out
@@ -0,0 +1,2 @@
+QA output created by 848
+Silence is golden

-- 
2.43.0

