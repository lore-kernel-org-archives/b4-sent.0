From: Daejun Park <daejun7.park@samsung.com>
Date: Mon, 21 Dec 2026 17:27:36 +0900
Subject: [PATCH v2] xfs: punch delalloc blocks past EOF before mapping a
 pNFS layout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-xfs-pnfs-delalloc-eof-v2-1-a6448b23eb5d@samsung.com>
X-B4-Tracking: v=1; b=H4sIAPfiKGsC/4WNQQqDMBBFryKz7hSTkohd9R7FRYwTDWgimTZYx
 Ls39QLdfHgf/vs7MCVPDPdqh0TZs4+hgLxUYCcTRkI/FAZZSy2E1Lg5xjWUGGg28xwtUnTYqP4
 mdW3I9hbKdk3k/HZ6n13hyfMrps95k8Wv/WfMAgWquh2ob1ojlXqwWfgdxquNC3THcXwB8TTei
 bwAAAA=
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: "Darrick J. Wong" <djwong@kernel.org>, Dave Chinner <dgc@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Chuck Lever <cel@kernel.org>, 
 Jeff Layton <jlayton@kernel.org>, linux-nfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797841655; l=3390;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=JsDPam6KvlaWJ30EOVIn/wJS6n26HTIVBJn4X+9JYKg=;
 b=k4q18iFhZ5HqiCNFry7m8ZVRWZ/WtfqKmvV6Rs/xbiRA5Ds6cbvUZ1jcI+kNG1KcdpmHO86Vb
 7cKDJrI702fBF08muUc0kK6RnWsPfNpkPbI0pvOGVT6z67eNKh0GSA/
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writeback on fragmented free space can leave speculative preallocation
past EOF as delalloc. A LAYOUTGET over it warns in nfsd and fails. A
LAYOUTCOMMIT beyond it moves EOF past it. Reclaiming the inode then
leaks the reservation, and the free block count on disk stays too low
after a clean unmount. XFS_DEBUG kernels assert in both cases.

Wait for direct I/O to settle i_size, then punch these blocks before the
lookup. Also clear the eofblocks tag of preallocated and append-only
files, as xfs_free_eofblocks() does.

Fixes: 527851124d10 ("xfs: implement pNFS export operations")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Changes in v2:
 - Wait for direct I/O after taking the iolock (Christoph).
 - Clear the eofblocks tag after the punch (Christoph), but only for
   preallocated and append-only files. With the tag cleared for all
   files, XFS_IOC_FREE_EOFBLOCKS left 512 KiB allocated past EOF.
 - Rebase to for-next, and describe the effect without XFS_DEBUG.

Tested with pynfs on XFS_DEBUG: a LAYOUTGET over the delalloc blocks no
longer asserts, and xfs_repair -n no longer finds sb_fdblocks 132 blocks
too low after a LAYOUTCOMMIT past them. pynfs and fstests over pNFS show
no new failures. generic/075, 112 and 127 fail with NFSv4.2 either way,
and pass with two NFS client fixes that are not in this tree.
---
 fs/xfs/xfs_pnfs.c | 25 +++++++++++++++++++++++++
 1 file changed, 25 insertions(+)

diff --git a/fs/xfs/xfs_pnfs.c b/fs/xfs/xfs_pnfs.c
index de7b8ac884f..e77c24ed69b 100644
--- a/fs/xfs/xfs_pnfs.c
+++ b/fs/xfs/xfs_pnfs.c
@@ -11,6 +11,8 @@
 #include "xfs_inode.h"
 #include "xfs_trans.h"
 #include "xfs_bmap.h"
+#include "xfs_bmap_util.h"
+#include "xfs_icache.h"
 #include "xfs_iomap.h"
 #include "xfs_pnfs.h"
 #include <linux/exportfs_block.h>
@@ -159,6 +161,9 @@ xfs_fs_map_blocks(
 	 */
 	xfs_ilock(ip, XFS_IOLOCK_EXCL | XFS_MMAPLOCK_EXCL);
 
+	/* Wait on dio to ensure i_size has settled. */
+	inode_dio_wait(inode);
+
 	/*
 	 * We can't export inodes residing on the realtime device.  The realtime
 	 * device doesn't have a UUID to identify it, so the client has no way
@@ -192,6 +197,26 @@ xfs_fs_map_blocks(
 	if (WARN_ON_ONCE(error))
 		goto out_unlock;
 
+	/*
+	 * Writeback stops allocating a delalloc extent once the page it writes
+	 * is covered, so speculative preallocation past EOF can stay delalloc.
+	 * Delalloc past EOF never holds data. Punch all of it, as
+	 * xfs_free_eofblocks() does for preallocated files, so that neither a
+	 * layout nor the LAYOUTCOMMIT of its blocks has to deal with it.
+	 */
+	if (ip->i_delayed_blks)
+		xfs_bmap_punch_delalloc_range(ip, XFS_DATA_FORK,
+				round_up(XFS_ISIZE(ip), mp->m_sb.sb_blocksize),
+				LLONG_MAX, NULL);
+
+	/*
+	 * Preallocated and append-only files keep their allocated blocks past
+	 * EOF, so blockgc has nothing left to free in them. In other files it
+	 * may.
+	 */
+	if (ip->i_diflags & (XFS_DIFLAG_PREALLOC | XFS_DIFLAG_APPEND))
+		xfs_inode_clear_eofblocks_tag(ip);
+
 	end_fsb = XFS_B_TO_FSB(mp, (xfs_ufsize_t)offset + length);
 	offset_fsb = XFS_B_TO_FSBT(mp, offset);
 

---
base-commit: 22d6f14a698a1c2d5cc96be523c466e928016272
change-id: 20261126-xfs-pnfs-delalloc-eof-75b3260aecbc

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

