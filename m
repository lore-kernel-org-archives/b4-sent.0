From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:40 +0900
Subject: [PATCH 10/12] xfs: check the new rtgroup count in 64 bits in
 growfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-10-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=1227;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=uRJlKGPaV7YW9yiei8+9ak6xjollZCoUXANulzLRvAM=;
 b=P89uHtgP3KqYyzG10yRpuOEalnDLceWo7NfflCblXVCNkFwnmZ/MfvAHMvdm38327uQd/QDly
 y59v8oyq0zpA8+asI2dBlfeB0rgW/OqkZUPFjHMtSgyKjUNvviMPIBJ
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

growfs stores the new rtgroup count in 32 bits before it compares it
with XFS_MAX_RGNUMBER, so the check never fails. With 2^32 or more
rtgroups, growfs then shuts down the filesystem, or returns success
after it added only part of the space or none.

Compare the 64-bit count.

Fixes: ee321351487a ("xfs: grow the realtime section when realtime groups are enabled")
Cc: <stable@vger.kernel.org> # v6.13
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/xfs_rtalloc.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/fs/xfs/xfs_rtalloc.c b/fs/xfs/xfs_rtalloc.c
index b2a09da5b8..2bd7ab4004 100644
--- a/fs/xfs/xfs_rtalloc.c
+++ b/fs/xfs/xfs_rtalloc.c
@@ -1338,11 +1338,13 @@ xfs_growfs_rt_prep_groups(
 	xfs_extlen_t		rextsize,
 	xfs_rgnumber_t		*new_rgcount)
 {
+	uint64_t		rgcount;
 	int			error;
 
-	*new_rgcount = howmany_64(rblocks, mp->m_sb.sb_rgextents * rextsize);
-	if (*new_rgcount > XFS_MAX_RGNUMBER)
+	rgcount = howmany_64(rblocks, mp->m_sb.sb_rgextents * rextsize);
+	if (rgcount > XFS_MAX_RGNUMBER)
 		return -EINVAL;
+	*new_rgcount = rgcount;
 
 	/* Make sure the /rtgroups dir has been created */
 	if (!mp->m_rtdirip) {

-- 
2.43.0

