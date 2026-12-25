From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:31 +0900
Subject: [PATCH 01/12] xfs: check the rtgroup size when growfs sets the rt
 extent size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-1-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=1247;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=07MZe1eaDEk4bx6fbzNol5lGd0/9cz+lGAp+d/oHUxg=;
 b=z0YpDkiFGwlRIXrwN91/tl1VuyCN2MFBwZ2YWNjKnsEJwzmK76BuOsQkrWHJLb4FrsR5zv9hx
 R67ZhAwjlpqCEycHbJglux+HbHgtyi3Hdm0SA1Cw3SzioKFemZ2A/jj
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

growfs can set the rt extent size when it adds the realtime volume, but
it can't change sb_rgextents. Without reflink, a large extent size can
make the rtgroups bigger than XFS_MAX_RGBLOCKS. The superblock verifier
then shuts down the filesystem, and log recovery fails too. If the
32-bit group size wraps to zero, growfs divides by it.

Reject such extent sizes.

Fixes: ee321351487a ("xfs: grow the realtime section when realtime groups are enabled")
Cc: <stable@vger.kernel.org> # v6.13
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_rtalloc.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index 31d90828b4..2f2eb6ea6f 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -1462,6 +1462,11 @@ xfs_growfs_rt(
 	if (in->newblocks < in->extsize)
 		goto out_unlock;
 
+	/* The rtgroup size is fixed in rt extents, so keep it in range. */
+	if (xfs_has_rtgroups(mp) &&
+	    mp->m_sb.sb_rgextents > XFS_MAX_RGBLOCKS / in->extsize)
+		goto out_unlock;
+
 	/* Make sure the new fs size won't cause problems with the log. */
 	error = xfs_growfs_check_rtgeom(mp, mp->m_sb.sb_dblocks, in->newblocks,
 			in->extsize);

-- 
2.43.0

