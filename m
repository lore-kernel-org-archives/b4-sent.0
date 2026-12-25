From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:32 +0900
Subject: [PATCH 02/12] xfs: keep the new rt summary cache when growfs fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-2-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=2804;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=TwnjHhkXe3ywJOg5djMW5Te6xiuzKJAqFr0cxBiMSB0=;
 b=WT16fdcXEAtcdv2uctZr0BQO49SnQM9JRWCS7KYH2THJ6Kuww24jC4/pJhnK4oK6GuJ/TfGtS
 n1WwEW1fBE9CkV70PjpgE4neGk5TIzRNtYKz5ITskSMAUCnUqbGzhGF
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

growfs leaks the old rt summary cache if it cannot allocate a new one.
If it fails later, it puts the old one back, although the superblock may
already have more bitmap blocks. KASAN then reports a slab-out-of-bounds
access in xfs_rtmodify_summary().

Keep the new cache and swap it under the bitmap lock, because the
allocator may use the old one. With rtgroups the new cache can be too
short, which the next patch fixes.

Fixes: 65eed012d1f2 ("xfs: reallocate realtime summary cache on growfs")
Fixes: 3cb30d516229 ("xfs: make the RT rsum_cache mandatory")
Cc: <stable@vger.kernel.org> # v5.0
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_rtalloc.c | 27 +++++++++++++++++----------
 1 file changed, 17 insertions(+), 10 deletions(-)

diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index 2f2eb6ea6f..b5e7d913d9 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -676,14 +676,28 @@ xfs_alloc_rsum_cache(
 	struct xfs_rtgroup	*rtg,
 	xfs_extlen_t		rbmblocks)
 {
+	uint8_t			*rsum_cache;
+
 	/*
 	 * The rsum cache is initialized to the maximum value, which is
 	 * trivially an upper bound on the maximum level with any free extents.
 	 */
-	rtg->rtg_rsum_cache = kvmalloc(rbmblocks, GFP_KERNEL);
-	if (!rtg->rtg_rsum_cache)
+	rsum_cache = kvmalloc(rbmblocks, GFP_KERNEL);
+	if (!rsum_cache)
 		return -ENOMEM;
-	memset(rtg->rtg_rsum_cache, -1, rbmblocks);
+	memset(rsum_cache, -1, rbmblocks);
+
+	/* Without an old cache, nobody else uses the rtgroup yet. */
+	if (!rtg->rtg_rsum_cache) {
+		rtg->rtg_rsum_cache = rsum_cache;
+		return 0;
+	}
+
+	/* Take the lock so that nobody uses the old cache when it is freed. */
+	xfs_rtgroup_lock(rtg, XFS_RTGLOCK_BITMAP);
+	swap(rtg->rtg_rsum_cache, rsum_cache);
+	xfs_rtgroup_unlock(rtg, XFS_RTGLOCK_BITMAP);
+	kvfree(rsum_cache);
 	return 0;
 }
 
@@ -1208,7 +1222,6 @@ xfs_growfs_rtg(
 	xfs_rfsblock_t		nrblocks,
 	xfs_agblock_t		rextsize)
 {
-	uint8_t			*old_rsum_cache = NULL;
 	xfs_extlen_t		bmblocks;
 	xfs_fileoff_t		bmbno;
 	struct xfs_rtgroup	*rtg;
@@ -1235,7 +1248,6 @@ xfs_growfs_rtg(
 		goto out_rele;
 
 	if (bmblocks != rtg_mount(rtg)->m_sb.sb_rbmblocks) {
-		old_rsum_cache = rtg->rtg_rsum_cache;
 		error = xfs_alloc_rsum_cache(rtg, bmblocks);
 		if (error)
 			goto out_rele;
@@ -1248,7 +1260,6 @@ xfs_growfs_rtg(
 			goto out_error;
 	}
 
-	kvfree(old_rsum_cache);
 	goto out_rele;
 
 out_error:
@@ -1257,10 +1268,6 @@ xfs_growfs_rtg(
 	 */
 	xfs_rtgroup_calc_geometry(mp, rtg, rtg_rgno(rtg), mp->m_sb.sb_rgcount,
 			mp->m_sb.sb_rextents);
-	if (old_rsum_cache) {
-		kvfree(rtg->rtg_rsum_cache);
-		rtg->rtg_rsum_cache = old_rsum_cache;
-	}
 out_rele:
 	xfs_rtgroup_rele(rtg);
 	return error;

-- 
2.43.0

