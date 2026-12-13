From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Sun, 13 Dec 2026 09:33:54 +0700
Subject: [PATCH v2] dm cache: fix discard limits on large origins
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-kbug-l2324-v2-1-242c2468865b@gmail.com>
X-B4-Tracking: v=1; b=H4sIABEEHmsC/22Nyw6CMBBFf4XM2pp2rAiu/A/DgsdQRnmYFoiG9
 N9tcWvu6iT3nruBI8vk4JpsYGllx9MYAA8J1F05GhLcBAaUmCpUKJ7VYkSPJ9QixbzJpc4o1RL
 C4GWp5fcuuxc/dkv1oHqOhtjo2M2T/exvq4q9v+JViRCirJWZOuuLvpmh5P5YTwMU3vsvtJpoF
 LYAAAA=
X-Change-ID: 20261212-kbug-l2324-629d9048e640
To: Alasdair Kergon <agk@redhat.com>, Mike Snitzer <snitzer@kernel.org>, 
 Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: Joe Thornber <ejt@redhat.com>, dm-devel@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797129234; l=5237;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=YWr/Zi5hiHO2O2PjDCxg5BTSmzOS70bGm8Q16+ZF4Qs=;
 b=l5fniSD7srorjA9gWORHteZaQbsk/e7X9Hso/hXf6lbslJ4xzBJZVwc2ko9U+voIXwOX+exOV
 rrcpr+6bSZPDDsCUZ/qXhpL92c7xhI9nISAz9ysH90k7bqD7BvfQ28H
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
Refuse a table that needs more than 2^24 of them, in place of the
discard block size check that can no longer trigger. Every table
accepted before needs fewer. The limit bounds the bitset, which is
written bit by bit at every suspend. Removing a 16PiB test device, with
2^23 discard blocks, took about 0.6s, and a 1PiB one under 0.1s.

Tested in a KVM guest with no_discard_passdown, 256KiB cache blocks and
dm-zero origins from 1TiB to 32PiB. Above 16TiB discard_max_bytes was 0
and is now 2199023255040, and a whole-device blkdiscard marks every
discard block. A discard bitset saved with the old block size loads
correctly.

Found by a static analysis tool.

Fixes: 08b184514f65 ("dm cache: revert "prevent corruption caused by discard_block_size > cache_block_size"")
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Changes in v2:
- Refuse a table that needs more than 2^24 discard blocks instead of more than INT_MAX, and state the cost of writing the discard bitset at suspend
- v1: https://lore.kernel.org/all/20261212-kbug-l2324-v1-1-1ee8f0815474@gmail.com/

This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/md/dm-cache-target.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/md/dm-cache-target.c | 21 +++++++++++++--------
 1 file changed, 13 insertions(+), 8 deletions(-)

diff --git a/drivers/md/dm-cache-target.c b/drivers/md/dm-cache-target.c
index 969d60cf653e..fedcb9344c91 100644
--- a/drivers/md/dm-cache-target.c
+++ b/drivers/md/dm-cache-target.c
@@ -2377,9 +2377,12 @@ static int create_cache_policy(struct cache *cache, struct cache_args *ca,
 
 /*
  * We want the discard block size to be at least the size of the cache
- * block size and have no more than 2^14 discard blocks across the origin.
+ * block size and have no more than 2^14 discard blocks across the origin,
+ * unless that needs a discard block too big for the discard granularity.
+ * Then there are more, but never more than 2^24.
  */
 #define MAX_DISCARD_BLOCKS (1 << 14)
+#define DISCARD_BLOCKS_LIMIT (1 << 24)
 
 static bool too_many_discard_blocks(sector_t discard_block_size,
 				    sector_t origin_size)
@@ -2393,7 +2396,8 @@ static sector_t calculate_discard_block_size(sector_t cache_block_size,
 	sector_t discard_block_size = cache_block_size;
 
 	if (origin_size)
-		while (too_many_discard_blocks(discard_block_size, origin_size))
+		while (too_many_discard_blocks(discard_block_size, origin_size) &&
+		       discard_block_size * 2 <= UINT_MAX >> SECTOR_SHIFT)
 			discard_block_size *= 2;
 
 	return discard_block_size;
@@ -2422,6 +2426,7 @@ static int cache_create(struct cache_args *ca, struct cache **result)
 	struct dm_target *ti = ca->ti;
 	dm_block_t origin_blocks;
 	sector_t discard_block_size;
+	sector_t discard_nr_blocks;
 	struct dm_cache_metadata *cmd;
 	bool may_format = ca->features.mode == CM_WRITE;
 
@@ -2524,14 +2529,14 @@ static int cache_create(struct cache_args *ca, struct cache **result)
 	discard_block_size =
 		calculate_discard_block_size(cache->sectors_per_block,
 					     cache->origin_sectors);
-	if (discard_block_size > U32_MAX) {
-		*error = "Discard block size exceeds 32 bits";
+	discard_nr_blocks = dm_sector_div_up(cache->origin_sectors, discard_block_size);
+	if (discard_nr_blocks > DISCARD_BLOCKS_LIMIT) {
+		*error = "Too many discard blocks";
 		r = -EOVERFLOW;
 		goto bad;
 	}
 	cache->discard_block_size = discard_block_size;
-	cache->discard_nr_blocks = to_dblock(dm_sector_div_up(cache->origin_sectors,
-							      cache->discard_block_size));
+	cache->discard_nr_blocks = to_dblock(discard_nr_blocks);
 	cache->discard_bitset = alloc_bitset(from_dblock(cache->discard_nr_blocks));
 	if (!cache->discard_bitset) {
 		*error = "could not allocate discard bitset";
@@ -3524,8 +3529,8 @@ static void set_discard_limits(struct cache *cache, struct queue_limits *limits)
 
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

