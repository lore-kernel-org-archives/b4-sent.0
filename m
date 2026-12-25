From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:35 +0900
Subject: [PATCH 05/12] xfs: raise rtg_extents under the bitmap lock in
 growfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-5-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=2585;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=niLweobfxq24DsrDunoSX+b1nFs3md3wnVMmiMTadsQ=;
 b=a4rgySnsFTbmOfD3O18qnKtbs+R0ScYGRVZZIItR8ICxtgEFPCFL3WGGAnx0fuEKyzGJh7pQB
 H0q+mxP0SYgACQNEfv7ne5wrEqJvObGVL8BBdfBb3gCtamYMtVRPedW
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

growfs raises rtg_extents before it takes the bitmap lock. Without
rtgroups, an allocation or free can then look for free space beyond
sb_rbmblocks. It fails with -EFSCORRUPTED and can shut down the
filesystem. xfs/610 hits this in some runs.

Raise it under the lock. A later failure shuts down the filesystem, so
growfs doesn't have to reset rtg_extents.

Fixes: e3088ae2dcae ("xfs: move RT bitmap and summary information to the rtgroup")
Cc: <stable@vger.kernel.org> # v6.13
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_rtalloc.c | 26 ++++++++++----------------
 1 file changed, 10 insertions(+), 16 deletions(-)

diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index 92f334cafd..8eb9466eee 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -982,19 +982,13 @@ xfs_growfs_rt_bmblock(
 	xfs_rtbxlen_t		freed_rtx;
 	int			error;
 
-	/*
-	 * Calculate new sb and mount fields for this round.  Also ensure the
-	 * rtg_extents value is uptodate as the rtbitmap code relies on it.
-	 */
+	/* Calculate new sb and mount fields for this round. */
 	nmp = nargs.mp = xfs_growfs_rt_alloc_fake_mount(mp,
 			xfs_growfs_rt_nrblocks(rtg, nrblocks, rextsize, bmbno),
 			rextsize);
 	if (!nmp)
 		return -ENOMEM;
 
-	xfs_rtgroup_calc_geometry(nmp, rtg, rtg_rgno(rtg),
-			nmp->m_sb.sb_rgcount, nmp->m_sb.sb_rextents);
-
 	/*
 	 * Recompute the growfsrt reservation from the new rsumsize, so that the
 	 * transaction below use the new, potentially larger value.
@@ -1010,6 +1004,14 @@ xfs_growfs_rt_bmblock(
 	xfs_rtgroup_trans_join(args.tp, args.rtg,
 			XFS_RTGLOCK_BITMAP | XFS_RTGLOCK_RMAP);
 
+	/*
+	 * The rtbitmap code relies on rtg_extents. Update it under the bitmap
+	 * lock, because the allocator must not see it before the new
+	 * sb_rbmblocks.
+	 */
+	xfs_rtgroup_calc_geometry(nmp, rtg, rtg_rgno(rtg),
+			nmp->m_sb.sb_rgcount, nmp->m_sb.sb_rextents);
+
 	/*
 	 * Update the bitmap inode's size ondisk and incore.  We need to update
 	 * the incore size so that inode inactivation won't punch what it thinks
@@ -1260,17 +1262,9 @@ xfs_growfs_rtg(
 			bmbno++) {
 		error = xfs_growfs_rt_bmblock(rtg, nrblocks, rextsize, bmbno);
 		if (error)
-			goto out_error;
+			break;
 	}
 
-	goto out_rele;
-
-out_error:
-	/*
-	 * Reset rtg_extents to the old value if adding more blocks failed.
-	 */
-	xfs_rtgroup_calc_geometry(mp, rtg, rtg_rgno(rtg), mp->m_sb.sb_rgcount,
-			mp->m_sb.sb_rextents);
 out_rele:
 	xfs_rtgroup_rele(rtg);
 	return error;

-- 
2.43.0

