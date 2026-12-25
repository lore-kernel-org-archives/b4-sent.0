From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:36 +0900
Subject: [PATCH 06/12] xfs: keep an rtgroup that the superblock counts when
 growfs fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-6-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=1098;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=iktPkudSSGkaABv6jTd3clGI9VpRBVX1lcS6/HugDRc=;
 b=1DKxoosk5+FHwkQS5uAM4IfkuVu3iUeDOzrg7MLFoofYzTcDTSHgjBRLIX/fHrzNZ2CZ9I1z/
 fdF5ARkpZSsCHokv+/x/SS/F+vGtdh8WrF8PX7MY2Mioq3Gj5S2PEIm
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

growfs adds a new rtgroup one bitmap block per transaction. If it fails
after the first one, it frees a group that the superblock already
counts. The next growfs then fails with -EINVAL, and unmount
dereferences a NULL pointer in xfs_group_free().

Free only a group that the superblock does not count yet.

Fixes: ee321351487a ("xfs: grow the realtime section when realtime groups are enabled")
Cc: <stable@vger.kernel.org> # v6.13
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_rtalloc.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index 8eb9466eee..c62d0acfec 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -1508,6 +1508,13 @@ xfs_growfs_rt(
 		if (error) {
 			struct xfs_rtgroup	*rtg;
 
+			/*
+			 * If the superblock already counts the group, it is in
+			 * use and unmount will free it.
+			 */
+			if (rgno < mp->m_sb.sb_rgcount)
+				break;
+
 			rtg = xfs_rtgroup_grab(mp, rgno);
 			if (!WARN_ON_ONCE(!rtg)) {
 				xfs_rtunmount_rtg(rtg);

-- 
2.43.0

