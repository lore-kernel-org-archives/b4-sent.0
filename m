From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:34 +0900
Subject: [PATCH 04/12] xfs: grow the realtime section by whole rt extents
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-4-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=1330;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=zpanY24dAr0bAGqQ+scej6U9RmbfkTCBmxRM98pGq8M=;
 b=E1vnSltOP3zdX9WeGo5XsatiNahxrhtZtBZWr2ED/zXoNU8QW3i+Nd0dt7aMF50xhFtGLlhEX
 wExKI4PQFyNAXOgEdHJxVtMvsuztdquEkTaDpGtpfGP0eg1AaQ9XXmt
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If growfs adds less than one rt extent and the last extent is free, it
frees zero extents and the filesystem shuts down. At the end of an
rtgroup, it sets up a group that the superblock does not count, and
sb_frextents exceeds sb_rextents.

Round the new size, and thus sb_rblocks, down to whole extents. Return
success if nothing is left to add.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Fixes: ee321351487a ("xfs: grow the realtime section when realtime groups are enabled")
Cc: <stable@vger.kernel.org> # v2.6.12
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_rtalloc.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index 1a71c12aa8..92f334cafd 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -1477,6 +1477,12 @@ xfs_growfs_rt(
 	    mp->m_sb.sb_rgextents > XFS_MAX_RGBLOCKS / in->extsize)
 		goto out_unlock;
 
+	/* Only grow by whole rt extents. There may be nothing left to do. */
+	error = 0;
+	in->newblocks = rounddown_64(in->newblocks, in->extsize);
+	if (in->newblocks <= mp->m_sb.sb_rblocks)
+		goto out_unlock;
+
 	/* Make sure the new fs size won't cause problems with the log. */
 	error = xfs_growfs_check_rtgeom(mp, mp->m_sb.sb_dblocks, in->newblocks,
 			in->extsize);

-- 
2.43.0

