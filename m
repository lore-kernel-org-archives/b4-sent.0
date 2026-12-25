From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:17:38 +0900
Subject: [PATCH 08/12] xfs: keep the metadata btree reservation if it can't
 be resized
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-8-57918f3ac3bc@samsung.com>
References: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=2171;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=AhXBy+TvDIIpBEk2RllBbGHnsgGZ7J9nVTZNNipe6R0=;
 b=iyyhAZMnP2GeBiKWhFyxuIsrCAIXd4pnadbWGmioWVCmkJS8g+Fz7GB7cUJuXrNYvbbdFMG05
 TtdjETDL9OIBmusZrGPVOs33VOuT4DEpPCDLRB7u9jk/lAUxWizQXL3
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xfs_metafile_resv_init() returns the old reservation before it takes the
new one. The returned blocks refill the reserve pool first. If the data
device is nearly full, the rest can be too small. A reservation that is
larger than the pool is then lost, even if its size does not change.
Other files use the space, for example after a growfs of the last
rtgroup.

Only take or return the difference. As before, it can come out of the
reserve pool.

Fixes: 1df8d75030b7 ("xfs: make metabtree reservations global")
Cc: <stable@vger.kernel.org> # v6.15
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/xfs/libxfs/xfs_metafile.c | 17 +++++++++++------
 1 file changed, 11 insertions(+), 6 deletions(-)

diff --git a/fs/xfs/libxfs/xfs_metafile.c b/fs/xfs/libxfs/xfs_metafile.c
index 1f54d39003..03ab2ea7f8 100644
--- a/fs/xfs/libxfs/xfs_metafile.c
+++ b/fs/xfs/libxfs/xfs_metafile.c
@@ -266,16 +266,13 @@ xfs_metafile_resv_init(
 	xfs_filblks_t		used = 0, target = 0;
 	xfs_filblks_t		hidden_space;
 	xfs_rfsblock_t		dblocks_avail = mp->m_sb.sb_dblocks / 4;
+	int64_t			delta;
 	int			error = 0;
 
 	if (!xfs_has_metadir(mp))
 		return 0;
 
-	/*
-	 * Free any previous reservation to have a clean slate.
-	 */
 	mutex_lock(&mp->m_metafile_resv_lock);
-	__xfs_metafile_resv_free(mp);
 
 	/*
 	 * Currently the only btree metafiles that require reservations are the
@@ -307,13 +304,21 @@ xfs_metafile_resv_init(
 		target = max(dblocks_avail, used);
 	hidden_space = target - used;
 
-	error = xfs_dec_fdblocks(mp, hidden_space, true);
+	/*
+	 * Only take or return the difference to a previous reservation. If
+	 * there is no space for a larger one, keep the previous one.
+	 */
+	delta = hidden_space - mp->m_metafile_resv_avail;
+	if (delta > 0)
+		error = xfs_dec_fdblocks(mp, delta, true);
+	else if (delta < 0)
+		xfs_add_fdblocks(mp, -delta);
 	if (error) {
 		trace_xfs_metafile_resv_init_error(mp, 0);
 		goto out_unlock;
 	}
 
-	xfs_mod_sb_delalloc(mp, hidden_space);
+	xfs_mod_sb_delalloc(mp, delta);
 
 	mp->m_metafile_resv_target = target;
 	mp->m_metafile_resv_used = used;

-- 
2.43.0

