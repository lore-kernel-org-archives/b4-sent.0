From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Fri, 04 Dec 2026 19:40:44 +0100
Subject: [PATCH v5 13/13] ntfs: allocate delalloc clusters at writeback
 only for dirty folios
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-b4-ntfs-delalloc-fixes-v5-13-1cd0267df2cd@proton.me>
References: <20261204-b4-ntfs-delalloc-fixes-v5-0-1cd0267df2cd@proton.me>
In-Reply-To: <20261204-b4-ntfs-delalloc-fixes-v5-0-1cd0267df2cd@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=15248;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=qEYWXyzQ9NRG0JUjrvZUOayKE969Kpf57C+6tlpJBs4=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmxhTsXQK9Jqv6Q3SYkszbu/MenK5P/73+07tljFZ9ExT
 SeTB7UhHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZjIV1ZGhgfOcVH9Aib5LrPX
 Nnvael+LzW6VLpRduzNRLG7ZBL3NuowMM35vl4/1vHq1OF2AzeykYOzczW5nPX6lf3/wY5vSo6z
 VLAA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A buffered write into a hole maps its whole range as one delalloc run in
->iomap_begin() and then copies the data folio by folio.  Writeback that
runs meanwhile (the flusher, sync_file_range(), fadvise(DONTNEED),
FIEMAP_FLAG_SYNC) asks ntfs_write_da_iomap_begin_non_resident() for a
mapping from the first dirty folio to the end of the allocation, so
ntfs_attr_map_cluster() allocates the whole run, also the clusters whose
data has not been copied yet.  Readers that do not take the inode lock
(page faults, splice()) then map those clusters, find no folio in the
page cache, and read what the reused clusters held before, data of
deleted files.  The stale folios stay in the page cache.

Reproducer: fill the free space with a marker pattern and delete it,
create a sparse file, and fill its holes with buffered writes of 1 to 8
clusters while other processes call fadvise(DONTNEED) on the range being
written and read it through new mappings and splice().  With 4 KiB
clusters the marker shows up within seconds, with 64 KiB clusters too.

Ask for a mapping only up to the end of the dirty folios that follow the
one being written back.  Clusters larger than a page are allocated
whole, so with those also stop before a cluster that is only partly
dirty, and when the folio's own cluster has folios below
initialized_size that are not dirty, zero it on disk before it is
mapped, as for a write fault.  In the usual case every folio of a
delalloc cluster is dirty, since the buffered write zeroes the parts of
its edge clusters it does not cover, so that zeroing only happens while
a copy into the cluster is still going on.  The scan for dirty folios
runs for every new mapping, so it stops at the end of the run being
mapped and after 16 MiB: scanning to the end of the allocation made
fsync of a fully dirty 1 GiB file of 4000 extents take 98 to 172 s
instead of 0.36 to 0.63 s; with the bound it takes 0.29 to 0.57 s (QEMU,
RAM-backed loop device, 3 runs each).

With clusters smaller than a page, a dirty folio can hold clean blocks
that the write in progress has mapped as delalloc but not copied into
yet: an earlier write dirtied part of the folio, and this write maps the
rest.  The first blocks of the dirty folios that follow can be such
blocks too.  The inode lock allows only one buffered write at a time, so
the write records its uncopied range in ntfs_inode; size_lock protects
the two fields.  ->iomap_begin() sets the range while it holds the
runlist lock, before writeback can see the new delalloc clusters.
->put_folio() moves the start of the range past each copied folio, and
->iomap_end() clears the range after the clusters the write did not
reach are punched out.  Writeback reads the range while it holds the
runlist lock, and stops the mapping where the range starts; the mapping
still covers the dirty blocks that iomap passes in.  Mapping only the
dirty blocks of each folio would also close the race, but then fsync of
a new 256 MiB file with 512-byte clusters took 1.31 to 1.56 s, compared
to 0.20 to 0.30 s with 4 KiB clusters in the same run.  With the
recorded range it takes 0.31 to 0.50 s, compared to 0.29 to 0.36 s with
4 KiB clusters (QEMU, RAM-backed loop device, 5 runs each).

