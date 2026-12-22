From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:40:40 +0100
Subject: [PATCH v14 15/23] ntfs: allocate delalloc clusters at writeback
 only for dirty folios
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v14-15-bd44bfa84fa7@proton.me>
References: <20261222-b4-ntfs-delalloc-fixes-v14-0-bd44bfa84fa7@proton.me>
In-Reply-To: <20261222-b4-ntfs-delalloc-fixes-v14-0-bd44bfa84fa7@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=13634;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=pJa1Jpf73NLpVfGnLWpa7JsFZvAPWeyJGMDZvN89d5M=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5X8+Jm4IzIzSf6dx8u4c5Y7iSUI3XSMaJGccTQjZa
 b7N+rVHRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACbSxMvI0GVf8rbj2rnXq89E
 fH9TuTqxw36+ddlt70Uf3JNVUy/GNDMybPP5eaPn2LJVUn1iF2ZOKNSfJvnIWSzURLrS0OSZP6M
 xLwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A buffered write into a hole maps its whole range as one delalloc run
in ->iomap_begin() and then copies the data folio by folio. Writeback
that runs meanwhile (the flusher, sync_file_range(), fadvise(DONTNEED),
FIEMAP_FLAG_SYNC) allocates the whole run, also the clusters whose data
has not been copied yet. Readers that do not take the inode lock (page
faults, splice()) then map those clusters, find no folio in the page
cache, and read what the reused clusters held before, data of deleted
files. The stale folios stay in the page cache.

Reproducer: fill the free space with a marker pattern and delete it,
create a sparse file, and fill its holes with buffered writes of 1 to 8
clusters while other processes call fadvise(DONTNEED) on the range being
written and read it through new mappings and splice(). With 4 KiB
clusters the marker shows up within seconds, with 64 KiB clusters too.

Every other delalloc cluster is dirty as a whole, since the write zeroes
the parts of its edge clusters that it does not cover. So it is enough
to keep writeback away from the clusters of the write in progress.
The inode lock allows only one at a time, so record the range that
it has not copied yet in the inode. ->iomap_begin() sets it before
writeback can see the new delalloc clusters, and ->put_folio() moves
its start past what was copied.

Writeback looks at the range under the runlist lock, right before
it allocates. A mapping that starts before the range ends there. iomap
marks a folio dirty before ->put_folio(), and a copy can stop inside
a cluster when the source goes away, so writeback can also find dirty
blocks in a cluster of the range. It maps that cluster alone then, and
zeroes it on disk before the runlist shows it.

In ->iomap_valid(), the write skips the clusters that it has copied.
Writeback may allocate those while the write runs, and treating
the mapping as stale for that would punch out the rest of its delalloc
clusters and reserve them again.

