From: Peder Bergan <peder.bergan@gmail.com>
Date: Wed, 09 Dec 2026 13:45:20 +0100
Subject: [PATCH 1/2] null_blk: skip holes when discarding uncached backing
 storage
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-submit-null-blk-storage-efficiency-v1-1-fca6d77d843f@gmail.com>
References: <20261209-submit-null-blk-storage-efficiency-v1-0-fca6d77d843f@gmail.com>
In-Reply-To: <20261209-submit-null-blk-storage-efficiency-v1-0-fca6d77d843f@gmail.com>
To: Jens Axboe <axboe@kernel.dk>
Cc: linux-block@vger.kernel.org, Nilay Vaish <nilayvaish@google.com>, 
 Christoph Hellwig <hch@infradead.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796820326; l=2926;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=B02TpP+jwrfuXcjUpKSxAJ++bzziuTbCEZ4y9m/cvww=;
 b=jtEN6ZJhBTdgapcpUc0e+b58G/v+W2O7e9/Y75SoH//7+c+kjinx/nQP4fnBUulksIvRvdQW6
 wqgAFsQKQ+cBLD43kAlSD5SRSyvT0+EUGIYUgTs4qFAN0yAweHleo9I
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A sparse discard performs one radix-tree lookup per logical block while
the storage lock is held, even when there is no data in the requested
range. Iterate populated pages and update only the validity bits that
the existing discard stride covers.

Keep the cached discard path, which also updates the writeback cache.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 drivers/block/null_blk/main.c | 46 +++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 46 insertions(+)

diff --git a/drivers/block/null_blk/main.c b/drivers/block/null_blk/main.c
index 726c8c58aff486..ad4475933a0166 100644
--- a/drivers/block/null_blk/main.c
+++ b/drivers/block/null_blk/main.c
@@ -1206,14 +1206,59 @@ static void copy_from_nullb(struct nullb *nullb, void *dest, loff_t pos,
 	}
 }
 
+static void null_discard_sparse(struct nullb *nullb, sector_t sector,
+				sector_t end, unsigned int stride)
+{
+	struct radix_tree_root *root = &nullb->dev->data;
+	struct radix_tree_iter iter;
+	void __rcu **slot;
+
+	radix_tree_for_each_slot(slot, root, &iter, sector >> PAGE_SECTORS_SHIFT) {
+		sector_t page_sector = (sector_t)iter.index << PAGE_SECTORS_SHIFT;
+		sector_t pos = max(sector, page_sector);
+		sector_t limit = min(end, page_sector + PAGE_SECTORS);
+		struct nullb_page *page;
+
+		if (page_sector >= end)
+			break;
+
+		/* Keep the original logical block stride across backing pages. */
+		pos = sector + round_up(pos - sector, (sector_t)stride);
+		if (pos >= limit)
+			continue;
+		page = radix_tree_deref_slot_protected(slot, &nullb->lock);
+		if (stride == 1)
+			bitmap_clear(page->bitmap, pos & SECTOR_MASK, limit - pos);
+		else
+			for (; pos < limit; pos += stride)
+				__clear_bit(pos & SECTOR_MASK, page->bitmap);
+
+		if (null_page_empty(page)) {
+			radix_tree_iter_delete(root, &iter, slot);
+			null_free_page(page);
+			/* The final 32-bit chunk can wrap both cursor fields. */
+			if (!IS_ENABLED(CONFIG_64BIT) && !iter.index &&
+			    !iter.next_index)
+				break;
+		}
+	}
+}
+
 blk_status_t null_handle_discard(struct nullb_device *dev,
 				 sector_t sector, sector_t nr_sectors)
 {
 	struct nullb *nullb = dev->nullb;
 	size_t n = nr_sectors << SECTOR_SHIFT;
+	sector_t end = sector + (n >> SECTOR_SHIFT);
+	unsigned int stride = dev->blocksize >> SECTOR_SHIFT;
 	size_t temp;
 
 	spin_lock_irq(&nullb->lock);
+	if (!null_cache_active(nullb) && n && stride &&
+	    (end - 1) >> PAGE_SECTORS_SHIFT <= ULONG_MAX) {
+		null_discard_sparse(nullb, sector, end, stride);
+		goto unlock;
+	}
 	while (n > 0) {
 		temp = min_t(size_t, n, dev->blocksize);
 		null_free_sector(nullb, sector, false);
@@ -1222,6 +1267,7 @@ blk_status_t null_handle_discard(struct nullb_device *dev,
 		sector += temp >> SECTOR_SHIFT;
 		n -= temp;
 	}
+unlock:
 	spin_unlock_irq(&nullb->lock);
 
 	return BLK_STS_OK;

-- 
2.56.1

