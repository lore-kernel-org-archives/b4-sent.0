From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 28 Dec 2026 23:36:37 +0100
Subject: [PATCH v2 2/2] null_blk: batch uncached I/O to full backing pages
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-submit-null-blk-storage-efficiency-v2-2-23a999e942fa@gmail.com>
References: <20261228-submit-null-blk-storage-efficiency-v2-0-23a999e942fa@gmail.com>
In-Reply-To: <20261228-submit-null-blk-storage-efficiency-v2-0-23a999e942fa@gmail.com>
To: Jens Axboe <axboe@kernel.dk>
Cc: linux-block@vger.kernel.org, Nilay Vaish <nilayvaish@google.com>, 
 Christoph Hellwig <hch@infradead.org>, Chung-Wei Lan <zwwe1f@gmail.com>, 
 Bin Luo <luob87709@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798497398; l=3280;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=01GnuPLrkFq++l9NEJa0uzbCKimNJ0CCJwKppuEzzQ8=;
 b=5W875AW9iN1JZL55d5IQLG/+7iZJAErGbker4eE+YUeT7zAOVn6OY5ZRv10TF7G49mYcMzMUJ
 10F/jGE/TgLBs7Wd9gkVHYrysJroNk3U72l8jB5BQohF9um9Y9QDEaY
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With 512-byte logical blocks, copying a 4 KiB page takes eight
lookups of the same backing page and eight copies.

For an aligned full-page write, copy once and set all the sector
bits together. Copy a full page on read only if every sector is
valid. Keep the per-block copies for partial vectors, cached I/O
and FUA writes.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 drivers/block/null_blk/main.c | 35 ++++++++++++++++++++++++++---------
 1 file changed, 26 insertions(+), 9 deletions(-)

diff --git a/drivers/block/null_blk/main.c b/drivers/block/null_blk/main.c
index 7e36195a327bfa..84d0f5d69d8be2 100644
--- a/drivers/block/null_blk/main.c
+++ b/drivers/block/null_blk/main.c
@@ -1151,9 +1151,16 @@ static size_t null_block_span(struct nullb_device *dev, loff_t pos, size_t len,
 	return min_t(size_t, bs - (pos & (bs - 1)), len);
 }
 
+static bool null_can_batch(struct nullb_device *dev, loff_t pos, size_t len)
+{
+	return len == PAGE_SIZE && !offset_in_page(pos) &&
+		dev->blocksize == SECTOR_SIZE;
+}
+
 static blk_status_t copy_to_nullb(struct nullb *nullb, void *source,
 				  loff_t pos, size_t n, bool is_fua)
 {
+	bool cached = null_cache_active(nullb);
 	size_t temp, count = 0;
 	struct nullb_page *t_page;
 	sector_t sector;
@@ -1161,19 +1168,24 @@ static blk_status_t copy_to_nullb(struct nullb *nullb, void *source,
 	while (count < n) {
 		temp = null_block_span(nullb->dev, pos, n - count, &sector);
 
-		if (null_cache_active(nullb) && !is_fua)
+		if (cached && !is_fua)
 			null_make_cache_space(nullb, PAGE_SIZE);
 
-		t_page = null_insert_page(nullb, sector,
-			!null_cache_active(nullb) || is_fua);
+		t_page = null_insert_page(nullb, sector, !cached || is_fua);
 		if (!t_page)
 			return BLK_STS_NOSPC;
 
+		if (!cached && !is_fua &&
+		    null_can_batch(nullb->dev, pos, n - count)) {
+			temp = PAGE_SIZE;
+			bitmap_set(t_page->bitmap, 0, PAGE_SECTORS);
+		} else {
+			__set_bit(sector & SECTOR_MASK, t_page->bitmap);
+		}
+
 		memcpy_to_page(t_page->page, offset_in_page(pos),
 			       source + count, temp);
 
-		__set_bit(sector & SECTOR_MASK, t_page->bitmap);
-
 		if (is_fua)
 			null_free_sector(nullb, sector, true);
 
@@ -1186,6 +1198,7 @@ static blk_status_t copy_to_nullb(struct nullb *nullb, void *source,
 static void copy_from_nullb(struct nullb *nullb, void *dest, loff_t pos,
 			    size_t n)
 {
+	bool cached = null_cache_active(nullb);
 	size_t temp, count = 0;
 	struct nullb_page *t_page;
 	sector_t sector;
@@ -1193,13 +1206,17 @@ static void copy_from_nullb(struct nullb *nullb, void *dest, loff_t pos,
 	while (count < n) {
 		temp = null_block_span(nullb->dev, pos, n - count, &sector);
 
-		t_page = null_lookup_page(nullb, sector, false,
-			!null_cache_active(nullb));
-		if (t_page)
+		t_page = null_lookup_page(nullb, sector, false, !cached);
+		if (t_page) {
+			if (!cached &&
+			    null_can_batch(nullb->dev, pos, n - count) &&
+			    bitmap_full(t_page->bitmap, PAGE_SECTORS))
+				temp = PAGE_SIZE;
 			memcpy_from_page(dest + count, t_page->page,
 					 offset_in_page(pos), temp);
-		else
+		} else {
 			memset(dest + count, 0, temp);
+		}
 
 		count += temp;
 		pos += temp;

-- 
2.98.0

