From: Thomas Meng <txm20@cantab.ac.uk>
Date: Sat, 02 Jan 2027 13:18:39 +0000
Subject: [PATCH 7/9] xfs: wait for page cache reads before CoW replaces
 their blocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-xfs-cow-freed-blocks-v1-7-19cd3a306c5c@cantab.ac.uk>
References: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
In-Reply-To: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
To: Carlos Maiolino <cem@kernel.org>
Cc: "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 John Garry <john.garry@linux.dev>, Eddie Susalla <ejsusalla@gmail.com>, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 Willy Tarreau <w@1wt.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798895918; l=4045;
 i=txm20@cantab.ac.uk; s=xfs-series; h=from:subject:message-id;
 bh=Ddm2hQ7oeK4t3lHkweasU253NxDnQY5fFmdrYQoop/E=;
 b=WqBnai6I6i9fHWxVZUb4evhYrOxkGYlvJ3kiRfp10kkszdLBpoR9xqROIP0lAuVNtb0HiPCxY
 GiqVmRfEID5AgkZZhOUtir8h3H/fXV2HInC2iUnayF96XbePKmCrdzX
X-Developer-Key: i=txm20@cantab.ac.uk; a=ed25519;
 pk=o3aPPy28tuG4WyITSANXyCc/wwDcWQ5hSlgPJwdntVk=
X-Endpoint-Received: by B4 Relay for txm20@cantab.ac.uk/xfs-series with auth_id=2094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reads into the page cache have the same problem as direct reads, if it is
a direct write that does the CoW. A direct write waits for the reads that
are already in flight when it invalidates the page cache. But reads that
start after that, while the direct write is in flight, still go to the old
blocks.

The same is true for the read that fills the rest of a block when a
buffered write only covers a part of it.

Keep track of these reads, too. The blocks are always looked up in the
data fork. That is right for the rest of a block as well, because it is
zeroed instead of read if the block only exists in the CoW fork, see "xfs:
zero the rest of blocks that only exist in the CoW fork".

Fixes: 43caeb187deb ("xfs: move mappings from cow fork to data fork after copy-write")
Cc: <stable@vger.kernel.org> # v4.9
Signed-off-by: Thomas Meng <txm20@cantab.ac.uk>
---
 fs/xfs/xfs_aops.c  |  3 ++-
 fs/xfs/xfs_ioend.c | 40 ++++++++++++++++++++++++++++++++++++++++
 fs/xfs/xfs_ioend.h |  2 ++
 fs/xfs/xfs_iomap.c |  2 ++
 4 files changed, 46 insertions(+), 1 deletion(-)

diff --git a/fs/xfs/xfs_aops.c b/fs/xfs/xfs_aops.c
index 856ab6f01..68b1692d7 100644
--- a/fs/xfs/xfs_aops.c
+++ b/fs/xfs/xfs_aops.c
@@ -615,7 +615,8 @@ xfs_get_iomap_read_ops(
 {
 	struct xfs_inode		*ip = XFS_I(mapping->host);
 
-	if (bdev_has_integrity_csum(xfs_inode_buftarg(ip)->bt_bdev))
+	if (bdev_has_integrity_csum(xfs_inode_buftarg(ip)->bt_bdev) ||
+	    xfs_reflink_tracks_reads(ip))
 		return &xfs_iomap_read_ops;
 	return &iomap_bio_read_ops;
 }
diff --git a/fs/xfs/xfs_ioend.c b/fs/xfs/xfs_ioend.c
index 392bb2c3c..709d34faf 100644
--- a/fs/xfs/xfs_ioend.c
+++ b/fs/xfs/xfs_ioend.c
@@ -376,6 +376,46 @@ xfs_ioend_submit_read(
 		xfs_ioend_submit_read_bio(ioend);
 }
 
+/*
+ * Read the part of a block that a buffered write doesn't overwrite.
+ */
+int
+xfs_ioend_read_folio_range(
+	const struct iomap_iter	*iter,
+	struct folio		*folio,
+	loff_t			pos,
+	size_t			len)
+{
+	const struct iomap	*srcmap = iomap_iter_srcmap(iter);
+	struct xfs_inode	*ip = XFS_I(iter->inode);
+	struct iomap_ioend	ioend = {
+		.io_list	= LIST_HEAD_INIT(ioend.io_list),
+		.io_flags	= iomap_ioend_flags(srcmap),
+		.io_inode	= iter->inode,
+		.io_offset	= pos,
+		.io_size	= len,
+	};
+	struct bio_vec		bvec;
+	unsigned int		nofs_flag;
+	int			error;
+
+	if (!xfs_reflink_tracks_reads(ip))
+		return iomap_bio_read_folio_range_sync(iter, folio, pos, len);
+
+	bio_init(&ioend.io_bio, srcmap->bdev, &bvec, 1, REQ_OP_READ);
+	bio_add_folio_nofail(&ioend.io_bio, folio, len,
+			offset_in_folio(folio, pos));
+
+	xfs_reflink_read_start(ip, &ioend, false);
+	nofs_flag = memalloc_nofs_save();
+	error = xfs_ioend_read_extents(&ioend);
+	memalloc_nofs_restore(nofs_flag);
+	xfs_reflink_read_done(ip, &ioend);
+
+	bio_uninit(&ioend.io_bio);
+	return error;
+}
+
 static void
 xfs_end_ioend_write_zoned(
 	struct iomap_ioend	*ioend)
diff --git a/fs/xfs/xfs_ioend.h b/fs/xfs/xfs_ioend.h
index df2675d12..fbdb5eb6c 100644
--- a/fs/xfs/xfs_ioend.h
+++ b/fs/xfs/xfs_ioend.h
@@ -13,5 +13,7 @@ static inline bool xfs_ioend_is_append(struct iomap_ioend *ioend)
 
 void xfs_end_bio(struct bio *bio);
 void xfs_ioend_submit_read(const struct iomap_iter *iter, struct bio *bio);
+int xfs_ioend_read_folio_range(const struct iomap_iter *iter,
+		struct folio *folio, loff_t pos, size_t len);
 
 #endif /* __XFS_IOEND_H */
diff --git a/fs/xfs/xfs_iomap.c b/fs/xfs/xfs_iomap.c
index 74eacabb6..451004032 100644
--- a/fs/xfs/xfs_iomap.c
+++ b/fs/xfs/xfs_iomap.c
@@ -32,6 +32,7 @@
 #include "xfs_rtbitmap.h"
 #include "xfs_icache.h"
 #include "xfs_zone_alloc.h"
+#include "xfs_ioend.h"
 
 #define XFS_ALLOC_ALIGN(mp, off) \
 	(((off) >> mp->m_allocsize_log) << mp->m_allocsize_log)
@@ -94,6 +95,7 @@ xfs_iomap_valid(
 
 const struct iomap_write_ops xfs_iomap_write_ops = {
 	.iomap_valid		= xfs_iomap_valid,
+	.read_folio_range	= xfs_ioend_read_folio_range,
 };
 
 int

-- 
2.51.0

