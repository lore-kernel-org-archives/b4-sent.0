From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 08:02:35 +0100
Subject: [PATCH v5 3/9] ntfs: read pages past the initialized size of a
 compressed file as zeroes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-ntfs-compress-fix-v5-3-517df975741c@proton.me>
References: <20261221-b4-ntfs-compress-fix-v5-0-517df975741c@proton.me>
In-Reply-To: <20261221-b4-ntfs-compress-fix-v5-0-517df975741c@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4831;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=uMw4VNM0Htm6XBHuP3oi2pcuwRj1LLzVx01sH6jRilk=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN85wsD7XWtMx+Jf+6vLHbW7fVbN41OwGXY51XTJeId
 /1c9HNyRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACYybxcjw/2GL2tO/bPnyv35
 q+mavMmSKUKrLi74NO1fkMqCD+tfppozMvROl34ju+zomjka4j9ma5rfefJX27E+Vs5g6rMHSZ0
 fH3IBAA==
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
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
Tested-by: Baolin Liu <liubaolin@kylinos.cn>
---
 fs/ntfs/compress.c | 49 +++++++++++++++++++++++++++----------------------
 1 file changed, 27 insertions(+), 22 deletions(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 3de81d92b53..080bfd5e111 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -476,7 +476,7 @@ int ntfs_read_compressed_block(struct folio *folio)
 {
 	struct page *page = &folio->page;
 	loff_t i_size;
-	s64 initialized_size;
+	s64 initialized_size, data_size, data_pages;
 	struct address_space *mapping = folio->mapping;
 	struct ntfs_inode *ni = NTFS_I(mapping->host);
 	struct ntfs_volume *vol = ni->vol;
@@ -527,6 +527,27 @@ int ntfs_read_compressed_block(struct folio *folio)
 		return -EIO;
 	}
 
+	read_lock_irqsave(&ni->size_lock, flags);
+	i_size = i_size_read(VFS_I(ni));
+	initialized_size = ni->initialized_size;
+	read_unlock_irqrestore(&ni->size_lock, flags);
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
+		zero_user_segments(page, 0, PAGE_SIZE, 0, 0);
+		ntfs_debug("Compressed read past the initialized data.");
+		SetPageUptodate(page);
+		unlock_page(page);
+		return 0;
+	}
+
 	pages = kmalloc_objs(struct page *, nr_pages, GFP_NOFS);
 	completed_pages = kmalloc_objs(int, nr_pages + 1, GFP_NOFS);
 
@@ -549,24 +570,7 @@ int ntfs_read_compressed_block(struct folio *folio)
 	 * The remaining pages need to be allocated and inserted into the page
 	 * cache, alignment guarantees keep all the below much simpler. (-8
 	 */
-	read_lock_irqsave(&ni->size_lock, flags);
-	i_size = i_size_read(VFS_I(ni));
-	initialized_size = ni->initialized_size;
-	read_unlock_irqrestore(&ni->size_lock, flags);
-	max_page = ((i_size + PAGE_SIZE - 1) >> PAGE_SHIFT) -
-			offset;
-	/* Is the page fully outside i_size? (truncate in progress) */
-	if (xpage >= max_page) {
-		kfree(pages);
-		kfree(completed_pages);
-		zero_user_segments(page, 0, PAGE_SIZE, 0, 0);
-		ntfs_debug("Compressed read outside i_size - truncated?");
-		SetPageUptodate(page);
-		unlock_page(page);
-		return 0;
-	}
-	if (nr_pages < max_page)
-		max_page = nr_pages;
+	max_page = min_t(s64, data_pages - offset, nr_pages);
 
 	for (i = 0; i < max_page; i++, offset++) {
 		if (i != xpage)
@@ -613,10 +617,11 @@ int ntfs_read_compressed_block(struct folio *folio)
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

