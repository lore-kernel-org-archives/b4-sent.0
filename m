From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:42 +0900
Subject: [PATCH 12/12] xfs: compute the rt bitmap inode size in 64 bits in
 growfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-12-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=2567;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=rAR3u8fRLufmNQhUzY+7FAKaSeeWU7YDMS8XxJ1C7Pc=;
 b=v1oWTKQkeGzJCXsyG1ZO3xgPcAyQcXU/didddLNoKCVipokxljudyght90sD038AujnupnvYG
 YiBXGPOltBJCDLQOB8AprZ6jC02UgkmpbXMQCq3DWAocmoJvixT06av
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The size of the rt bitmap inode is a product of two 32-bit values, so it
wraps at 4GiB. Without rtgroups that is 128TiB of 4KiB rt extents. The
next growfs takes the wrapped size for the old one and zeroes the bitmap
blocks above it, so the free space in them is lost.

Compute the size in 64 bits, also in xfs_rtbitmap_create() for mkfs.
Take the old block count from the superblock, because the wrapped size
can already be on disk.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Cc: <stable@vger.kernel.org> # v2.6.12
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/libxfs/xfs_rtbitmap.c | 2 +-
 fs/xfs/xfs_rtalloc.c         | 7 ++++---
 2 files changed, 5 insertions(+), 4 deletions(-)

diff --git a/fs/xfs/libxfs/xfs_rtbitmap.c b/fs/xfs/libxfs/xfs_rtbitmap.c
index 7fbfca2a5e..99f8b1942c 100644
--- a/fs/xfs/libxfs/xfs_rtbitmap.c
+++ b/fs/xfs/libxfs/xfs_rtbitmap.c
@@ -1490,7 +1490,7 @@ xfs_rtbitmap_create(
 {
 	struct xfs_mount	*mp = rtg_mount(rtg);
 
-	ip->i_disk_size = mp->m_sb.sb_rbmblocks * mp->m_sb.sb_blocksize;
+	ip->i_disk_size = XFS_FSB_TO_B(mp, mp->m_sb.sb_rbmblocks);
 	if (init && !xfs_has_rtgroups(mp)) {
 		ip->i_diflags |= XFS_DIFLAG_NEWRTBM;
 		inode_set_atime(VFS_I(ip), 0, 0);
diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index 870e0a12f5..fb41f339b9 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -1018,7 +1018,7 @@ xfs_growfs_rt_bmblock(
 	 * the incore size so that inode inactivation won't punch what it thinks
 	 * are "posteof" blocks.
 	 */
-	rbmip->i_disk_size = nmp->m_sb.sb_rbmblocks * nmp->m_sb.sb_blocksize;
+	rbmip->i_disk_size = XFS_FSB_TO_B(mp, nmp->m_sb.sb_rbmblocks);
 	i_size_write(VFS_I(rbmip), rbmip->i_disk_size);
 	xfs_trans_log_inode(args.tp, rbmip, XFS_ILOG_CORE);
 
@@ -1171,7 +1171,6 @@ xfs_growfs_rt_alloc_blocks(
 	xfs_extlen_t		*nrbmblocks)
 {
 	struct xfs_mount	*mp = rtg_mount(rtg);
-	struct xfs_inode	*rbmip = rtg_bitmap(rtg);
 	struct xfs_inode	*rsumip = rtg_summary(rtg);
 	xfs_extlen_t		orbmblocks = 0;
 	xfs_extlen_t		orsumblocks = 0;
@@ -1203,8 +1202,10 @@ xfs_growfs_rt_alloc_blocks(
 		/*
 		 * Get the old block counts for bitmap and summary inodes.
 		 * These can't change since other growfs callers are locked out.
+		 * Older kernels and mkfs can leave a wrapped size in the bitmap
+		 * inode, so don't rely on it.
 		 */
-		orbmblocks = XFS_B_TO_FSB(mp, rbmip->i_disk_size);
+		orbmblocks = mp->m_sb.sb_rbmblocks;
 		orsumblocks = XFS_B_TO_FSB(mp, rsumip->i_disk_size);
 	}
 

-- 
2.43.0