Fixes: b041ca562526 ("ntfs: update iomap and address space operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c |   3 +-
 fs/ntfs/file.c   |   2 +
 fs/ntfs/inode.c  |   2 +
 fs/ntfs/inode.h  |   6 +++
 fs/ntfs/iomap.c  | 126 ++++++++++++++++++++++++++++++++++++++++++++++++++-----
 fs/ntfs/iomap.h  |   1 +
 6 files changed, 128 insertions(+), 12 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index c5c5f3daae1..40c2835162a 100644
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
diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index bc7eb5cf336..b908e5d049b 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -1231,6 +1231,8 @@ ssize_t ntfs_file_write_iter(struct kiocb *iocb, struct iov_iter *from)
 	if (ret < count && ret != -EIOCBQUEUED)
 		ntfs_write_rollback(iocb, ret, pos, end, old_init_size,
 				    old_data_size, old_alloc_size);
+	if (ni->uncopied_end)
+		ntfs_set_uncopied(ni, 0, 0);
 out_lock:
 	inode_unlock(vi);
 	if (ret > 0)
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
index 4467726df70..95e6f455e7a 100644
--- a/fs/ntfs/inode.h
+++ b/fs/ntfs/inode.h
@@ -96,6 +96,10 @@ enum ntfs_inode_mutex_lock_class {
  * @i_dealloc_clusters: delayed allocated clusters.
  * @alloc_seq: bumped under the runlist lock whenever clusters are allocated
  *   for a hole or delalloc run; a buffered write's ->iomap_valid() uses it.
+ * @uncopied_start: start of the range that the buffered or direct write in
+ *   progress has not written yet, see ntfs_writeback_limit().  Guarded by
+ *   @size_lock.
+ * @uncopied_end: end of that range; none when not above @uncopied_start.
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
index 407cc6cbd9f..2581bdbeee7 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -15,12 +15,63 @@
 /* iomap->flags: ->iomap_begin() turned a hole into this delalloc mapping */
 #define NTFS_IOMAP_F_WAS_HOLE		IOMAP_F_PRIVATE
 
+/*
+ * The write in progress (the inode lock allows one at a time) has not written
+ * [@start, @end) yet, but the range can be delalloc and below initialized_size.
+ */
+void ntfs_set_uncopied(struct ntfs_inode *ni, loff_t start, loff_t end)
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
+ * Return where a writeback mapping from @offset may end, at most @end.
+ *
+ * A delalloc cluster is dirty as a whole up to initialized_size, so writeback
+ * can allocate a run of them at once and write what is dirty.  The exception
+ * is a cluster that the write in progress has not copied into yet: readers that
+ * do not take the inode lock (page faults, splice()) would find its old
+ * contents.  Stop before those.  iomap dirties a folio before ->put_folio()
+ * moves uncopied_start, so writeback can also start in one of them.  Map that
+ * one alone then, and set @zero, to zero it on disk before the runlist shows it.
+ *
+ * The caller holds the runlist lock for writing.
+ */
+static loff_t ntfs_writeback_limit(struct ntfs_inode *ni, loff_t offset,
+				   loff_t end, bool *zero)
+{
+	u32 cs = ni->vol->cluster_size;
+	unsigned long flags;
+	loff_t start;
+
+	read_lock_irqsave(&ni->size_lock, flags);
+	if (ni->uncopied_start < ni->uncopied_end &&
+	    offset < round_up(ni->uncopied_end, cs)) {
+		start = round_down(ni->uncopied_start, cs);
+		if (offset < start) {
+			end = min(end, start);
+		} else {
+			end = min(end, round_down(offset, cs) + cs);
+			*zero = true;
+		}
+	}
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
@@ -61,6 +112,19 @@ static void ntfs_iomap_put_folio_non_resident(struct inode *inode, loff_t pos,
 				    offset2,
 				    folio_size(folio));
 	}
+	/*
+	 * [pos, pos + len) is copied and dirty.  Only the copy moves the
+	 * range: zeroing runs inside ->iomap_begin() of the write too, before
+	 * the copy reaches the cluster it zeroes.  Only the write that got here
+	 * sets the range, so it can look without the lock whether there is one.
+	 */
+	if (copy && len && ni->uncopied_start < ni->uncopied_end) {
+		write_lock_irqsave(&ni->size_lock, flags);
+		if (ni->uncopied_start < ni->uncopied_end &&
+		    pos <= ni->uncopied_start && ni->uncopied_start < pos + len)
+			ni->uncopied_start = pos + len;
+		write_unlock_irqrestore(&ni->size_lock, flags);
+	}
 	folio_unlock(folio);
 	folio_put(folio);
 }
@@ -69,16 +133,29 @@ static void ntfs_iomap_put_folio_non_resident(struct inode *inode, loff_t pos,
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
@@ -102,6 +179,8 @@ static bool ntfs_iomap_valid(struct inode *inode, const struct iomap *iomap)
 	struct ntfs_inode *ni = NTFS_I(inode);
 	struct ntfs_volume *vol = ni->vol;
 	struct runlist_element *rl;
+	unsigned long flags;
+	loff_t start;
 	s64 vcn, end;
 	bool valid = true;
 
@@ -109,7 +188,18 @@ static bool ntfs_iomap_valid(struct inode *inode, const struct iomap *iomap)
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
+	    ni->uncopied_start > start &&
+	    ni->uncopied_start < iomap->offset + iomap->length)
+		start = ni->uncopied_start;
+	read_unlock_irqrestore(&ni->size_lock, flags);
+	vcn = ntfs_bytes_to_cluster(vol, start);
 	end = ntfs_bytes_to_cluster(vol, round_up(iomap->offset + iomap->length,
 						  vol->cluster_size));
 	down_read(&ni->runlist.lock);
@@ -130,6 +220,12 @@ const struct iomap_write_ops ntfs_iomap_folio_ops = {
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
@@ -566,17 +662,19 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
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
@@ -660,6 +758,12 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 		   (vol->cluster_size > PAGE_SIZE ||
 		    offset + length < i_size_read(inode));
 	down_write(&ni->runlist.lock);
+	if (ntfs_iomap_flags & NTFS_IOMAP_FLAGS_WRITEBACK) {
+		length = ntfs_writeback_limit(ni, offset, offset + length,
+					      &zero_new) - offset;
+		max_clu_count = ntfs_bytes_to_cluster(vol, length +
+						      vol->cluster_size - 1);
+	}
 	err = ntfs_attr_map_cluster(ni, vcn, &start_lcn, &lcn_count,
 			max_clu_count, &balloc, update_mp,
 			ntfs_iomap_flags & NTFS_IOMAP_FLAGS_WRITEBACK, zero_new);
@@ -1053,7 +1157,7 @@ static DEFINE_IOMAP_ITER_NEXT_END(ntfs_write_iomap_next, ntfs_write_iomap_begin,
 
 ssize_t ntfs_file_buffered_write(struct kiocb *iocb, struct iov_iter *from)
 {
-	const struct iomap_write_ops *ops = &ntfs_iomap_folio_ops;
+	const struct iomap_write_ops *ops = &ntfs_iomap_copy_ops;
 	struct inode *inode = file_inode(iocb->ki_filp);
 
 	/* The inode lock serializes changes to residency. */
diff --git a/fs/ntfs/iomap.h b/fs/ntfs/iomap.h
index 12721eda51b..58712db26da 100644
--- a/fs/ntfs/iomap.h
+++ b/fs/ntfs/iomap.h
@@ -18,6 +18,7 @@ DECLARE_IOMAP_ITER_NEXT(ntfs_page_mkwrite_iomap_next);
 DECLARE_IOMAP_ITER_NEXT(ntfs_dio_iomap_next);
 extern const struct iomap_writeback_ops ntfs_writeback_ops;
 extern const struct iomap_write_ops ntfs_iomap_folio_ops;
+void ntfs_set_uncopied(struct ntfs_inode *ni, loff_t start, loff_t end);
 ssize_t ntfs_file_buffered_write(struct kiocb *iocb, struct iov_iter *from);
 extern int ntfs_dio_zero_range(struct inode *inode, loff_t offset, loff_t length);
 int ntfs_zero_range_unkillable(struct inode *inode, loff_t pos, loff_t len);

-- 
2.56.1

