From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 21 Dec 2026 22:21:44 +0100
Subject: [PATCH v2 4/4] btrfs: defrag: check ordered extents once for ready
 folios
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-perf-btrfs-defrag-series-v2-4-af971d47c46c@gmail.com>
References: <20261221-perf-btrfs-defrag-series-v2-0-af971d47c46c@gmail.com>
In-Reply-To: <20261221-perf-btrfs-defrag-series-v2-0-af971d47c46c@gmail.com>
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, Qu Wenruo <wqu@suse.com>, 
 linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797888109; l=5662;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=Pj48VUCrXA+a30uVUjBwjIKbC8r/hXY8fJT7RpG8Oxo=;
 b=aeUbxFSapQFp/V9arlUz1AlIhjwzQtu+R21n4zXGtC1ocGgKJKQ/uuV3uVsxXSfx1ewhpcXOR
 Vt0SIFmIEwuB9jtXziB6EAVp0IjVcjj0/yov1qiv67wBO1gf/166dYh
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When preparing a range for defrag, we lock and unlock the extent
for each folio to check for ordered extents. We then take the
extent lock again for the entire range to recheck the targets.

Larger folios reduce the number of checks, but requesting a larger
allocation in defrag_prepare_one_folio() would not change the size
of folios already in the page cache.

Try to lock the existing folios without waiting. If they are all
mapped, uptodate and not under writeback, use the range lock for
both the ordered extent check and target revalidation. Cover the
full span of the folios even for a partial target.

If a folio is missing or busy, or the ordered range cannot be
locked, drop all folio locks and references before trying the
original path. Waiting for an ordered extent may require writeback
of those folios. Defer folio_mark_accessed() until the whole batch
succeeds so a failed attempt does not mark folios accessed twice.

I traced btrfs_lookup_ordered_range() during defrag with forced
zstd compression on a cached 4 MiB file. With 4 KiB sectors and
CONFIG_BTRFS_EXPERIMENTAL=y, I measured these call counts.

  Folio size     Before    After
      4 KiB        1024       16
     16 KiB         256       16
     64 KiB          64       16
    256 KiB          16       16
      2 MiB          16       16

Defrag prepares each 256 KiB cluster separately. A folio spanning
several clusters is checked again for each cluster, so there is no
reduction when one folio already covers the entire target.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 fs/btrfs/defrag.c | 68 +++++++++++++++++++++++++++++++++++++++++++++++++------
 1 file changed, 61 insertions(+), 7 deletions(-)

diff --git a/fs/btrfs/defrag.c b/fs/btrfs/defrag.c
index 40a20dea7e3394..ecaafa98fc94fc 100644
--- a/fs/btrfs/defrag.c
+++ b/fs/btrfs/defrag.c
@@ -4,6 +4,7 @@
  */
 
 #include <linux/sched.h>
+#include <linux/swap.h>
 #include "ctree.h"
 #include "disk-io.h"
 #include "transaction.h"
@@ -1142,6 +1143,58 @@ static void defrag_one_locked_target(struct btrfs_inode *inode,
 	}
 }
 
+static void defrag_release_folios(struct folio **folios, unsigned int nr)
+{
+	for (unsigned int i = 0; i < nr && folios[i]; i++) {
+		folio_unlock(folios[i]);
+		folio_put(folios[i]);
+		folios[i] = NULL;
+	}
+}
+
+/*
+ * If all folios are ready, check for ordered extents once under the
+ * range lock that we need for the final target scan anyway. Return the
+ * exclusive end of the locked folios, or zero to retry one folio at a time.
+ */
+static u64 defrag_try_lock_folios(struct btrfs_inode *inode, u64 start, u32 len,
+				  struct folio **folios, unsigned int nr_pages,
+				  struct extent_state **cached_state)
+{
+	struct address_space *mapping = inode->vfs_inode.i_mapping;
+	unsigned int nr = 0;
+	u64 cur = start;
+
+	while (cur < start + len) {
+		struct folio *folio;
+
+		if (nr == nr_pages)
+			goto fallback;
+		folio = __filemap_get_folio(mapping, cur >> PAGE_SHIFT,
+					    FGP_LOCK | FGP_NOWAIT, 0);
+		if (IS_ERR(folio))
+			goto fallback;
+		folios[nr++] = folio;
+		if (!folio_test_private(folio) || !folio_test_uptodate(folio) ||
+		    folio_test_writeback(folio))
+			goto fallback;
+		cur = folio_next_pos(folio);
+	}
+
+	if (!btrfs_try_lock_ordered_range(inode, folio_pos(folios[0]), cur - 1,
+					  cached_state))
+		goto fallback;
+
+	for (unsigned int i = 0; i < nr; i++)
+		folio_mark_accessed(folios[i]);
+	return cur;
+
+fallback:
+	/* Waiting for an ordered extent may require writeback of these folios. */
+	defrag_release_folios(folios, nr);
+	return 0;
+}
+
 static int defrag_one_range(struct btrfs_inode *inode, u64 start, u32 len,
 			    u32 extent_thresh, u64 newer_than, bool do_compress,
 			    u64 *last_scanned_ret)
@@ -1152,7 +1205,7 @@ static int defrag_one_range(struct btrfs_inode *inode, u64 start, u32 len,
 	LIST_HEAD(target_list);
 	struct folio AUTO_KFREE(*folios);
 	const u32 sectorsize = inode->root->fs_info->sectorsize;
-	u64 cur = start;
+	u64 cur;
 	const unsigned int nr_pages = ((start + len - 1) >> PAGE_SHIFT) -
 				      (start >> PAGE_SHIFT) + 1;
 	struct extent_changeset *data_reserved = NULL;
@@ -1180,7 +1233,12 @@ static int defrag_one_range(struct btrfs_inode *inode, u64 start, u32 len,
 	if (ret < 0)
 		return ret;
 
+	cur = defrag_try_lock_folios(inode, start, len, folios, nr_pages, &cached_state);
+	if (cur)
+		goto locked;
+
 	/* Prepare all pages */
+	cur = start;
 	for (int i = 0; cur < start + len && i < nr_pages; i++) {
 		folios[i] = defrag_prepare_one_folio(inode, cur >> PAGE_SHIFT);
 		if (IS_ERR(folios[i])) {
@@ -1200,6 +1258,7 @@ static int defrag_one_range(struct btrfs_inode *inode, u64 start, u32 len,
 	ASSERT(folios[0]);
 	/* Lock the pages range */
 	btrfs_lock_extent(&inode->io_tree, folio_pos(folios[0]), cur - 1, &cached_state);
+locked:
 	/*
 	 * Now we have a consistent view about the extent map, re-check
 	 * which range really needs to be defragged.
@@ -1224,12 +1283,7 @@ static int defrag_one_range(struct btrfs_inode *inode, u64 start, u32 len,
 unlock_extent:
 	btrfs_unlock_extent(&inode->io_tree, folio_pos(folios[0]), cur - 1, &cached_state);
 free_folios:
-	for (int i = 0; i < nr_pages; i++) {
-		if (!folios[i])
-			break;
-		folio_unlock(folios[i]);
-		folio_put(folios[i]);
-	}
+	defrag_release_folios(folios, nr_pages);
 	btrfs_delalloc_release_extents(inode, len);
 	if (last_defrag_end < start + len)
 		btrfs_delalloc_release_space(inode, data_reserved, last_defrag_end,

-- 
2.56.1

