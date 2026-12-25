From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:33 +0900
Subject: [PATCH 03/12] xfs: size the rt summary cache for the whole bitmap
 in growfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-3-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=1848;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=5u1tZQ73GoshGvhBEMIyehfgsx+GJL5PL2g2Rx9h3R0=;
 b=042M9fP/eGb4ryaMfRUDYixojS9F7s8GGGIb+IdzSrZOK0NgjCeT/oTUdvyNY8w4NCcGf5ci0
 cr98U30jxDEA3vRfTfezqEMZjJEDE9WZn7qcQD/GWxcO1mZzMnFyXwm
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

growfs sizes the rt summary cache of the last rtgroup for the bitmap
blocks in use. The allocator looks at every block of the bitmap, so it
reads and writes past the end of the cache. A new full rtgroup has no
cache until the next mount.

Allocate the cache for the whole bitmap, as mount does.

Fixes: ee321351487a ("xfs: grow the realtime section when realtime groups are enabled")
Cc: <stable@vger.kernel.org> # v6.13
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_rtalloc.c | 17 ++++++++++-------
 1 file changed, 10 insertions(+), 7 deletions(-)

diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index b5e7d913d9..1a71c12aa8 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -1157,7 +1157,8 @@ xfs_last_rt_bmblock_to_extend(
 }
 
 /*
- * Allocate space to the bitmap and summary files, as necessary.
+ * Allocate space to the bitmap and summary files and a new summary cache, as
+ * necessary.
  */
 static int
 xfs_growfs_rt_alloc_blocks(
@@ -1210,6 +1211,14 @@ xfs_growfs_rt_alloc_blocks(
 		goto out_free;
 	error = xfs_rtfile_initialize_blocks(rtg, XFS_RTGI_SUMMARY, orsumblocks,
 			nmp->m_rsumblocks, NULL);
+	if (error)
+		goto out_free;
+
+	/*
+	 * The allocator looks at all blocks of the bitmap, even if the rtgroup
+	 * only uses some of them.
+	 */
+	error = xfs_alloc_rsum_cache(rtg, nmp->m_sb.sb_rbmblocks);
 out_free:
 	kfree(nmp);
 	return error;
@@ -1247,12 +1256,6 @@ xfs_growfs_rtg(
 	if (error)
 		goto out_rele;
 
-	if (bmblocks != rtg_mount(rtg)->m_sb.sb_rbmblocks) {
-		error = xfs_alloc_rsum_cache(rtg, bmblocks);
-		if (error)
-			goto out_rele;
-	}
-
 	for (bmbno = xfs_last_rt_bmblock_to_extend(rtg); bmbno < bmblocks;
 			bmbno++) {
 		error = xfs_growfs_rt_bmblock(rtg, nrblocks, rextsize, bmbno);

-- 
2.43.0