Fixes: b041ca562526 ("ntfs: update iomap and address space operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/inode.c |   2 +
 fs/ntfs/inode.h |   6 ++
 fs/ntfs/iomap.c | 176 ++++++++++++++++++++++++++++++++++++++++++++++++++++----
 3 files changed, 173 insertions(+), 11 deletions(-)

diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index ba00c09e1b..121f6fa718 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -558,6 +558,8 @@ void __ntfs_init_inode(struct super_block *sb, struct ntfs_inode *ni)
 	ni->linuxflags = 0;
 	ni->i_dealloc_clusters = 0;
 	ni->alloc_seq = 0;
+	ni->uncopied_start = 0;
+	ni->uncopied_end = 0;
 }
 
 /*
diff --git a/fs/ntfs/inode.h b/fs/ntfs/inode.h
index 9ccaf55682..79e7301de5 100644
--- a/fs/ntfs/inode.h
+++ b/fs/ntfs/inode.h
@@ -96,6 +96,10 @@ enum ntfs_inode_mutex_lock_class {
  * @i_dealloc_clusters: delayed allocated clusters.
  * @alloc_seq: bumped under the runlist lock whenever clusters are allocated
  *   for a hole or delalloc run; a buffered write's ->iomap_valid() uses it.
+ * @uncopied_start: start of the part of the delalloc mapping of the buffered
+ *   write in progress that the write has not copied into the page cache yet;
+ *   writeback does not allocate it.  Guarded by @size_lock.
+ * @uncopied_end: end of that part; none when not above @uncopied_start.
  * @target: symlink buffer.
  * @linuxflags: Linux-specific file attributes loaded from the $LINUXFLAGS EA.
  */
@@ -147,6 +151,8 @@ struct ntfs_inode {
 	} ext;
 	unsigned int i_dealloc_clusters;
 	unsigned int alloc_seq;
+	loff_t uncopied_start;
+	loff_t uncopied_end;
 	__le32 reparse_tag;
 	__le32 reparse_flags;
 	char *target;
diff --git a/fs/ntfs/iomap.c b/fs/ntfs/iomap.c
index 270bd41fa5..4fb82927b4 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -5,6 +5,8 @@
  * Copyright (c) 2025 LG Electronics Co., Ltd.
  */
 
+#include <linux/sizes.h>
+#include <linux/workqueue.h>
 #include <linux/writeback.h>
 
 #include "attrib.h"
@@ -15,12 +17,29 @@
 /* iomap->flags: ->iomap_begin() turned a hole into this delalloc mapping */
 #define NTFS_IOMAP_F_WAS_HOLE		IOMAP_F_PRIVATE
 
+/*
+ * A buffered write (the inode lock allows one at a time) maps its range as
+ * delalloc before it copies the data folio by folio.  Record the part of the
+ * mapping it has not copied yet: writeback must not allocate it, see
+ * ntfs_writeback_run_end().
+ */
+static void ntfs_set_uncopied(struct ntfs_inode *ni, loff_t start, loff_t end)
+{
+	unsigned long flags;
+
+	write_lock_irqsave(&ni->size_lock, flags);
+	ni->uncopied_start = start;
+	ni->uncopied_end = end;
+	write_unlock_irqrestore(&ni->size_lock, flags);
+}
+
 static void ntfs_iomap_put_folio_non_resident(struct inode *inode, loff_t pos,
 					      unsigned int len, struct folio *folio)
 {
 	struct ntfs_inode *ni = NTFS_I(inode);
 	unsigned long sector_size = 1UL << inode->i_blkbits;
 	loff_t start_down, end_up, init;
+	unsigned long flags;
 
 	start_down = round_down(pos, sector_size);
 	end_up = (pos + len - 1) | (sector_size - 1);
@@ -61,6 +80,14 @@ static void ntfs_iomap_put_folio_non_resident(struct inode *inode, loff_t pos,
 				    offset2,
 				    folio_size(folio));
 	}
+	/* [pos, pos + len) is copied, or zeroed, and dirty */
+	if (len) {
+		write_lock_irqsave(&ni->size_lock, flags);
+		if (ni->uncopied_start < ni->uncopied_end &&
+		    pos <= ni->uncopied_start && ni->uncopied_start < pos + len)
+			ni->uncopied_start = pos + len;
+		write_unlock_irqrestore(&ni->size_lock, flags);
+	}
 	folio_unlock(folio);
 	folio_put(folio);
 }
@@ -521,17 +548,19 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 			ni->i_dealloc_clusters += max_clu_count;
 		}
 		iomap->validity_cookie = ntfs_alloc_cookie(ni);
-		up_write(&ni->runlist.lock);
-		mutex_unlock(&mrec_ni->mrec_lock);
-
-		if (lcn < LCN_DELALLOC)
-			ntfs_hold_dirty_clusters(vol, max_clu_count);
 
 		rl_length = ntfs_cluster_to_bytes(vol, max_clu_count);
 		if (length > rl_length - vcn_ofs)
 			iomap->length = rl_length - vcn_ofs;
 		else
 			iomap->length = length;
