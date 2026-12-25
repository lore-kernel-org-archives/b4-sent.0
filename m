From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:37 +0900
Subject: [PATCH 07/12] xfs: force the log before rt growfs updates the
 secondary superblocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-7-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=1511;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=9QrNytPQnkma2k/mhdLuENX1m7zLqHj7qTcjfcc4JE8=;
 b=SoWeFg1DDu9IpqQDC9TNZqflNl7kuQBWwwe8YVT0u30jZiNPY+ucREp1y3xUa8oW8xIh+bLa7
 eSKCE17GsZwCl5nRWYvuUnCxOjLuKR6YuKU+G7fQ8/E6Y87TdGCRAKR
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The transactions of an rt growfs are not synchronous. After a crash, the
primary superblock can have the old size while the secondary superblocks
have the new one. xfs_repair then reports corruption, and xfs/610 can
fail.

Force the log first. A data device growfs makes its only transaction
synchronous, but an rt growfs has one per bitmap block.

Fixes: 7249c95a3fd7 ("xfs: make xfs_growfs_rt update secondary superblocks")
Cc: <stable@vger.kernel.org> # v5.10
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_rtalloc.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)

diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index c62d0acfec..bd346fb647 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -24,6 +24,7 @@
 #include "xfs_rtbitmap.h"
 #include "xfs_rtrmap_btree.h"
 #include "xfs_quota.h"
+#include "xfs_log.h"
 #include "xfs_log_priv.h"
 #include "xfs_health.h"
 #include "xfs_da_format.h"
@@ -1535,8 +1536,15 @@ xfs_growfs_rt(
 	 * successfully updated one or more RTGs and incremented sb_rgcount.
 	 */
 	if (!xfs_is_shutdown(mp)) {
-		int error2 = xfs_update_secondary_sbs(mp);
+		int error2;
 
+		/*
+		 * Recovery updates the primary superblock only if the new size
+		 * is in the log. The secondary ones must not get ahead of it.
+		 */
+		error2 = xfs_log_force(mp, XFS_LOG_SYNC);
+		if (!error2)
+			error2 = xfs_update_secondary_sbs(mp);
 		if (!error)
 			error = error2;
 

-- 
2.43.0

