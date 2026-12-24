From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 21:11:04 +0900
Subject: [PATCH 1/2] xfs: set the incore file sizes when recovering a
 mapping exchange
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-xfs-exchmaps-recovery-sizes-v1-1-6a888d5dd4c2@samsung.com>
References: <20261224-xfs-exchmaps-recovery-sizes-v1-0-6a888d5dd4c2@samsung.com>
In-Reply-To: <20261224-xfs-exchmaps-recovery-sizes-v1-0-6a888d5dd4c2@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Kyuwon Cho <kyuwon.cho@skku.edu>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798114263; l=2937;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=eQf+WAeD0RahphgzpwjiwueFB9lQeCl8892GiS+4BMc=;
 b=x1pQ+WieUD4zqk6mLlBtxwu3l3LeNBkL18DQYwMJQ70Zi7VmZN1wxhBcAX37lr0ShO8MMMVYN
 +2efH2YEP5oDXRCEoHDyT2cCzWUSP3B3pVwDScia0LZA8WJDxFfExWu
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When log recovery finishes an exchange that sets the file sizes, it only
updates the ondisk sizes. Inactivation then uses the stale incore size
to trim the file that grew. This frees exchanged data, even after an
XFS_EXCHANGE_RANGE_DSYNC exchange that returned success.

Set the incore sizes too, as the ioctl and online repair do.

Cc: stable@vger.kernel.org # v6.10
Fixes: 966ceafc7a43 ("xfs: create deferred log items for file mapping exchanges")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Tested by shutting down right after a DSYNC exchange and by killing the
VM. The file that grew lost data on the base and none with the patch.

Setting the sizes before the exchange finishes is safe. Recovery keeps
the inodes on the VFS LRU, and if it fails, it shuts the log down before
they are evicted. An injected -ENOSPC from xfs_trans_alloc() lost no
data.

With this patch alone, the mount still fails if the logged intent starts
beyond the new EOF of the file that shrinks. Patch 2 fixes that.

The old comment said that IRECOVERY prevents the trimming. It is only
set on unlinked inodes, so I corrected the comment.
---
 fs/xfs/xfs_exchmaps_item.c | 18 ++++++++++++------
 1 file changed, 12 insertions(+), 6 deletions(-)

diff --git a/fs/xfs/xfs_exchmaps_item.c b/fs/xfs/xfs_exchmaps_item.c
index 5b39085d53..7d37ce501b 100644
--- a/fs/xfs/xfs_exchmaps_item.c
+++ b/fs/xfs/xfs_exchmaps_item.c
@@ -379,11 +379,10 @@ xfs_xmi_item_recover_intent(
 	int				error;
 
 	/*
-	 * Grab both inodes and set IRECOVERY to prevent trimming of post-eof
-	 * mappings and freeing of unlinked inodes until we're totally done
-	 * processing files.  The ondisk format of this new log item contains
-	 * file handle information, which is why recovery for other items do
-	 * not check the inode generation number.
+	 * Grab both inodes and set IRECOVERY to prevent freeing of unlinked
+	 * inodes until we're totally done processing files. The ondisk format
+	 * of this new log item contains file handle information, which is why
+	 * recovery for other items do not check the inode generation number.
 	 */
 	error = xlog_recover_iget_handle(mp, xlf->xmi_inode1, xlf->xmi_igen1,
 			&ip1);
@@ -418,10 +417,17 @@ xfs_xmi_item_recover_intent(
 	*ipp2 = ip2;
 	xmi = xfs_exchmaps_init_intent(req);
 
-	/* Restore intended file sizes from recovered logged item */
+	/*
+	 * Restore intended file sizes from recovered logged item. The exchange
+	 * only updates the ondisk sizes. Set the incore sizes here, or
+	 * inactivation after recovery will free the mappings beyond the old
+	 * EOF.
+	 */
 	if (req->flags & XFS_EXCHMAPS_SET_SIZES) {
 		xmi->xmi_isize1 = xlf->xmi_isize1;
 		xmi->xmi_isize2 = xlf->xmi_isize2;
+		i_size_write(VFS_I(ip1), xmi->xmi_isize1);
+		i_size_write(VFS_I(ip2), xmi->xmi_isize2);
 	}
 
 	xfs_defer_add_item(dfp, &xmi->xmi_list);

-- 
2.43.0

