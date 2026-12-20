From: Peder Bergan <peder.bergan@gmail.com>
Date: Sun, 20 Dec 2026 09:25:50 +0100
Subject: [PATCH 2/4] btrfs: defrag: reuse the extent map from the lookahead
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-perf-btrfs-defrag-series-v1-2-bfb7b5e7c95e@gmail.com>
References: <20261220-perf-btrfs-defrag-series-v1-0-bfb7b5e7c95e@gmail.com>
In-Reply-To: <20261220-perf-btrfs-defrag-series-v1-0-bfb7b5e7c95e@gmail.com>
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797755328; l=4660;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=ES8Ghlb6+GMatC9S+QE8uoO8GT/+xGbagf3GdY0klgU=;
 b=V6omhoQRxbnLShL+CIP1uvLnn2reY0I49xwZ9BLGl6+2YuyOfIzZwth8723GAm9cVDsXmw0pO
 FHliaCKo6ROC79gTUbn0CGdx3+iwXkDbFFcDimgqdFZ8sHgOYJCbR0A
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When deciding whether to start a target, we look up the extent at
the end of the current extent. The next iteration starts at that
same offset. Dropping the map immediately can force a second tree
search since defrag_get_extent() does not populate the map cache.

Pass the referenced map to the next iteration, including when it
describes a hole. Run the usual eligibility checks on it and drop
any unused reference when the scan ends. Keep the two passes
independent so the locked scan still revalidates the targets.

For a 4 MiB file with alternating 4 KiB extents and holes this
reduces defrag_lookup_extent() calls from 1536 to 1025.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 fs/btrfs/defrag.c | 63 +++++++++++++++++++++++++------------------------------
 1 file changed, 29 insertions(+), 34 deletions(-)

diff --git a/fs/btrfs/defrag.c b/fs/btrfs/defrag.c
index 435d547250d4a3..87aa7b1d36b907 100644
--- a/fs/btrfs/defrag.c
+++ b/fs/btrfs/defrag.c
@@ -798,47 +798,26 @@ static u32 get_extent_max_capacity(const struct btrfs_fs_info *fs_info,
 	return fs_info->max_extent_size;
 }
 
-static bool defrag_check_next_extent(struct inode *inode, struct extent_map *em,
-				     u32 extent_thresh, u64 newer_than, bool locked)
+static bool defrag_check_next_extent(struct btrfs_fs_info *fs_info,
+				     const struct extent_map *next,
+				     u32 extent_thresh, u64 newer_than)
 {
-	struct btrfs_fs_info *fs_info = inode_to_fs_info(inode);
-	struct extent_map *next;
-	const u64 em_end = btrfs_extent_map_end(em);
-	bool ret = false;
-
-	/* This is the last extent */
-	if (em_end >= i_size_read(inode))
-		return false;
-
-	/*
-	 * Here we need to pass @newer_then when checking the next extent, or
-	 * we will hit a case we mark current extent for defrag, but the next
-	 * one will not be a target.
-	 * This will just cause extra IO without really reducing the fragments.
-	 */
-	next = defrag_lookup_extent(inode, em_end, newer_than, locked);
 	/* No more em or hole */
 	if (!next || next->disk_bytenr >= EXTENT_MAP_LAST_BYTE)
-		goto out;
+		return false;
 	if (next->flags & EXTENT_FLAG_PREALLOC)
-		goto out;
+		return false;
 	/*
 	 * If the next extent is at its max capacity, defragging current extent
 	 * makes no sense, as the total number of extents won't change.
 	 */
 	if (next->len >= get_extent_max_capacity(fs_info, next))
-		goto out;
+		return false;
 	/* Skip older extent */
 	if (next->generation < newer_than)
-		goto out;
-	/* Also check extent size */
-	if (next->len >= extent_thresh)
-		goto out;
+		return false;
 
-	ret = true;
-out:
-	btrfs_free_extent_map(next);
-	return ret;
+	return next->len < extent_thresh;
 }
 
 /*
@@ -952,6 +931,7 @@ static int defrag_collect_targets(struct btrfs_inode *inode,
 				  u64 *last_scanned_ret)
 {
 	struct btrfs_fs_info *fs_info = inode->root->fs_info;
+	struct extent_map *next_em = NULL;
 	bool last_is_target = false;
 	u64 cur = start;
 	int ret = 0;
@@ -963,7 +943,10 @@ static int defrag_collect_targets(struct btrfs_inode *inode,
 		u64 range_len;
 
 		last_is_target = false;
-		em = defrag_lookup_extent(&inode->vfs_inode, cur, newer_than, locked);
+		em = next_em;
+		next_em = NULL;
+		if (!em)
+			em = defrag_lookup_extent(&inode->vfs_inode, cur, newer_than, locked);
 		if (!em)
 			break;
 
@@ -1041,10 +1024,21 @@ static int defrag_collect_targets(struct btrfs_inode *inode,
 		}
 
 		/* Inline extents can be converted without a mergeable neighbour. */
-		if (!do_compress && em->disk_bytenr != EXTENT_MAP_INLINE &&
-		    !defrag_check_next_extent(&inode->vfs_inode, em, extent_thresh,
-					      newer_than, locked))
-			goto next;
+		if (!do_compress && em->disk_bytenr != EXTENT_MAP_INLINE) {
+			const u64 end = btrfs_extent_map_end(em);
+
+			if (end >= i_size_read(&inode->vfs_inode))
+				goto next;
+			/*
+			 * The next iteration starts at @end. Keep the reference
+			 * even for a hole so we don't search the tree twice.
+			 */
+			next_em = defrag_lookup_extent(&inode->vfs_inode, end,
+						       newer_than, locked);
+			if (!defrag_check_next_extent(fs_info, next_em, extent_thresh,
+						      newer_than))
+				goto next;
+		}
 
 		last_is_target = true;
 		/* Allocate new defrag_target_range */
@@ -1062,6 +1056,7 @@ static int defrag_collect_targets(struct btrfs_inode *inode,
 		cur = btrfs_extent_map_end(em);
 		btrfs_free_extent_map(em);
 	}
+	btrfs_free_extent_map(next_em);
 	if (ret < 0) {
 		struct defrag_target_range *entry;
 		struct defrag_target_range *tmp;

-- 
2.56.1

