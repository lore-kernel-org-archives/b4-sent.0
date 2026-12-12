From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Sat, 12 Dec 2026 16:57:58 +0700
Subject: [PATCH] dm cache: fix discard limits on large origins
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-kbug-l2324-v1-1-1ee8f0815474@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKUaHWsC/yXMQQ5AMBBA0avIrDVpR9PgKmKhDAZBWkQi7q5Yv
 sX/F3hyTB7y6AJHB3te5gAVR1D31dyR4CYYUKJRqFCMdu/EhAlqYTBrMqlTMlpCCFZHLZ/frCh
 /+90OVG/vAe77AQGa5cVuAAAA
X-Change-ID: 20261212-kbug-l2324-629d9048e640
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: Joe Thornber <ejt@redhat.com>, dm-devel@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797069478; l=3806;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=qTYzE5PtiPJhSIA+juGYv1b9wUZg4i/WKi6d4WPYfXA=;
 b=x9XU4HQvE0SAYIPBkiBNGp/yHdEDtxumbhuvqWZSKfMCiXZOwiG0keHQqLaLAn9xbXLl2Hcdl
 ISA/Rtv2IkjBA1167WVICxJQleF49nbKRGzliTe30l+I+X7EZmoVMQB
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When discards are not passed down, set_discard_limits() multiplies the
32-bit discard_block_size by 1024 before widening it, which overflows
on large origins. With 256KiB cache blocks and a 32TiB origin
max_hw_discard_sectors becomes 0 and blkdiscard fails with EOPNOTSUPP.
On bigger origins the discard block reaches 4GiB, which fits neither
discard_granularity nor a bio, so discard cannot work there.

Multiply in 64 bits and cap the result at UINT_MAX. Keep the discard
block below 4GiB. Large origins then have more than 2^14 discard blocks.
Refuse a table that needs more than INT_MAX of them, in place of the
discard block size check that can no longer trigger.

Tested in a KVM guest with no_discard_passdown, 256KiB cache blocks and
dm-zero origins from 1TiB to 16PiB. Above 16TiB discard_max_bytes was 0
and is now 2199023255040, and a whole-device blkdiscard marks every
discard block. A discard bitset saved with the old block size loads
correctly.

Found by a static analysis tool.

Fixes: 08b184514f65 ("dm cache: revert "prevent corruption caused by discard_block_size > cache_block_size"")
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/md/dm-cache-target.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/md/dm-cache-target.c | 14 ++++++++------
 1 file changed, 8 insertions(+), 6 deletions(-)

diff --git a/drivers/md/dm-cache-target.c b/drivers/md/dm-cache-target.c
index 969d60cf653e..0cd572ae4ddc 100644
--- a/drivers/md/dm-cache-target.c
+++ b/drivers/md/dm-cache-target.c
@@ -2377,7 +2377,8 @@ static int create_cache_policy(struct cache *cache, struct cache_args *ca,
 
 /*
  * We want the discard block size to be at least the size of the cache
- * block size and have no more than 2^14 discard blocks across the origin.
+ * block size and have no more than 2^14 discard blocks across the origin,
+ * unless that needs a discard block too big for the discard granularity.
  */
 #define MAX_DISCARD_BLOCKS (1 << 14)
 
@@ -2393,7 +2394,8 @@ static sector_t calculate_discard_block_size(sector_t cache_block_size,
 	sector_t discard_block_size = cache_block_size;
 
 	if (origin_size)
-		while (too_many_discard_blocks(discard_block_size, origin_size))
+		while (too_many_discard_blocks(discard_block_size, origin_size) &&
+		       discard_block_size * 2 <= UINT_MAX >> SECTOR_SHIFT)
 			discard_block_size *= 2;
 
 	return discard_block_size;
@@ -2524,8 +2526,8 @@ static int cache_create(struct cache_args *ca, struct cache **result)
 	discard_block_size =
 		calculate_discard_block_size(cache->sectors_per_block,
 					     cache->origin_sectors);
-	if (discard_block_size > U32_MAX) {
-		*error = "Discard block size exceeds 32 bits";
+	if (dm_sector_div_up(cache->origin_sectors, discard_block_size) > INT_MAX) {
+		*error = "Too many discard blocks";
 		r = -EOVERFLOW;
 		goto bad;
 	}
@@ -3524,8 +3526,8 @@ static void set_discard_limits(struct cache *cache, struct queue_limits *limits)
 
 	if (!cache->features.discard_passdown) {
 		/* No passdown is done so setting own virtual limits */
-		limits->max_hw_discard_sectors = min_t(sector_t, cache->discard_block_size * 1024,
-						       cache->origin_sectors);
+		limits->max_hw_discard_sectors = min3((sector_t)cache->discard_block_size * 1024,
+						      cache->origin_sectors, UINT_MAX);
 		limits->discard_granularity = cache->discard_block_size << SECTOR_SHIFT;
 		return;
 	}

---
base-commit: ddbc383fddf8bd27e9e49401ce775f5ec80b8fbe
change-id: 20261212-kbug-l2324-629d9048e640

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

