From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:26:03 +0100
Subject: [PATCH v13 14/22] ntfs: allocate delalloc clusters at writeback
 only for dirty folios
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v13-14-6c1c5ef47a43@proton.me>
References: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
In-Reply-To: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=26748;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=nNnedENt2NXy8t1TP0gV/Dx8bgJOIu9c1X8plqdPako=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNwxP+uEVYcq5ffM9z0dGCuEm9RY+mn4iYmJSa4mOQ8
 Dvzgr56RykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACZi+YOR4b6phP4sFSm7tvzf
 4RpNP8rqRF7+uJlX1ua2V1w3MHq2IMP/lArnKUYn0qYof9nO4LmU0VRVtj/934+1OtxFNnJb1QN
 ZAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A buffered write into a hole maps its whole range as one delalloc run
in ->iomap_begin() and then copies the data folio by folio. Writeback
that runs meanwhile (the flusher, sync_file_range(), fadvise(DONTNEED),
FIEMAP_FLAG_SYNC) asks ntfs_write_da_iomap_begin_non_resident()
for a mapping from the first dirty folio to the end of the allocation,
so ntfs_attr_map_cluster() allocates the whole run, also the clusters
whose data has not been copied yet. Readers that do not take the inode
lock (page faults, splice()) then map those clusters, find no folio
in the page cache, and read what the reused clusters held before, data
of deleted files. The stale folios stay in the page cache.

Reproducer: fill the free space with a marker pattern and delete it,
create a sparse file, and fill its holes with buffered writes of 1
to 8 clusters while other processes call fadvise(DONTNEED) on the range
being written and read it through new mappings and splice(). With 4 KiB
clusters the marker shows up within seconds, with 64 KiB clusters too.

Ask for a mapping only up to the end of the dirty folios that follow
the one being written back. Clusters larger than a page are allocated
whole, so with those also stop before a cluster that is only partly
dirty, and when the folio's own cluster has folios below
initialized_size that are not dirty, zero it on disk before
it is mapped, as for a write fault. In the usual case every folio
of a delalloc cluster is dirty, since the buffered write zeroes
the parts of its edge clusters it does not cover, so that zeroing only
happens while a write is copying into the cluster or has stopped short
in it. The scan for dirty folios runs for every new mapping, so it stops
at the end of the run being mapped or after 16 MiB. Scanning to the end
of the allocation made fsync of a fully dirty 1 GiB file of 4000 extents
take 98 to 172 s instead of 0.36 to 0.63 s. With the bound it takes 0.29
to 0.57 s (QEMU, RAM-backed loop device, 3 runs each).

With clusters smaller than a page, a dirty folio can hold clean blocks
that the write in progress has mapped as delalloc but not copied into
yet. That happens when an earlier write dirtied part of the folio and
this write maps the rest. The first blocks of the dirty folios that
follow can be such blocks too. The inode lock allows only one buffered
write at a time, so the write records its uncopied range in ntfs_inode;
size_lock protects the two fields. ->iomap_begin() sets the range while
it holds the runlist lock, before writeback can see the new delalloc
clusters. ->put_folio() of the copy moves the start of the range past
the copied bytes (not that of the zeroing in ->iomap_begin(), which runs
before the copy reaches the clusters it zeroes), and ->iomap_end()
clears the range after the clusters the write did not reach are punched
out. Writeback reads the range while it holds the runlist lock. iomap
marks a folio dirty before ->put_folio() moves the range past it,
so the scan for dirty folios can reach a cluster that is not fully
copied. With any cluster size, a mapping that starts before the cluster
holding the start of the range stops at that cluster. With clusters
smaller than a folio, a mapping that starts in or after that cluster
stops after the dirty blocks that iomap passes in. Mapping only
the dirty blocks of each folio would also close the race, but then fsync
of a new 256 MiB file with 512-byte clusters took 1.31 to 1.56 s,
compared to 0.20 to 0.30 s with 4 KiB clusters in the same run. With
the recorded range it takes 0.31 to 0.50 s, compared to 0.29 to 0.36 s
with 4 KiB clusters (QEMU, RAM-backed loop device, 5 runs each).

