From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 10 Dec 2026 21:58:41 +0100
Subject: [PATCH 3/5] ntfs: read pages past the initialized size of a
 compressed file as zeroes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ntfs-compress-fix-v1-3-e47c6b90a93d@proton.me>
References: <20261210-b4-ntfs-compress-fix-v1-0-e47c6b90a93d@proton.me>
In-Reply-To: <20261210-b4-ntfs-compress-fix-v1-0-e47c6b90a93d@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3916;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=UQWZAn52CDFWa7sa2uNrTzElHM3yJpgblx/8b9eYBCo=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmxpoXrxjLkvlV4lnrM4dDx0jd4jVqXHuSbTfJ8J/NidY
 vO3S3FbRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACbiKcrwP0Kk5fO0uDKRymkO
 oRknN1gHpEyr2W+/YYKVh83+4p2TVzL8U8g5d0s8u6Vq2sKu+lvyN75vO36ie8WV/yxyHq5pdg4
 feAE=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A write that extends a compressed file raises i_size before
the initialized size and then reads the rest of the last compression
block through read_mapping_folio(). If the old end of the file lies
inside that block, the pages after it are now inside i_size,
so ntfs_read_compressed_block() looks for them in the compressed data.
When the compressed data ends where the old data ended, the decompressor
stops there and never fills the requested page:

  ntfs_read_compressed_block(): Still have pages left! Terminating
  them with extreme prejudice.  Inode 0x43, page index 0x5.

The read returns -EIO and the write fails. It fails this way every time
when appending to a compressed file written by ntfs-3g, if the size
of the file is a multiple of the page size but not of the compression
block size. This driver compresses whole blocks, so the compressed data
of a block it wrote does not end early.

Data past the initialized size reads as zeroes and need not be on disk.
Limit the pages that are read from the compression block to the smaller
of i_size and the initialized size, zero a requested page that lies
wholly past that limit, and treat a compression block that starts
at or after it as sparse, as one past i_size already is.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/compress.c | 26 ++++++++++++++++----------
 1 file changed, 16 insertions(+), 10 deletions(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 15c5bb66240..485c202565a 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -475,7 +475,7 @@ int ntfs_read_compressed_block(struct folio *folio)
 {
 	struct page *page = &folio->page;
 	loff_t i_size;
-	s64 initialized_size;
+	s64 initialized_size, data_size, data_pages;
 	struct address_space *mapping = folio->mapping;
 	struct ntfs_inode *ni = NTFS_I(mapping->host);
 	struct ntfs_volume *vol = ni->vol;
@@ -552,10 +552,16 @@ int ntfs_read_compressed_block(struct folio *folio)
 	i_size = i_size_read(VFS_I(ni));
 	initialized_size = ni->initialized_size;
 	read_unlock_irqrestore(&ni->size_lock, flags);
-	max_page = ((i_size + PAGE_SIZE - 1) >> PAGE_SHIFT) -
-			offset;
-	/* Is the page fully outside i_size? (truncate in progress) */
-	if (xpage >= max_page) {
+	/*
+	 * Data past the initialized size reads as zeroes and need not be on
+	 * disk.  A write that extends the file reads the rest of its last
+	 * compression block after raising i_size, so such pages must read as
+	 * zeroes rather than be looked for in the compressed data.
+	 */
+	data_size = min_t(s64, i_size, initialized_size);
+	data_pages = (data_size + PAGE_SIZE - 1) >> PAGE_SHIFT;
+	/* Is the page fully outside the data? */
+	if (index >= data_pages) {
 		kfree(pages);
 		kfree(completed_pages);
 		zero_user_segments(page, 0, PAGE_SIZE, 0, 0);
@@ -564,8 +570,7 @@ int ntfs_read_compressed_block(struct folio *folio)
 		unlock_page(page);
 		return 0;
 	}
-	if (nr_pages < max_page)
-		max_page = nr_pages;
+	max_page = min_t(s64, data_pages - offset, nr_pages);
 
 	for (i = 0; i < max_page; i++, offset++) {
 		if (i != xpage)
@@ -612,10 +617,11 @@ int ntfs_read_compressed_block(struct folio *folio)
 	vcn = start_vcn;
 	start_vcn += cb_clusters;
 	/*
-	 * A cb starting at or after EOF may be unallocated, so treat it
-	 * as sparse rather than failing the runlist lookup below.
+	 * A cb starting at or after EOF may be unallocated, and one starting
+	 * at or after the initialized size holds no data, so treat it as
+	 * sparse rather than failing the runlist lookup below.
 	 */
-	if (ntfs_cluster_to_bytes(vol, vcn) >= i_size)
+	if (ntfs_cluster_to_bytes(vol, vcn) >= data_size)
 		goto sparse_cb;
 	for (; vcn < start_vcn; vcn++) {
 		bool is_retry = false;

-- 
2.56.1

