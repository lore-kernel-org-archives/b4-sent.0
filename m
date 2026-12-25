From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:18:23 +0900
Subject: [PATCH fstests 6/6] xfs: test realtime growfs with a too large rt
 extent size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-test-v1-6-8a91d7182578@samsung.com>
References: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: linux-xfs@vger.kernel.org, "Darrick J. Wong" <djwong@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Dave Chinner <dgc@kernel.org>, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157897; l=2531;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=l/hbd07MMHC0FXt5cbbkFwOGYHQdavlw53+bZMBIb30=;
 b=/g43Buyzs1MPHlf0IXHGzBkko8WiikK8wxQ84oyWPOuslgltJNLXENF3gzjow+MUiL4CMjZuZ
 GgewNykPp2bC/lKNkIgOvtgCTd+RHrwdZPRum/wjEH6QjW98jZlrH7l
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

growfs can set the rt extent size when it adds the realtime section. A
large extent size can make the realtime groups bigger than the maximum.
A broken kernel shuts down the filesystem and cannot mount it again.

Also check that growfs accepts the largest extent size that fits.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 tests/xfs/843     | 44 ++++++++++++++++++++++++++++++++++++++++++++
 tests/xfs/843.out |  2 ++
 2 files changed, 46 insertions(+)

diff --git a/tests/xfs/843 b/tests/xfs/843
new file mode 100755
index 0000000..0d85a87
--- /dev/null
+++ b/tests/xfs/843
@@ -0,0 +1,44 @@
+#! /bin/bash
+# SPDX-License-Identifier: GPL-2.0
+# Copyright (c) 2026 Samsung Electronics Co., Ltd. All Rights Reserved.
+#
+# FS QA Test No. 843
+#
+# Set the rt extent size when growfs adds the realtime section. mkfs fixes the
+# number of rt extents in a realtime group even without a realtime section, so
+# growfs has to refuse an extent size that makes the groups too large.
+#
+. ./common/preamble
+_begin_fstest auto quick realtime growfs
+
+_fixed_by_kernel_commit xxxxxxxxxxxx \
+	"xfs: check the rtgroup size when growfs sets the rt extent size"
+
+_require_external_realtime_device
+_require_non_zoned_device $SCRATCH_RTDEV
+_require_xfs_scratch_metadir
+_require_command "$XFS_GROWFS_PROG" xfs_growfs
+
+echo "Silence is golden"
+
+# Format without a realtime section. A group has 2^24 rt extents and can have up
+# to 2^31 - 1 blocks, so the largest extent size is 127 blocks. Reflink needs an
+# rt extent size of one block, so turn it off.
+SCRATCH_RTDEV="" _scratch_mkfs -m metadir=1,reflink=0 \
+		-r rgsize=1t,extsize=64k >> $seqres.full 2>&1 || \
+	_fail "mkfs failed"
+_scratch_mount
+
+# The extent size is one block too large. A broken kernel shuts down the
+# filesystem and cannot mount it again.
+$XFS_GROWFS_PROG -r -e 128 $SCRATCH_MNT >> $seqres.full 2>&1
+_scratch_cycle_mount
+
+# The largest extent size works. This also shows that growfs refused the other
+# one because of its size.
+$XFS_GROWFS_PROG -r -e 127 $SCRATCH_MNT 2>&1 >> $seqres.full
+extsize=$(_xfs_statfs_field $SCRATCH_MNT geom.rtextsize)
+test "$extsize" = 127 || echo "expected extent size 127, found $extsize"
+
+# success, all done
+_exit 0
diff --git a/tests/xfs/843.out b/tests/xfs/843.out
new file mode 100644
index 0000000..87c1350
--- /dev/null
+++ b/tests/xfs/843.out
@@ -0,0 +1,2 @@
+QA output created by 843
+Silence is golden

-- 
2.43.0

