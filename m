From: Peder Bergan <peder.bergan@gmail.com>
Date: Sun, 20 Dec 2026 09:25:49 +0100
Subject: [PATCH 1/4] btrfs: defrag: skip the next extent lookup when
 extending a target
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-perf-btrfs-defrag-series-v1-1-bfb7b5e7c95e@gmail.com>
References: <20261220-perf-btrfs-defrag-series-v1-0-bfb7b5e7c95e@gmail.com>
In-Reply-To: <20261220-perf-btrfs-defrag-series-v1-0-bfb7b5e7c95e@gmail.com>
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797755328; l=4563;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=z1yXc6gFCt3wd6Hx3YgLLJr3MfgQqKb+oirR6d7/8UI=;
 b=S1DHNcOrvsHlA8Mw+oL9IV17kT4+3C6a0+W2rt+X3x2aLS4axi/wxueLfv1hYubRucCkQLUuc
 mJwnbDpb8n5CQTKee50Fx/KOdBt+g8GePxp1l3ZawasGBglp9QDjBV1
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When collecting defrag targets we look up the next extent to check
whether it can be merged with the current extent. If it cannot, we
still accept the current extent when it extends the previous target.
On an extent map cache miss the lookahead can require a tree search.

After the size and eligibility checks, extend the last target first
if it ends at the current offset. Only check the next extent when
starting a new target for a regular extent without forced compression.
Keep the locked recheck and update last_is_target on both paths.

On a 4 MiB file with 1024 adjacent 4 KiB file extents, tracing a
defrag shows 2080 calls to defrag_lookup_extent() instead of 4094
across both passes. With alternating 4 KiB extents and holes the
count stays at 1536.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 fs/btrfs/defrag.c | 77 +++++++++++++++----------------------------------------
 1 file changed, 20 insertions(+), 57 deletions(-)

diff --git a/fs/btrfs/defrag.c b/fs/btrfs/defrag.c
index 32d4975874f2dd..435d547250d4a3 100644
--- a/fs/btrfs/defrag.c
+++ b/fs/btrfs/defrag.c
@@ -959,7 +959,7 @@ static int defrag_collect_targets(struct btrfs_inode *inode,
 	while (cur < start + len) {
 		struct extent_map *em;
 		struct defrag_target_range *new;
-		bool next_mergeable = true;
+		struct defrag_target_range *last;
 		u64 range_len;
 
 		last_is_target = false;
@@ -1020,70 +1020,33 @@ static int defrag_collect_targets(struct btrfs_inode *inode,
 			goto next;
 
 		/*
-		 * For do_compress case, we want to compress all valid file
-		 * extents, thus no @extent_thresh or mergeable check.
+		 * For compression we want all valid extents. Otherwise skip
+		 * large extents and those already at their maximum capacity.
 		 */
-		if (do_compress)
-			goto add;
-
-		/* Skip too large extent */
-		if (em->len >= extent_thresh)
+		if (!do_compress && (em->len >= extent_thresh ||
+				     em->len >= get_extent_max_capacity(fs_info, em)))
 			goto next;
 
 		/*
-		 * Skip extents already at its max capacity, this is mostly for
-		 * compressed extents, which max cap is only 128K.
+		 * If we can extend the last target, there's no need to look up
+		 * the next extent. On a cache miss that requires a tree search.
 		 */
-		if (em->len >= get_extent_max_capacity(fs_info, em))
-			goto next;
-
-		/*
-		 * Normally there are no more extents after an inline one, thus
-		 * @next_mergeable will normally be false and not defragged.
-		 * So if an inline extent passed all above checks, just add it
-		 * for defrag, and be converted to regular extents.
-		 */
-		if (em->disk_bytenr == EXTENT_MAP_INLINE)
-			goto add;
-
-		next_mergeable = defrag_check_next_extent(&inode->vfs_inode, em,
-						extent_thresh, newer_than, locked);
-		if (!next_mergeable) {
-			struct defrag_target_range *last;
-
-			/* Empty target list, no way to merge with last entry */
-			if (list_empty(target_list))
-				goto next;
-			last = list_last_entry(target_list,
-					       struct defrag_target_range, list);
-			/* Not mergeable with last entry */
-			if (last->start + last->len != cur)
-				goto next;
-
-			/* Mergeable, fall through to add it to @target_list. */
-		}
-
-add:
-		last_is_target = true;
 		range_len = min(btrfs_extent_map_end(em), start + len) - cur;
-		/*
-		 * This one is a good target, check if it can be merged into
-		 * last range of the target list.
-		 */
-		if (!list_empty(target_list)) {
-			struct defrag_target_range *last;
-
-			last = list_last_entry(target_list,
-					       struct defrag_target_range, list);
-			ASSERT(last->start + last->len <= cur);
-			if (last->start + last->len == cur) {
-				/* Mergeable, enlarge the last entry */
-				last->len += range_len;
-				goto next;
-			}
-			/* Fall through to allocate a new entry */
+		last = list_last_entry_or_null(target_list, struct defrag_target_range, list);
+		ASSERT(!last || last->start + last->len <= cur);
+		if (last && last->start + last->len == cur) {
+			last->len += range_len;
+			last_is_target = true;
+			goto next;
 		}
 
+		/* Inline extents can be converted without a mergeable neighbour. */
+		if (!do_compress && em->disk_bytenr != EXTENT_MAP_INLINE &&
+		    !defrag_check_next_extent(&inode->vfs_inode, em, extent_thresh,
+					      newer_than, locked))
+			goto next;
+
+		last_is_target = true;
 		/* Allocate new defrag_target_range */
 		new = kmalloc_obj(*new, GFP_NOFS);
 		if (!new) {

-- 
2.56.1

