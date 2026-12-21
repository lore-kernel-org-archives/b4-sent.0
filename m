From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 21 Dec 2026 22:21:43 +0100
Subject: [PATCH v2 3/4] btrfs: defrag: skip readahead until the first page
 cache gap
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-perf-btrfs-defrag-series-v2-3-af971d47c46c@gmail.com>
References: <20261221-perf-btrfs-defrag-series-v2-0-af971d47c46c@gmail.com>
In-Reply-To: <20261221-perf-btrfs-defrag-series-v2-0-af971d47c46c@gmail.com>
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, Qu Wenruo <wqu@suse.com>, 
 linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797888109; l=5304;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=DaeHjRHxVmNVIN0ccC8jYVWN7BZrZUeiyjPT/kvKjY4=;
 b=NtlMxs8kwdtaRzM/Ja61jneyoXP/cv76qSpnuIqG/0dVZeC84nHfSFRQBvQy4vzzMq1qaIqXE
 Di3T5fEVumpCbWlKkkypN44WEQj/AbjfVSkBxPtbmW9VmayyzWfYhLm
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Defrag requests readahead for every target. Even when the whole file
is cached and no reads are submitted, readahead walks overlapping
windows of cached folios. For example, on a 32 MiB file with 64 KiB
extents, page_cache_ra_unbounded() scans 320 pages at index 128
and then 448 at index 192, just one 256 KiB cluster further on.

Check for a gap in the target and one page beyond it so we can start
readahead before reaching the first missing page. Take a reference
to each cached folio with filemap_get_folio() and advance to its end
even if the target starts partway through it. This is only a hint.
We still check each folio when preparing the range.

After the first gap, keep issuing readahead for every target. Earlier
readahead may have populated the current target and we want to read
the next window while processing it. Keep this decision local to the
defrag call. Leave autodefrag alone as it can resume a stream across
multiple calls.

On a cached 32 MiB file with 64 KiB extents, tracing shows one
page_cache_sync_ra event instead of 128 and no block requests in
either case. The lookahead goes past EOF on the last target.

I timed btrfs filesystem defragment on 32 MiB files before fsync
in a two-vCPU KVM guest with NVMe-backed virtio storage and a
4 MiB readahead limit. The table shows geometric means of per-boot
medians from three trials per layout in 12 paired rounds against
the parent of this patch.

  Cache and extents     Before     After
  Cached,  4 KiB       2.58 ms   1.69 ms
  Cached, 64 KiB       1.98 ms   1.06 ms
  Cold,    4 KiB      21.65 ms  21.30 ms
  Cold,   64 KiB       9.24 ms   9.40 ms

Both cached layouts were faster in all 12 rounds. The cold runs
showed no consistent difference.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 fs/btrfs/defrag.c | 61 ++++++++++++++++++++++++++++++++++++++++++++++---------
 1 file changed, 51 insertions(+), 10 deletions(-)

diff --git a/fs/btrfs/defrag.c b/fs/btrfs/defrag.c
index 3dc3986cd01358..40a20dea7e3394 100644
--- a/fs/btrfs/defrag.c
+++ b/fs/btrfs/defrag.c
@@ -1239,8 +1239,47 @@ static int defrag_one_range(struct btrfs_inode *inode, u64 start, u32 len,
 	return ret;
 }
 
+struct defrag_ra {
+	struct file_ra_state *ra;
+	bool check_cache;
+};
+
+static void defrag_readahead(struct address_space *mapping, struct defrag_ra *state,
+			     u64 start, u32 len)
+{
+	const pgoff_t index = start >> PAGE_SHIFT;
+	const unsigned long nr_pages = ((start + len - 1) >> PAGE_SHIFT) - index + 1;
+
+	if (state->check_cache) {
+		pgoff_t cur = index;
+
+		/*
+		 * Check one page past the target so we can start readahead
+		 * before reaching a gap. This is only a hint, as we still
+		 * check each folio when preparing the range.
+		 */
+		while (cur - index <= nr_pages) {
+			struct folio *folio = filemap_get_folio(mapping, cur);
+
+			if (IS_ERR(folio))
+				break;
+			cur = folio_next_index(folio);
+			folio_put(folio);
+		}
+		if (cur - index > nr_pages)
+			return;
+
+		/*
+		 * Once we start reading, even a fully cached target can
+		 * advance the readahead window for the following targets.
+		 */
+		state->check_cache = false;
+	}
+	page_cache_sync_readahead(mapping, state->ra, NULL, index, nr_pages);
+}
+
 static int defrag_one_cluster(struct btrfs_inode *inode,
-			      struct file_ra_state *ra,
+			      struct defrag_ra *state,
 			      u64 start, u32 len, u32 extent_thresh,
 			      u64 newer_than, bool do_compress,
 			      unsigned long *sectors_defragged,
@@ -1281,10 +1320,7 @@ static int defrag_one_cluster(struct btrfs_inode *inode,
 		if (entry->start + range_len <= *last_scanned_ret)
 			continue;
 
-		page_cache_sync_readahead(inode->vfs_inode.i_mapping,
-				ra, NULL, entry->start >> PAGE_SHIFT,
-				((entry->start + range_len - 1) >> PAGE_SHIFT) -
-				(entry->start >> PAGE_SHIFT) + 1);
+		defrag_readahead(inode->vfs_inode.i_mapping, state, entry->start, range_len);
 		/*
 		 * Here we may not defrag any range if holes are punched before
 		 * we locked the pages.
@@ -1329,6 +1365,11 @@ int btrfs_defrag_file(struct btrfs_inode *inode, struct file_ra_state *ra,
 {
 	struct btrfs_fs_info *fs_info = inode->root->fs_info;
 	unsigned long sectors_defragged = 0;
+	struct defrag_ra state = {
+		.ra = ra,
+		/* Autodefrag can resume an existing stream across batches. */
+		.check_cache = max_to_defrag == 0,
+	};
 	u64 isize = i_size_read(&inode->vfs_inode);
 	u64 cur;
 	u64 last_byte;
@@ -1421,11 +1462,11 @@ int btrfs_defrag_file(struct btrfs_inode *inode, struct file_ra_state *ra,
 			inode->defrag_compress = compress_type;
 			inode->defrag_compress_level = compress_level;
 		}
-		ret = defrag_one_cluster(inode, ra, cur,
-				cluster_end + 1 - cur, extent_thresh,
-				newer_than, do_compress || no_compress,
-				&sectors_defragged,
-				max_to_defrag, &last_scanned);
+		ret = defrag_one_cluster(inode, &state, cur,
+					 cluster_end + 1 - cur, extent_thresh,
+					 newer_than, do_compress || no_compress,
+					 &sectors_defragged,
+					 max_to_defrag, &last_scanned);
 
 		if (sectors_defragged > prev_sectors_defragged)
 			balance_dirty_pages_ratelimited(inode->vfs_inode.i_mapping);

-- 
2.56.1

