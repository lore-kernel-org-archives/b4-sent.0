From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:41 +0900
Subject: [PATCH 11/12] xfs: read the rtgroup count under m_growlock in
 growfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-11-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=1502;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=fUjqRAJCz6uEW1hHUR2qhNZPlMeThjhIXY0SfFFzWJw=;
 b=ek8r9uPnnUeR5VROAA/2u2SZ/x+DZjjQIxTEXBZH9XrFpOnLI9KRpGSMiUfa8Mx5GlrL2fdN0
 W4LPbbTK37rBIJ0dexVqTbEhhWfi54LbpqmXO0NKIDJon9Rr6Wd8OAm
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

growfs reads the old rtgroup count before it takes m_growlock. If
another growfs finishes in between, the count is stale. growfs then adds
rtgroups that already exist and fails with -EBUSY. If the last rtgroup
is partly full, it clears a bitmap that is in use. It then shuts down
the filesystem or shrinks the realtime section.

Read the count and the old rt extent size under the lock.

Fixes: ee321351487a ("xfs: grow the realtime section when realtime groups are enabled")
Cc: <stable@vger.kernel.org> # v6.13
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_rtalloc.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index 2bd7ab4004..870e0a12f5 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -1412,10 +1412,10 @@ xfs_growfs_rt(
 	struct xfs_mount	*mp,
 	struct xfs_growfs_rt	*in)
 {
-	xfs_rgnumber_t		old_rgcount = mp->m_sb.sb_rgcount;
+	xfs_rgnumber_t		old_rgcount;
 	xfs_rgnumber_t		new_rgcount = 1;
 	xfs_rgnumber_t		rgno;
-	xfs_agblock_t		old_rextsize = mp->m_sb.sb_rextsize;
+	xfs_agblock_t		old_rextsize;
 	int			error;
 
 	if (!capable(CAP_SYS_ADMIN))
@@ -1428,6 +1428,9 @@ xfs_growfs_rt(
 	if (!mutex_trylock(&mp->m_growlock))
 		return -EWOULDBLOCK;
 
+	old_rgcount = mp->m_sb.sb_rgcount;
+	old_rextsize = mp->m_sb.sb_rextsize;
+
 	/* Shrink not supported. */
 	error = -EINVAL;
 	if (in->newblocks <= mp->m_sb.sb_rblocks)

-- 
2.43.0

