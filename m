From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 28 Dec 2026 22:06:26 +0100
Subject: [PATCH v3 1/4] btrfs: defrag: skip the next extent lookup when
 extending a target
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-perf-btrfs-defrag-series-v3-1-3e1332ffd9fa@gmail.com>
References: <20261228-perf-btrfs-defrag-series-v3-0-3e1332ffd9fa@gmail.com>
In-Reply-To: <20261228-perf-btrfs-defrag-series-v3-0-3e1332ffd9fa@gmail.com>
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, Qu Wenruo <wqu@suse.com>, 
 linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798491992; l=3758;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=TkdwyEq4BWNhXeG59VZvzT5rt6RvF4Q3+CbZ9UZAJ3o=;
 b=lQHoNCrbpJc29Bs1yIcemWHOe1ZUcqX2xY9Vk0XcTIfuEJtxjVHwBa2V+NlIkqty5F5JQUrwL
 UQ1W5A4VTVlDMaCDdVW/yH1TOBcdQz4rO7+NTDlSLVAhbPtWAakVD5F
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When collecting defrag targets we look up the next extent to check
whether it can be merged with the current one. On an extent map
cache miss this can require a tree search. The result does not
matter if the current extent can extend the previous target.

Remember whether the previous target ends at the current offset.
After the size checks, go straight to adding the extent if it
extends that target.

On a 4 MiB file with 1024 adjacent 4 KiB file extents, tracing a
defrag shows 2080 calls to defrag_lookup_extent() instead of 4094
across both passes. With alternating 4 KiB extents and holes the
count stays at 1536.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 fs/btrfs/defrag.c | 53 +++++++++++++++--------------------------------------
 1 file changed, 15 insertions(+), 38 deletions(-)

diff --git a/fs/btrfs/defrag.c b/fs/btrfs/defrag.c
index 32d4975874f2dd..a6a263281b3987 100644
--- a/fs/btrfs/defrag.c
+++ b/fs/btrfs/defrag.c
@@ -959,7 +959,8 @@ static int defrag_collect_targets(struct btrfs_inode *inode,
 	while (cur < start + len) {
 		struct extent_map *em;
 		struct defrag_target_range *new;
-		bool next_mergeable = true;
+		struct defrag_target_range *last;
+		bool extend;
 		u64 range_len;
 
 		last_is_target = false;
@@ -1019,6 +1020,10 @@ static int defrag_collect_targets(struct btrfs_inode *inode,
 						EXTENT_DELALLOC))
 			goto next;
 
+		last = list_last_entry_or_null(target_list, struct defrag_target_range, list);
+		ASSERT(!last || last->start + last->len <= cur);
+		extend = last && last->start + last->len == cur;
+
 		/*
 		 * For do_compress case, we want to compress all valid file
 		 * extents, thus no @extent_thresh or mergeable check.
@@ -1037,51 +1042,23 @@ static int defrag_collect_targets(struct btrfs_inode *inode,
 		if (em->len >= get_extent_max_capacity(fs_info, em))
 			goto next;
 
-		/*
-		 * Normally there are no more extents after an inline one, thus
-		 * @next_mergeable will normally be false and not defragged.
-		 * So if an inline extent passed all above checks, just add it
-		 * for defrag, and be converted to regular extents.
-		 */
+		/* An inline extent can be converted on its own. */
 		if (em->disk_bytenr == EXTENT_MAP_INLINE)
 			goto add;
 
-		next_mergeable = defrag_check_next_extent(&inode->vfs_inode, em,
-						extent_thresh, newer_than, locked);
-		if (!next_mergeable) {
-			struct defrag_target_range *last;
+		if (extend)
+			goto add;
 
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
+		if (!defrag_check_next_extent(&inode->vfs_inode, em, extent_thresh,
+					      newer_than, locked))
+			goto next;
 
 add:
 		last_is_target = true;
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
+		if (extend) {
+			last->len += range_len;
+			goto next;
 		}
 
 		/* Allocate new defrag_target_range */

-- 
2.98.0

