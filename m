From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 28 Dec 2026 23:36:36 +0100
Subject: [PATCH v2 1/2] null_blk: skip holes in uncached discards
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-submit-null-blk-storage-efficiency-v2-1-23a999e942fa@gmail.com>
References: <20261228-submit-null-blk-storage-efficiency-v2-0-23a999e942fa@gmail.com>
In-Reply-To: <20261228-submit-null-blk-storage-efficiency-v2-0-23a999e942fa@gmail.com>
To: Jens Axboe <axboe@kernel.dk>
Cc: linux-block@vger.kernel.org, Nilay Vaish <nilayvaish@google.com>, 
 Christoph Hellwig <hch@infradead.org>, Chung-Wei Lan <zwwe1f@gmail.com>, 
 Bin Luo <luob87709@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798497398; l=2418;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=LJWy+NtXM0oNJla4iU9JqTSi8Wz1uQN+FksiEpnUswk=;
 b=zgAOqWYexyzRE9WHOAPActd/LttN+EOPHMnkAm6Po+1Qs27RwpPIwqw7HbPJJu/1gs5TJIM/5
 8DjxHSAB0NyBKy1Ojkwk2swGKkPmK1PF+hMT+XHfmemaSUU9RzQMMo4
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A 512 MiB discard with 512-byte logical blocks does a million
XArray lookups under the storage lock even if most of the range
is empty.

Walk the populated pages with xa_for_each_range() and clear the
discarded bits once per page. Limit this to uncached devices with
512-byte blocks, where each sector has a validity bit. Keep the
per-block loop for larger blocks and for cache invalidation.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 drivers/block/null_blk/main.c | 34 ++++++++++++++++++++++++++++++++--
 1 file changed, 32 insertions(+), 2 deletions(-)

diff --git a/drivers/block/null_blk/main.c b/drivers/block/null_blk/main.c
index 4ab89085eb8ddd..7e36195a327bfa 100644
--- a/drivers/block/null_blk/main.c
+++ b/drivers/block/null_blk/main.c
@@ -1206,8 +1206,8 @@ static void copy_from_nullb(struct nullb *nullb, void *dest, loff_t pos,
 	}
 }
 
-blk_status_t null_handle_discard(struct nullb_device *dev,
-				 sector_t sector, sector_t nr_sectors)
+static blk_status_t null_discard_sectors(struct nullb_device *dev,
+					 sector_t sector, sector_t nr_sectors)
 {
 	struct nullb *nullb = dev->nullb;
 	size_t n = nr_sectors << SECTOR_SHIFT;
@@ -1227,6 +1227,36 @@ blk_status_t null_handle_discard(struct nullb_device *dev,
 	return BLK_STS_OK;
 }
 
+blk_status_t null_handle_discard(struct nullb_device *dev,
+				 sector_t sector, sector_t nr_sectors)
+{
+	sector_t end = sector + nr_sectors;
+	struct nullb_page *page;
+	unsigned long index;
+
+	if (null_cache_active(dev->nullb) || dev->blocksize != SECTOR_SIZE ||
+	    !nr_sectors || nr_sectors > SIZE_MAX >> SECTOR_SHIFT ||
+	    (end - 1) >> PAGE_SECTORS_SHIFT > ULONG_MAX)
+		return null_discard_sectors(dev, sector, nr_sectors);
+
+	spin_lock_irq(&dev->nullb->lock);
+	xa_for_each_range(&dev->data, index, page, sector >> PAGE_SECTORS_SHIFT,
+			  (end - 1) >> PAGE_SECTORS_SHIFT) {
+		sector_t start = (sector_t)index << PAGE_SECTORS_SHIFT;
+		unsigned int first = max(sector, start) - start;
+		unsigned int last = min_t(sector_t, end - start, PAGE_SECTORS);
+
+		bitmap_clear(page->bitmap, first, last - first);
+		if (null_page_empty(page)) {
+			xa_erase(&dev->data, index);
+			null_free_page(page);
+		}
+	}
+	spin_unlock_irq(&dev->nullb->lock);
+
+	return BLK_STS_OK;
+}
+
 static blk_status_t null_handle_flush(struct nullb *nullb)
 {
 	int err;

-- 
2.98.0

