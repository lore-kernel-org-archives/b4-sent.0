From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:39 +0900
Subject: [PATCH 09/12] xfs: update the secondary superblocks when rt growfs
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-9-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=1516;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=O+WZr1jVo+dEUKfidmqZfwzgzdFog4kwehxvCJ4S1aw=;
 b=g/Nrwt2I2SlfN9jAMccOvQZnXtM8pHC8X2fnLmpD3pxmjS3ZdmbbM1Z+vv0zsg//JFgYzlHOe
 Jg1SXqEj7boCtgyCXyWyHCkh/yeIevgoZApok/tBMVt4z7PIHCElkAu
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

growfs adds realtime space one bitmap block per transaction. If it fails
partway without a shutdown, the secondary superblocks can keep the old
size, with and without rtgroups. xfs_repair then restores that size and
removes the files in the new space.

Update them after such a failure too, and reset the metadata btree
reservation.

Fixes: 7249c95a3fd7 ("xfs: make xfs_growfs_rt update secondary superblocks")
Fixes: ee321351487a ("xfs: grow the realtime section when realtime groups are enabled")
Cc: <stable@vger.kernel.org> # v5.10
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_rtalloc.c | 9 +++------
 1 file changed, 3 insertions(+), 6 deletions(-)

diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index bd346fb647..b2a09da5b8 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -1491,19 +1491,16 @@ xfs_growfs_rt(
 			goto out_unlock;
 	}
 
-	if (xfs_grow_last_rtg(mp)) {
+	if (xfs_grow_last_rtg(mp))
 		error = xfs_growfs_rtg(mp, old_rgcount - 1, in->newblocks,
 				in->extsize);
-		if (error)
-			goto out_unlock;
-	}
 
-	for (rgno = old_rgcount; rgno < new_rgcount; rgno++) {
+	for (rgno = old_rgcount; !error && rgno < new_rgcount; rgno++) {
 		xfs_rtbxlen_t	rextents = div_u64(in->newblocks, in->extsize);
 
 		error = xfs_rtgroup_alloc(mp, rgno, new_rgcount, rextents);
 		if (error)
-			goto out_unlock;
+			break;
 
 		error = xfs_growfs_rtg(mp, rgno, in->newblocks, in->extsize);
 		if (error) {

-- 
2.43.0

