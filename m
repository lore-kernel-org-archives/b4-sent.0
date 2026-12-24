From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 21:11:05 +0900
Subject: [PATCH 2/2] xfs: accept exchange intents that start beyond the new
 EOF
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-xfs-exchmaps-recovery-sizes-v1-2-6a888d5dd4c2@samsung.com>
References: <20261224-xfs-exchmaps-recovery-sizes-v1-0-6a888d5dd4c2@samsung.com>
In-Reply-To: <20261224-xfs-exchmaps-recovery-sizes-v1-0-6a888d5dd4c2@samsung.com>
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Kyuwon Cho <kyuwon.cho@skku.edu>, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798114263; l=3672;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=JnD7bAVGRAgJKj9cU5miMbRohOsolfoQeil+8ZoG2+I=;
 b=B3IgHFRDVhRkcouCNdrpF3bWCMPh5V4KUXtfFrAzCJgxhzVoh4AaD5busUqH1W46Sf4Wv8vNd
 Nxc9EToLmCjCoriXVNw8Oi+4AadiGc68j9DS3fBgqnGM00vjsQz058X
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each step of an exchange that sets the file sizes logs an intent for the
rest of the range. If the rest starts beyond the new EOF of either file,
log recovery rejects the intent as corrupt and the mount fails.

Compare the intended sizes with the ondisk sizes instead. This does not
check how the sizes are divided between the files. So a corrupt intent
that sets one size to 0 can still pass, and extending that file can then
trigger the iomap_zero_range() warning.

Fixes: 8cd2a31c7f12 ("xfs: validate intended file sizes in recovered exchange intents")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
The regression is only in the v7.5 merge window, no release has it.

To reproduce, exchange a 100 byte file with a 156 MiB file that has
every second block written, fsync a third file while the exchange runs,
and shut down without flushing the log. The mount fails in 3 of 3 runs
on the base. With both patches it succeeds in 3 of 3, and both files
have the exchanged contents.

The start offsets would allow recovery to check how the sizes are
divided too. I left that out, because it needs special cases for intents
that have only post-op work left, and for logs of kernels without commit
7dfb218c829c ("xfs: fix exchange-range-to-eof file size exchange").

The fstest that Kyuwon Cho posted for 8cd2a31c7f12 (xfs/611 there)
corrupts the intent. It passes with and without this patch with the
default mkfs options, 1 KiB blocks and a realtime device.
---
 fs/xfs/xfs_exchmaps_item.c | 42 ++++++++++++++++++++++++++++++++++++++----
 1 file changed, 38 insertions(+), 4 deletions(-)

diff --git a/fs/xfs/xfs_exchmaps_item.c b/fs/xfs/xfs_exchmaps_item.c
index 7d37ce501b..47c9a54473 100644
--- a/fs/xfs/xfs_exchmaps_item.c
+++ b/fs/xfs/xfs_exchmaps_item.c
@@ -352,15 +352,41 @@ xfs_xmi_validate(
 			return false;
 		if ((int64_t)xlf->xmi_isize2 < 0)
 			return false;
-		if (xlf->xmi_startoff1 > XFS_B_TO_FSBT(mp, xlf->xmi_isize1))
-			return false;
-		if (xlf->xmi_startoff2 > XFS_B_TO_FSBT(mp, xlf->xmi_isize2))
-			return false;
 	}
 
 	return true;
 }
 
+/*
+ * The file that shrinks keeps its size until the last step. So its size is at
+ * most the sum of the new sizes. The file that grows is extended at most to the
+ * end of the last exchanged mapping, so it then ends at or before the start
+ * offset in the intent.
+ */
+static inline bool
+xfs_xmi_validate_sizes(
+	struct xfs_mount		*mp,
+	const struct xfs_xmi_log_format	*xlf,
+	const struct xfs_inode		*ip1,
+	const struct xfs_inode		*ip2)
+{
+	uint64_t			size1 = ip1->i_disk_size;
+	uint64_t			size2 = ip2->i_disk_size;
+	uint64_t			sizes = size1 + size2;
+	uint64_t			isizes;
+
+	isizes = xlf->xmi_isize1 + xlf->xmi_isize2;
+
+	/* The sums are equal if nothing was extended yet. */
+	if (sizes <= isizes)
+		return sizes == isizes;
+
+	return (size1 <= xlf->xmi_isize1 && size2 <= isizes &&
+		XFS_B_TO_FSB(mp, size1) <= xlf->xmi_startoff1) ||
+	       (size2 <= xlf->xmi_isize2 && size1 <= isizes &&
+		XFS_B_TO_FSB(mp, size2) <= xlf->xmi_startoff2);
+}
+
 /*
  * Use the recovered log state to create a new request, estimate resource
  * requirements, and create a new incore intent state.
@@ -400,6 +426,14 @@ xfs_xmi_item_recover_intent(
 		goto err_rele1;
 	}
 
+	if ((xlf->xmi_flags & XFS_EXCHMAPS_SET_SIZES) &&
+	    !xfs_xmi_validate_sizes(mp, xlf, ip1, ip2)) {
+		XFS_CORRUPTION_ERROR(__func__, XFS_ERRLEVEL_LOW, mp, xlf,
+				sizeof(*xlf));
+		error = -EFSCORRUPTED;
+		goto err_rele2;
+	}
+
 	req->ip1 = ip1;
 	req->ip2 = ip2;
 	req->startoff1 = xlf->xmi_startoff1;

-- 
2.43.0