+		/* before writeback can see the new delalloc clusters */
+		ntfs_set_uncopied(ni, offset, offset + iomap->length);
+		up_write(&ni->runlist.lock);
+		mutex_unlock(&mrec_ni->mrec_lock);
+
+		if (lcn < LCN_DELALLOC)
+			ntfs_hold_dirty_clusters(vol, max_clu_count);
 
 		iomap->flags = IOMAP_F_NEW;
 		if (lcn <= LCN_HOLE) {
@@ -576,6 +605,7 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 							      iomap->length, 0,
 							      IOMAP_WRITE,
 							      iomap);
+				ntfs_set_uncopied(ni, 0, 0);
 				return err;
 			}
 		}
@@ -600,6 +630,8 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 #define NTFS_IOMAP_FLAGS_DIO		BIT(2)
 #define	NTFS_IOMAP_FLAGS_MKWRITE	BIT(3)
 #define	NTFS_IOMAP_FLAGS_WRITEBACK	BIT(4)
+/* Zero the clusters ->iomap_begin() allocates before mapping them. */
+#define	NTFS_IOMAP_FLAGS_ZERO_NEW	BIT(5)
 
 static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 		loff_t offset, loff_t length, unsigned int flags,
@@ -626,8 +658,9 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 	 * of a cluster that the folio does not cover has to be zeroed on disk
 	 * before other readers can map the cluster.
 	 */
-	zero_new = ntfs_iomap_flags & NTFS_IOMAP_FLAGS_MKWRITE &&
-		   (offset | length) & vol->cluster_size_mask;
+	zero_new = (ntfs_iomap_flags & NTFS_IOMAP_FLAGS_MKWRITE &&
+		    (offset | length) & vol->cluster_size_mask) ||
+		   ntfs_iomap_flags & NTFS_IOMAP_FLAGS_ZERO_NEW;
 	down_write(&ni->runlist.lock);
 	err = ntfs_attr_map_cluster(ni, vcn, &start_lcn, &lcn_count,
 			max_clu_count, &balloc, update_mp,
@@ -970,6 +1003,9 @@ static int ntfs_write_iomap_end(struct inode *inode, loff_t pos, loff_t length,
 	    !(flags & IOMAP_FAULT) && written < length)
 		ntfs_write_delalloc_release(inode, pos, length, written, flags,
 					    iomap);
+	/* only a buffered write maps delalloc; what it did not copy is gone */
+	if (iomap->type == IOMAP_DELALLOC)
+		ntfs_set_uncopied(NTFS_I(inode), 0, 0);
 	return written;
 }
 
