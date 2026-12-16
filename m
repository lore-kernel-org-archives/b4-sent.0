From: Bin Luo <luob87709@gmail.com>
To: Jens Axboe <axboe@kernel.dk>
Cc: linux-block@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] null_blk: clamp cache flush and discard chunks to
 PAGE_SIZE
Date: Wed, 16 Dec 2026 13:24:51 +0800
Message-ID: <20261216052451.482-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797398691; l=3771;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=J/kKHhZqZXqUxZzeXBLEHlY47sdZbto54Ek8gE8hYYA=;
 b=XQG95I45mvIAqg09sUzofj9rG76cBx41309GKP+HtCkAYiTZX+Zx1rMj943x84emyDE0ReOH9
 si5iFhV7mMrB+uo/7D+ZDU1PQy/5IHnJK4WHr3cByuDoHR7Y/cxV8t6
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

Each page tracked in a memory-backed null_blk device's cache and data
radix trees is allocated as a single order-0 page (PAGE_SIZE) in
null_alloc_page().  After commit addc3a68de85 ("null_blk: Don't bother
validating blocksize") delegated block size validation to
blk_validate_limits() and commit 47dd67532303 ("block/bdev: lift block
size restrictions to 64k") raised BLK_MAX_BLOCK_SIZE to SZ_64K when
CONFIG_TRANSPARENT_HUGEPAGE is enabled, null_blk accepts logical block
sizes larger than PAGE_SIZE (e.g., 8K..64K on 4K-page systems).

While copy_to_nullb() and copy_from_nullb() already clamp each transfer
iteration to PAGE_SIZE - offset_in_page(pos), two paths still assume
dev->blocksize <= PAGE_SIZE:

1. null_flush_cache_page() copies nullb->dev->blocksize bytes directly
   between kmap_local_page() mappings of single PAGE_SIZE pages.  With
   memory_backed=1, cache_size>0, and blocksize=65536 on a 4K-page
   kernel, flushing the cache performs a 64K memcpy() across 4K pages,
   immediately triggering a KASAN slab-out-of-bounds read and corrupting
   up to 60K of adjacent kernel memory with user data:

     BUG: KASAN: slab-out-of-bounds in null_make_cache_space+0x4e7/0x9f0
     Read of size 65536 at addr ffff88800dd43000 by task kworker/0:1H/75
      __asan_memcpy+0x23/0x60
      null_make_cache_space+0x4e7/0x9f0
      null_queue_rq+0x9c5/0xc50
     Oops: general protection fault, probably for non-canonical address 0xeb4b474b4b4b4b50: 0000 [#1] SMP KASAN PTI
     KASAN: maybe wild-memory-access in range [0x5a5a5a5a5a5a5a80-0x5a5a5a5a5a5a5a87]

2. null_handle_discard() steps by dev->blocksize instead of at most
   PAGE_SIZE, calling null_free_sector() only on the first page of each
   logical block and leaving the remaining pages (e.g., 60K of a 64K
   block) populated with stale data.

Clamp the per-page copy size and loop stride in null_flush_cache_page()
and the per-iteration discard step in null_handle_discard() to
min_t(..., dev->blocksize, PAGE_SIZE).

Fixes: 47dd67532303 ("block/bdev: lift block size restrictions to 64k")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/block/null_blk/main.c | 10 ++++++----
 1 file changed, 6 insertions(+), 4 deletions(-)

diff --git a/drivers/block/null_blk/main.c b/drivers/block/null_blk/main.c
index ec0d7ba..a3bfaf8 100644
--- a/drivers/block/null_blk/main.c
+++ b/drivers/block/null_blk/main.c
@@ -1049,6 +1049,8 @@ static int null_flush_cache_page(struct nullb *nullb, struct nullb_page *c_page)
 {
 	int i;
 	unsigned int offset;
+	unsigned int chunk = min_t(unsigned int, nullb->dev->blocksize,
+				   PAGE_SIZE);
 	u64 idx;
 	struct nullb_page *t_page, *ret;
 	void *dst, *src;
@@ -1075,11 +1077,10 @@ static int null_flush_cache_page(struct nullb *nullb, struct nullb_page *c_page)
 	dst = kmap_local_page(t_page->page);
 
 	for (i = 0; i < PAGE_SECTORS;
-			i += (nullb->dev->blocksize >> SECTOR_SHIFT)) {
+			i += (chunk >> SECTOR_SHIFT)) {
 		if (test_bit(i, c_page->bitmap)) {
 			offset = (i << SECTOR_SHIFT);
-			memcpy(dst + offset, src + offset,
-				nullb->dev->blocksize);
+			memcpy(dst + offset, src + offset, chunk);
 			__set_bit(i, t_page->bitmap);
 		}
 	}
@@ -1211,11 +1212,12 @@ blk_status_t null_handle_discard(struct nullb_device *dev,
 {
 	struct nullb *nullb = dev->nullb;
 	size_t n = nr_sectors << SECTOR_SHIFT;
+	size_t step = min_t(size_t, dev->blocksize, PAGE_SIZE);
 	size_t temp;
 
 	spin_lock_irq(&nullb->lock);
 	while (n > 0) {
-		temp = min_t(size_t, n, dev->blocksize);
+		temp = min(n, step);
 		null_free_sector(nullb, sector, false);
 		if (null_cache_active(nullb))
 			null_free_sector(nullb, sector, true);
-- 
2.43.0


