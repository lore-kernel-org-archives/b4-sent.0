From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:25:50 +0100
Subject: [PATCH v13 01/22] iomap: punch out a run of clean blocks in one
 call
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v13-1-6c1c5ef47a43@proton.me>
References: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
In-Reply-To: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5154;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=vboP4PDhmabNVmFrXHKdskrybui+Kr839b90FYWaPHo=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNw/3Zz24xVa38PfvQmi2CjGJXO+TX7D2zL29jirXLi
 fkHtjNt7yhlYRDjYpAVU2Tp+H8jxCfk26dlcVp9MHNYmUCGMHBxCsBEHr1l+B8SvPDZi8juuUcK
 hbduWMOb2x71s5vvvyL7jtC4jf2TVisx/Hc8uqXt1WxXlr0BfRdWsoSzcn+K1o60Cn3TmcNybeX
 +32wA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iomap_write_delalloc_ifs_punch() calls ->punch() once for every clean
block of a dirty folio. A file system that reserves delayed allocation
space in units larger than a block can release a unit only when one call
covers it whole. ntfs reserves whole clusters and uses 512 byte blocks,
so with 1 KiB clusters a buffered write into a hole that fails after
zeroing the first cluster of a 4 KiB folio leaves the other three
clusters of that folio reserved, and writeback later allocates them.

Pass each range of contiguous clean blocks to ->punch() in one call.
The clean blocks at the start of a dirty folio join the range that ends
there, and the clean blocks at the end of the part of the folio being
scanned are left to the next punch, which also covers what follows
them: the next folio, the gap to the next cached data, or the range past
the end of the scan. Otherwise a clean 1 KiB cluster that straddles
the end of the scan, which stops at the block that holds EOF, still goes
to ->punch() in two parts and stays reserved. The blocks left over
are punched after their folio is unlocked, as the range past the end
of the scan always was. XFS and ext4 punch any range they are given,
so for them this only means fewer calls.

Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/iomap/buffered-io.c | 68 +++++++++++++++++++++++++++++---------------------
 1 file changed, 39 insertions(+), 29 deletions(-)

diff --git a/fs/iomap/buffered-io.c b/fs/iomap/buffered-io.c
index 25915c0f5e1..35969318a57 100644
--- a/fs/iomap/buffered-io.c
+++ b/fs/iomap/buffered-io.c
@@ -1350,33 +1350,41 @@ int iomap_fsverity_write(struct file *file, loff_t pos, size_t length,
 }
 EXPORT_SYMBOL_GPL(iomap_fsverity_write);
 
+/*
+ * When we have per-block dirty tracking, there can be blocks within a folio
+ * which are marked uptodate but not dirty.  In that case it is necessary to
+ * punch out such blocks to avoid leaking any delalloc blocks.
+ *
+ * A file system that reserves space in units larger than a block can only
+ * release a unit that one ->punch() call covers whole, so pass every clean
+ * range in one call: the clean blocks before the first dirty block join the
+ * range that ends at start_byte, and clean blocks at the end of the range are
+ * not punched here but left to the next punch, which also covers what follows
+ * them.
+ */
 static void iomap_write_delalloc_ifs_punch(struct inode *inode,
-		struct folio *folio, loff_t start_byte, loff_t end_byte,
-		struct iomap *iomap, iomap_punch_t punch)
+		struct folio *folio, loff_t *punch_start_byte, loff_t start_byte,
+		loff_t end_byte, struct iomap *iomap, iomap_punch_t punch)
 {
-	unsigned int first_blk, last_blk;
-	loff_t last_byte;
 	u8 blkbits = inode->i_blkbits;
-	struct iomap_folio_state *ifs;
-
-	/*
-	 * When we have per-block dirty tracking, there can be
-	 * blocks within a folio which are marked uptodate
-	 * but not dirty. In that case it is necessary to punch
-	 * out such blocks to avoid leaking any delalloc blocks.
-	 */
-	ifs = folio->private;
-	if (!ifs)
-		return;
-
-	last_byte = min_t(loff_t, end_byte - 1, folio_next_pos(folio) - 1);
-	first_blk = offset_in_folio(folio, start_byte) >> blkbits;
-	last_blk = offset_in_folio(folio, last_byte) >> blkbits;
-	while ((first_blk = ifs_next_clean_block(folio, first_blk, last_blk))
-		       <= last_blk) {
-		punch(inode, folio_pos(folio) + (first_blk << blkbits),
-				1 << blkbits, iomap);
-		first_blk++;
+	loff_t last_byte = min_t(loff_t, end_byte - 1,
+				 folio_next_pos(folio) - 1);
+	unsigned int start_blk = offset_in_folio(folio, start_byte) >> blkbits;
+	unsigned int last_blk = offset_in_folio(folio, last_byte) >> blkbits;
+	unsigned int blk;
+
+	while ((blk = ifs_next_dirty_block(folio, start_blk, last_blk)) <=
+			last_blk) {
+		loff_t pos = folio_pos(folio) + ((loff_t)blk << blkbits);
+
+		if (pos > *punch_start_byte)
+			punch(inode, *punch_start_byte,
+			      pos - *punch_start_byte, iomap);
+		start_blk = ifs_next_clean_block(folio, blk + 1, last_blk);
+		/* u64: the last folio of a file can end at 2^63 */
+		*punch_start_byte = min_t(u64, last_byte + 1,
+				(u64)folio_pos(folio) +
+				((u64)start_blk << blkbits));
 	}
 }
 
@@ -1387,16 +1395,18 @@ static void iomap_write_delalloc_punch(struct inode *inode, struct folio *folio,
 	if (!folio_test_dirty(folio))
 		return;
 
-	/* if dirty, punch up to offset */
+	if (folio->private) {
+		iomap_write_delalloc_ifs_punch(inode, folio, punch_start_byte,
+				start_byte, end_byte, iomap, punch);
+		return;
+	}
+
+	/* Without per-block state the whole folio is dirty. */
 	if (start_byte > *punch_start_byte) {
 		punch(inode, *punch_start_byte, start_byte - *punch_start_byte,
 				iomap);
 	}
 
-	/* Punch non-dirty blocks within folio */
-	iomap_write_delalloc_ifs_punch(inode, folio, start_byte, end_byte,
-			iomap, punch);
-
 	/*
 	 * Make sure the next punch start is correctly bound to
 	 * the end of this data range, not the end of the folio.

-- 
2.56.1