A copy can also stop inside a cluster when the source buffer runs into
an unreadable page. iomap keeps a short copy into an uptodate folio,
so only the copied blocks are dirty. The block size is the sector size,
512 bytes on most volumes, so this happens with every cluster larger
than a block. If writeback allocates the cluster and the folio
is dropped before ->iomap_end(), ntfs_dirty_cluster_tail() finds
no folio to dirty, and the rest of the cluster reads old data. With
->iomap_end() delayed after a copy that stopped 512 bytes into a 4 KiB
page, sync_file_range() and fadvise(DONTNEED) left 1536 old bytes with
2 KiB clusters, and 3584 old bytes in that page with 4, 16 and 64 KiB
clusters. So when the uncopied range starts inside a cluster and
writeback reaches that cluster, the mapping stops at or before the end
of that cluster. If that cluster is larger than a block and starts below
initialized_size, writeback also zeroes it on disk before the runlist
shows it.

Writeback checks the uncopied range again after it takes the runlist
lock for writing, right before it allocates. Between the two holds
of the lock, a truncate or a hole punch can turn the clusters into
a hole and a new write can start. For a run that is allocated already,
writeback skips the 16 MiB limit and the scan for dirty folios and maps
the rest of the run, as it allocates nothing there. In ->iomap_valid(),
the write skips the clusters before the one that holds the start
of the uncopied range. Writeback may allocate those clusters while
the write runs, and treating the mapping as stale for that would punch
out the rest of its delalloc clusters and reserve them again.