@@ -998,17 +1034,135 @@ static int ntfs_dio_iomap_begin(struct inode *inode, loff_t offset,
 DEFINE_IOMAP_ITER_NEXT_END(ntfs_dio_iomap_next, ntfs_dio_iomap_begin,
 		ntfs_write_iomap_end);
 
+/*
+ * Longest mapping writeback asks for at a time.  With the end of the run
+ * (ntfs_writeback_run_end()) it bounds the scan of ntfs_dirty_range_end(),
+ * which runs for every new mapping: unbounded, a fully dirty file of many
+ * extents is scanned once per extent.  It is the largest cluster size
+ * (4096 sectors of 4 KiB), so a mapping can always cover a whole cluster.
+ */
+#define NTFS_WRITEBACK_MAP_MAX		SZ_16M
+
+/*
+ * Return where the mapping for the dirty blocks [@offset, @offset + @len) of
+ * @folio can end, at most @end: at the end of the run holding @offset, so the
+ * scan for dirty folios need not go further either.  With clusters smaller
+ * than a folio, the clean blocks of a dirty folio, and the leading ones of
+ * the dirty folios that follow, can be delalloc clusters that the buffered
+ * write in progress has not copied into yet: stop where they start, but
+ * always cover the blocks iomap passed in.  Larger clusters are zeroed or
+ * copied whole before writeback can see them dirty.
+ */
+static loff_t ntfs_writeback_run_end(struct inode *inode, struct folio *folio,
+				     loff_t offset, unsigned int len,
+				     loff_t end)
+{
+	struct ntfs_inode *ni = NTFS_I(inode);
+	struct ntfs_volume *vol = ni->vol;
+	struct runlist_element *rl;
+	unsigned long flags;
+
+	down_read(&ni->runlist.lock);
+	rl = __ntfs_attr_find_vcn_nolock(&ni->runlist,
+					 ntfs_bytes_to_cluster(vol, offset));
+	if (!IS_ERR(rl) && rl->length) {
+		end = min_t(loff_t, end,
+			    ntfs_cluster_to_bytes(vol, rl->vcn + rl->length));
+		/*
+		 * Read under the runlist lock: the write records the range
+		 * before it makes the clusters delalloc, and forgets it only
+		 * after it punched out what it did not copy.
+		 */
+		if (rl->lcn == LCN_DELALLOC &&
+		    vol->cluster_size < folio_size(folio)) {
+			read_lock_irqsave(&ni->size_lock, flags);
+			if (ni->uncopied_start < ni->uncopied_end &&
+			    offset < ni->uncopied_end)
+				end = min(end, max(round_down(ni->uncopied_start,
+							      vol->cluster_size),
+						   offset + len));
+			read_unlock_irqrestore(&ni->size_lock, flags);
+		}
+	}
+	up_read(&ni->runlist.lock);
+	return end;
+}
+
+/*
+ * Return where the run of dirty folios that follows @folio ends, at most
+ * @end.  A buffered write maps its whole range as delalloc before it copies
+ * the data folio by folio, so writeback that runs meanwhile must not allocate
+ * the clusters past the dirty folios: readers that do not take the inode
+ * lock (page faults, splice) would map the new clusters and read what they
+ * held before.
+ */
+static loff_t ntfs_dirty_range_end(struct address_space *mapping,
+				   struct folio *folio, loff_t end)
+{
+	pgoff_t index = folio_next_index(folio);
+	pgoff_t last = DIV_ROUND_UP(end, PAGE_SIZE);
+
+	while (index < last &&
+	       xa_get_mark(&mapping->i_pages, index, PAGECACHE_TAG_DIRTY))
+		index++;
+	return min_t(loff_t, (loff_t)index << PAGE_SHIFT, end);
+}
+
+/*
+ * With clusters larger than a page, a cluster can be only partly dirty while
+ * a buffered write is still copying into it.  Return where the mapping for
+ * the folio at @offset should end so that writeback does not allocate a
+ * partly dirty cluster other than the folio's own, and set @zero when the
+ * folio's own cluster has folios below initialized_size that are not dirty:
+ * it then has to be zeroed on disk before it is mapped.
+ */
+static loff_t ntfs_writeback_cluster_end(struct inode *inode,
+					 struct folio *folio, loff_t offset,
+					 loff_t end, bool *zero)
+{
+	struct ntfs_inode *ni = NTFS_I(inode);
+	u32 cs = ni->vol->cluster_size;
+	loff_t cstart = round_down(offset, cs);
+	loff_t cend = cstart + cs;
+	loff_t init = round_up(ni->initialized_size, PAGE_SIZE);
+	pgoff_t index;
+
+	*zero = false;
+	if (cs <= PAGE_SIZE)
+		return end;
+	if (end < min(cend, init))
+		*zero = true;
+	for (index = cstart >> PAGE_SHIFT; !*zero && index < folio->index &&
+	     ((loff_t)index << PAGE_SHIFT) < init; index++)
+		if (!xa_get_mark(&inode->i_mapping->i_pages, index,
+				 PAGECACHE_TAG_DIRTY))
+			*zero = true;
+	if (*zero || end < cend)
+		return min(end, cend);
+	return round_down(end, cs);
+}
+
 static ssize_t ntfs_writeback_range(struct iomap_writepage_ctx *wpc,
 		struct folio *folio, u64 offset, unsigned int len, u64 end_pos)
 {
 	if (offset < wpc->iomap.offset ||
 	    offset >= wpc->iomap.offset + wpc->iomap.length) {
+		struct inode *inode = wpc->inode;
+		loff_t end = min_t(loff_t, NTFS_I(inode)->allocated_size,
+				   offset + NTFS_WRITEBACK_MAP_MAX);
+		int ntfs_iomap_flags = NTFS_IOMAP_FLAGS_WRITEBACK;
+		bool zero;
 		int error;
 
-		error = __ntfs_write_iomap_begin(wpc->inode, offset,
-				NTFS_I(wpc->inode)->allocated_size - offset,
-				IOMAP_WRITE, &wpc->iomap,
-				NTFS_IOMAP_FLAGS_WRITEBACK);
+		end = ntfs_writeback_run_end(inode, folio, offset, len, end);
+		end = ntfs_dirty_range_end(inode->i_mapping, folio, end);
+		end = ntfs_writeback_cluster_end(inode, folio, offset, end,
+						 &zero);
+		if (zero)
+			ntfs_iomap_flags |= NTFS_IOMAP_FLAGS_ZERO_NEW;
+		error = __ntfs_write_iomap_begin(inode, offset, end - offset,
+						 IOMAP_WRITE, &wpc->iomap,
+						 ntfs_iomap_flags);
 		if (error)
 			return error;
 	}

-- 
2.56.1