Fixes: b041ca562526 ("ntfs: update iomap and address space operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/aops.c   |  12 ++-
 fs/ntfs/attrib.c |   3 +-
 fs/ntfs/inode.c  |   2 +
 fs/ntfs/inode.h  |   6 ++
 fs/ntfs/iomap.c  | 308 ++++++++++++++++++++++++++++++++++++++++++++++++++++---
 fs/ntfs/iomap.h  |  14 +++
 6 files changed, 322 insertions(+), 23 deletions(-)

diff --git a/fs/ntfs/aops.c b/fs/ntfs/aops.c
index d0d1a8402bc..a9b6a2b3576 100644
--- a/fs/ntfs/aops.c
+++ b/fs/ntfs/aops.c
@@ -256,10 +256,12 @@ static int ntfs_writepages(struct address_space *mapping,
 {
 	struct inode *inode = mapping->host;
 	struct ntfs_inode *ni = NTFS_I(inode);
-	struct iomap_writepage_ctx wpc = {
-		.inode		= mapping->host,
-		.wbc		= wbc,
-		.ops		= &ntfs_writeback_ops,
+	struct ntfs_writeback_ctx ctx = {
+		.wpc = {
+			.inode		= mapping->host,
+			.wbc		= wbc,
+			.ops		= &ntfs_writeback_ops,
+		},
 	};
 	bool need_iput = false;
 	int ret;
@@ -287,7 +289,7 @@ static int ntfs_writepages(struct address_space *mapping,
 	    igrab(inode))
 		need_iput = true;
 
-	ret = iomap_writepages(&wpc);
+	ret = iomap_writepages(&ctx.wpc);
 
 	if (need_iput)
 		iput(inode);
diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 73f0790beb4..411d1c7152c 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -482,7 +482,8 @@ struct runlist_element *__ntfs_attr_find_vcn_nolock(struct runlist *runlist, con
 	 */
 	int rh = READ_ONCE(runlist->rl_hint);
 
-	if (runlist->count <= 1)
+	/* A failed truncation of the runlist drops it but not the count. */
+	if (!runlist->rl || runlist->count <= 1)
 		return ERR_PTR(-ENOENT);
 
 	if (runlist->count - 1 > rh && runlist->rl[rh].vcn <= vcn) {
diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index 937a1f48481..83c4303f850 100644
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
index 4467726df70..d4cc3066ab4 100644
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
index 95806b76316..adbc593f4cc 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -5,6 +5,7 @@
  * Copyright (c) 2025 LG Electronics Co., Ltd.
  */
 
+#include <linux/sizes.h>
 #include <linux/writeback.h>
 
 #include "attrib.h"
@@ -15,12 +16,74 @@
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
+/*
+ * Return where a writeback mapping from @offset may end, at most @end, so
+ * that it allocates no cluster the buffered write in progress has not copied
+ * into yet.  iomap dirties a folio before ->put_folio() moves uncopied_start
+ * past it, so dirty folios can reach into such clusters: stop before the
+ * cluster holding uncopied_start.  When the copy stopped, or is still going
+ * on, inside that cluster, its blocks after the copy are clean but the
+ * cluster is allocated whole: map it on its own, and set @zero when it is
+ * larger than a block and starts below initialized_size, so that it is zeroed
+ * on disk before the runlist shows it.  With @dirty_end, a mapping from that
+ * cluster on also stops after the dirty blocks iomap passed in (clusters
+ * smaller than a folio).  The caller holds the runlist lock: the write records
+ * the range before it makes the clusters delalloc, and clears it only after
+ * it punched out what it did not copy.
+ */
+static loff_t ntfs_uncopied_limit(struct ntfs_inode *ni, loff_t offset,
+				  loff_t dirty_end, loff_t end, bool *zero)
+{
+	u32 cs = ni->vol->cluster_size;
+	unsigned long flags;
+	loff_t cstart;
+
+	read_lock_irqsave(&ni->size_lock, flags);
+	if (ni->uncopied_start >= ni->uncopied_end ||
+	    offset >= ni->uncopied_end)
+		goto out;
+	cstart = round_down(ni->uncopied_start, cs);
+	if (offset < cstart) {
+		end = min(end, cstart);
+		goto out;
+	}
+	if (dirty_end)
+		end = min(end, dirty_end);
+	if (ni->uncopied_start != cstart && offset < cstart + cs) {
+		end = min(end, cstart + cs);
+		if (cs > i_blocksize(VFS_I(ni)) &&
+		    cstart < ni->initialized_size)
+			*zero = true;
+	}
+out:
+	read_unlock_irqrestore(&ni->size_lock, flags);
+	return end;
+}
+
 static void ntfs_iomap_put_folio_non_resident(struct inode *inode, loff_t pos,
-					      unsigned int len, struct folio *folio)
+					      unsigned int len, struct folio *folio,
+					      bool copy)
 {
 	struct ntfs_inode *ni = NTFS_I(inode);
 	unsigned long sector_size = 1UL << inode->i_blkbits;
 	loff_t start_down, end_up, init;
+	unsigned long flags;
 
 	start_down = round_down(pos, sector_size);
 	end_up = (pos + len - 1) | (sector_size - 1);
@@ -61,6 +124,18 @@ static void ntfs_iomap_put_folio_non_resident(struct inode *inode, loff_t pos,
 				    offset2,
 				    folio_size(folio));
 	}
+	/*
+	 * [pos, pos + len) is copied and dirty.  Only the copy moves the
+	 * range: zeroing runs inside ->iomap_begin() of the write too, before
+	 * the copy reaches the cluster it zeroes.
+	 */
+	if (copy && len) {
+		write_lock_irqsave(&ni->size_lock, flags);
+		if (ni->uncopied_start < ni->uncopied_end &&
+		    pos <= ni->uncopied_start && ni->uncopied_start < pos + len)
+			ni->uncopied_start = pos + len;
+		write_unlock_irqrestore(&ni->size_lock, flags);
+	}
 	folio_unlock(folio);
 	folio_put(folio);
 }
@@ -69,16 +144,29 @@ static void ntfs_iomap_put_folio_non_resident(struct inode *inode, loff_t pos,
  * iomap_zero_range is called for an area beyond the initialized size,
  * garbage values can be read, so zeroing out is needed.
  */
-static void ntfs_iomap_put_folio(struct inode *inode, loff_t pos,
-		unsigned int len, struct folio *folio)
+static void __ntfs_iomap_put_folio(struct inode *inode, loff_t pos,
+				   unsigned int len, struct folio *folio,
+				   bool copy)
 {
 	if (NInoNonResident(NTFS_I(inode)))
 		return ntfs_iomap_put_folio_non_resident(inode, pos,
-							 len, folio);
+							 len, folio, copy);
 	folio_unlock(folio);
 	folio_put(folio);
 }
 
+static void ntfs_iomap_put_folio(struct inode *inode, loff_t pos,
+				 unsigned int len, struct folio *folio)
+{
+	__ntfs_iomap_put_folio(inode, pos, len, folio, false);
+}
+
+static void ntfs_iomap_put_copied_folio(struct inode *inode, loff_t pos,
+					unsigned int len, struct folio *folio)
+{
+	__ntfs_iomap_put_folio(inode, pos, len, folio, true);
+}
+
 /* Never 0: a mapping with no cookie is not checked. */
 static u64 ntfs_alloc_cookie(struct ntfs_inode *ni)
 {
@@ -102,6 +190,8 @@ static bool ntfs_iomap_valid(struct inode *inode, const struct iomap *iomap)
 	struct ntfs_inode *ni = NTFS_I(inode);
 	struct ntfs_volume *vol = ni->vol;
 	struct runlist_element *rl;
+	unsigned long flags;
+	loff_t start;
 	s64 vcn, end;
 	bool valid = true;
 
@@ -109,9 +199,21 @@ static bool ntfs_iomap_valid(struct inode *inode, const struct iomap *iomap)
 	    iomap->validity_cookie == ntfs_alloc_cookie(ni))
 		return true;
 
-	vcn = ntfs_bytes_to_cluster(vol, iomap->offset);
+	start = iomap->offset;
+	/*
+	 * Writeback may allocate the clusters this write has copied into
+	 * already; only those from the one the copy is in on matter.
+	 */
+	read_lock_irqsave(&ni->size_lock, flags);
+	if (ni->uncopied_start < ni->uncopied_end &&
+	    ni->uncopied_start > start)
+		start = ni->uncopied_start;
+	read_unlock_irqrestore(&ni->size_lock, flags);
+	vcn = ntfs_bytes_to_cluster(vol, start);
 	end = ntfs_bytes_to_cluster(vol, round_up(iomap->offset + iomap->length,
 						  vol->cluster_size));
+	if (vcn >= end)
+		return true;
 	down_read(&ni->runlist.lock);
 	rl = __ntfs_attr_find_vcn_nolock(&ni->runlist, vcn);
 	if (IS_ERR(rl))
@@ -130,6 +232,12 @@ const struct iomap_write_ops ntfs_iomap_folio_ops = {
 	.iomap_valid = ntfs_iomap_valid,
 };
 
+/* For the copy of a buffered write, which moves its uncopied range. */
+static const struct iomap_write_ops ntfs_iomap_copy_ops = {
+	.put_folio = ntfs_iomap_put_copied_folio,
+	.iomap_valid = ntfs_iomap_valid,
+};
+
 static int ntfs_read_iomap_begin_resident(struct inode *inode, loff_t offset, loff_t length,
 		unsigned int flags, struct iomap *iomap, bool keep_mrec_lock)
 {
@@ -566,17 +674,19 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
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
 
 		iomap->flags = 0;
 		if (lcn <= LCN_HOLE) {
@@ -604,6 +714,7 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 							      iomap->length, 0,
 							      IOMAP_WRITE,
 							      iomap);
+				ntfs_set_uncopied(ni, 0, 0);
 				return err;
 			}
 		}
@@ -628,6 +739,8 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 #define NTFS_IOMAP_FLAGS_DIO		BIT(2)
 #define	NTFS_IOMAP_FLAGS_MKWRITE	BIT(3)
 #define	NTFS_IOMAP_FLAGS_WRITEBACK	BIT(4)
+/* Zero the clusters ->iomap_begin() allocates before mapping them. */
+#define	NTFS_IOMAP_FLAGS_ZERO_NEW	BIT(5)
 
 static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 		loff_t offset, loff_t length, unsigned int flags,
@@ -654,9 +767,22 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 	 * of a cluster that the folio does not cover has to be zeroed on disk
 	 * before other readers can map the cluster.
 	 */
-	zero_new = ntfs_iomap_flags & NTFS_IOMAP_FLAGS_MKWRITE &&
-		   (offset | length) & vol->cluster_size_mask;
+	zero_new = (ntfs_iomap_flags & NTFS_IOMAP_FLAGS_MKWRITE &&
+		    (offset | length) & vol->cluster_size_mask) ||
+		   ntfs_iomap_flags & NTFS_IOMAP_FLAGS_ZERO_NEW;
 	down_write(&ni->runlist.lock);
+	/*
+	 * ntfs_writeback_range() checked the uncopied range under an earlier
+	 * hold of this lock.  A write may have started since and made clusters
+	 * of this run delalloc again, after a truncate or a hole punch.  Check
+	 * it again now.
+	 */
+	if (ntfs_iomap_flags & NTFS_IOMAP_FLAGS_WRITEBACK) {
+		length = ntfs_uncopied_limit(ni, offset, 0, offset + length,
+					     &zero_new) - offset;
+		max_clu_count = ntfs_bytes_to_cluster(vol, length +
+						      vol->cluster_size - 1);
+	}
 	err = ntfs_attr_map_cluster(ni, vcn, &start_lcn, &lcn_count,
 			max_clu_count, &balloc, update_mp,
 			ntfs_iomap_flags & NTFS_IOMAP_FLAGS_WRITEBACK, zero_new);
@@ -1030,6 +1156,9 @@ static int ntfs_buffered_write_iomap_end(struct inode *inode, loff_t pos,
 	    !(flags & IOMAP_FAULT) && written < length)
 		ntfs_write_delalloc_release(inode, pos, length, written, flags,
 					    iomap);
+	/* only a buffered write maps delalloc; what it did not copy is gone */
+	if (iomap->type == IOMAP_DELALLOC)
+		ntfs_set_uncopied(NTFS_I(inode), 0, 0);
 	return written;
 }
 
@@ -1050,7 +1179,7 @@ static DEFINE_IOMAP_ITER_NEXT_END(ntfs_write_iomap_next, ntfs_write_iomap_begin,
 
 ssize_t ntfs_file_buffered_write(struct kiocb *iocb, struct iov_iter *from)
 {
-	const struct iomap_write_ops *ops = &ntfs_iomap_folio_ops;
+	const struct iomap_write_ops *ops = &ntfs_iomap_copy_ops;
 	struct inode *inode = file_inode(iocb->ki_filp);
 
 	/* The inode lock serializes changes to residency. */
@@ -1082,17 +1211,162 @@ static int ntfs_dio_iomap_begin(struct inode *inode, loff_t offset,
 DEFINE_IOMAP_ITER_NEXT_END(ntfs_dio_iomap_next, ntfs_dio_iomap_begin,
 		ntfs_write_iomap_end);
 
+/*
+ * Longest mapping writeback asks for at a time in a run that is not
+ * allocated yet.  With the end of the run (ntfs_writeback_run_end()) it
+ * bounds the scan of ntfs_dirty_range_end(), which runs for every new
+ * mapping: unbounded, a fully dirty file of many extents is scanned once per
+ * extent.  It is the largest cluster size (4096 sectors of 4 KiB), so a
+ * mapping can always cover a whole cluster.
+ */
+#define NTFS_WRITEBACK_MAP_MAX		SZ_16M
+
+/*
+ * Return where the mapping for the dirty blocks [@offset, @offset + @len) of
+ * @folio can end, at most @end: at the end of the run holding @offset, so the
+ * scan for dirty folios need not go further either.  Set @allocated when that
+ * run is allocated already: writeback then allocates nothing.  In a delalloc
+ * run, see ntfs_uncopied_limit(); with clusters smaller than a folio, the
+ * clean blocks of a dirty folio, and the leading ones of the dirty folios
+ * that follow, can be delalloc clusters that the buffered write in progress
+ * has not copied into yet, so stop after the blocks iomap passed in.
+ */
+static loff_t ntfs_writeback_run_end(struct inode *inode, struct folio *folio,
+				     loff_t offset, unsigned int len,
+				     loff_t end, bool *zero, bool *allocated)
+{
+	struct ntfs_inode *ni = NTFS_I(inode);
+	struct ntfs_volume *vol = ni->vol;
+	struct runlist_element *rl;
+
+	*zero = false;
+	*allocated = false;
+	down_read(&ni->runlist.lock);
+	rl = __ntfs_attr_find_vcn_nolock(&ni->runlist,
+					 ntfs_bytes_to_cluster(vol, offset));
+	if (!IS_ERR(rl) && rl->length) {
+		end = min_t(loff_t, end,
+			    ntfs_cluster_to_bytes(vol, rl->vcn + rl->length));
+		*allocated = rl->lcn >= 0;
+		if (rl->lcn == LCN_DELALLOC) {
+			loff_t dirty_end = 0;
+
+			if (vol->cluster_size < folio_size(folio))
+				dirty_end = offset + len;
+			end = ntfs_uncopied_limit(ni, offset, dirty_end, end,
+						  zero);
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
+static loff_t ntfs_dirty_range_end(struct ntfs_writeback_ctx *ctx,
+				   struct folio *folio, loff_t end)
+{
+	struct address_space *mapping = ctx->wpc.inode->i_mapping;
+	pgoff_t index = folio_next_index(folio);
+	pgoff_t last = min_t(u64, DIV_ROUND_UP(end, PAGE_SIZE), ULONG_MAX);
+
+	/*
+	 * When the allocation of an earlier mapping came up short, writeback
+	 * comes back here for a folio inside the range that was found dirty
+	 * then.  Look only past that range, or a file written into fragmented
+	 * free space is scanned once per extent.  A folio of the range that
+	 * is clean by now was written back or truncated, and a buffered write
+	 * that dirties it again is held off by ntfs_uncopied_limit().
+	 */
+	if (folio->index >= ctx->dirty_index && index < ctx->dirty_end)
+		index = ctx->dirty_end;
+	while (index < last &&
+	       xa_get_mark(&mapping->i_pages, index, PAGECACHE_TAG_DIRTY))
+		index++;
+	ctx->dirty_index = folio->index;
+	ctx->dirty_end = index;
+	/* At s_maxbytes the end of the last folio does not fit in a loff_t. */
+	return index < last ? (loff_t)index << PAGE_SHIFT : end;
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
+	unsigned long flags;
+	pgoff_t index;
+	loff_t init;
+
+	*zero = false;
+	if (cs <= PAGE_SIZE)
+		return end;
+	read_lock_irqsave(&ni->size_lock, flags);
+	init = round_up(ni->initialized_size, PAGE_SIZE);
+	read_unlock_irqrestore(&ni->size_lock, flags);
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
+		struct ntfs_writeback_ctx *ctx =
+			container_of(wpc, struct ntfs_writeback_ctx, wpc);
+		struct inode *inode = wpc->inode;
+		struct ntfs_inode *ni = NTFS_I(inode);
+		int ntfs_iomap_flags = NTFS_IOMAP_FLAGS_WRITEBACK;
+		unsigned long flags;
+		loff_t end;
+		bool zero = false, zero_partial, allocated;
 		int error;
 
-		error = __ntfs_write_iomap_begin(wpc->inode, offset,
-				NTFS_I(wpc->inode)->allocated_size - offset,
-				IOMAP_WRITE, &wpc->iomap,
-				NTFS_IOMAP_FLAGS_WRITEBACK);
+		read_lock_irqsave(&ni->size_lock, flags);
+		end = ni->allocated_size;
+		read_unlock_irqrestore(&ni->size_lock, flags);
+
+		end = ntfs_writeback_run_end(inode, folio, offset, len, end,
+					     &zero_partial, &allocated);
+		/* an allocated run is mapped whole, nothing gets allocated */
+		if (!allocated) {
+			end = offset + min_t(u64, end - offset,
+					     NTFS_WRITEBACK_MAP_MAX);
+			end = ntfs_dirty_range_end(ctx, folio, end);
+			end = ntfs_writeback_cluster_end(inode, folio, offset,
+							 end, &zero);
+		}
+		if (zero || zero_partial)
+			ntfs_iomap_flags |= NTFS_IOMAP_FLAGS_ZERO_NEW;
+		error = __ntfs_write_iomap_begin(inode, offset, end - offset,
+						 IOMAP_WRITE, &wpc->iomap,
+						 ntfs_iomap_flags);
 		if (error)
 			return error;
 	}
diff --git a/fs/ntfs/iomap.h b/fs/ntfs/iomap.h
index 12721eda51b..46029fcbb4f 100644
--- a/fs/ntfs/iomap.h
+++ b/fs/ntfs/iomap.h
@@ -17,6 +17,20 @@ DECLARE_IOMAP_ITER_NEXT(ntfs_seek_iomap_next);
 DECLARE_IOMAP_ITER_NEXT(ntfs_page_mkwrite_iomap_next);
 DECLARE_IOMAP_ITER_NEXT(ntfs_dio_iomap_next);
 extern const struct iomap_writeback_ops ntfs_writeback_ops;
+
+/*
+ * Writeback context of ntfs_writepages(), the only user of
+ * ntfs_writeback_ops.
+ */
+struct ntfs_writeback_ctx {
+	struct iomap_writepage_ctx wpc;
+	/*
+	 * The folios from dirty_index up to dirty_end were dirty when
+	 * ntfs_dirty_range_end() looked at them.
+	 */
+	pgoff_t dirty_index;
+	pgoff_t dirty_end;
+};
 extern const struct iomap_write_ops ntfs_iomap_folio_ops;
 ssize_t ntfs_file_buffered_write(struct kiocb *iocb, struct iov_iter *from);
 extern int ntfs_dio_zero_range(struct inode *inode, loff_t offset, loff_t length);

-- 
2.56.1

