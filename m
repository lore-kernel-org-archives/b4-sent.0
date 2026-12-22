From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:25:57 +0100
Subject: [PATCH v13 08/22] ntfs: punch out the delalloc reservation of a
 failed buffered write
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v13-8-6c1c5ef47a43@proton.me>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=15955;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=hROWuolMy6Kj+PbjkD6GtuiIG+9vZxN7nWSgwC/Aw7M=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNwxM4d7Uo7evcWsQsk1b6Q0yE47b7V7YjjuXcp669/
 NgTWqDeUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgIm81WFkaLt3yjVJYfvr/Z+5
 M4Wko+zuv2zY9FAmw8u0UGHq3H6xHQz/VF+k3fEtV1a7m/JOleuIo2Ttkwm5afes1ud9d7f34W1
 lAAA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_write_simple_iomap_begin_non_resident() turns the holes a buffered
write covers into LCN_DELALLOC runs and reserves their clusters before
any data is copied. If the copy then fails or comes up short (EFAULT
from the user buffer, a fatal signal), the clusters that no dirty folio
covers stay delalloc. Writeback never allocates them, so the reservation
is kept until the inode is evicted, and the stale runs survive
the writeback that fallocate() relies on before it edits the runlist.

Reproducer: a pwrite() of 512 KiB from an unmapped address into a hole
of a 1 MiB sparse file fails with EFAULT and leaves 128 (4 KiB) clusters
reserved after sync. A FALLOC_FL_PUNCH_HOLE or COLLAPSE_RANGE through
the range then hits the run splitting bug fixed by the previous patch.

Do what XFS does: in ->iomap_end() of a delalloc mapping that
was not written completely, let iomap_write_delalloc_release() find
the ranges without dirty data and turn the clusters entirely inside them
back into holes, releasing their reservation. Clusters that still hold
dirty data stay delalloc, including the partial first and last clusters
of an unaligned write that ->iomap_begin() zeroed in the page cache;
those are written back as zeros, as before. Delalloc runs are holes
on disk, so the mapping pairs do not change. Only a mapping that
->iomap_begin() made out of a hole is marked IOMAP_F_NEW,
so ->iomap_end() punches out only clusters that the write itself made
delalloc.

The error path of ->iomap_begin() itself, taken when zeroing the edges
of the new run fails, only subtracted the reservation and left the run
and i_dealloc_clusters in place, so a later truncate or eviction would
release it a second time. Use the same release there.

A failed write that moved the file size is then rolled back
by ntfs_write_rollback(), which drops the folios past the old size and
truncates the attribute back to the old allocation, so a delalloc
cluster that ->iomap_end() kept for its dirty folio is released by that
truncate. A FALLOC_FL_KEEP_SIZE preallocation past a hole keeps
the allocation, so a zeroed edge cluster in that hole stayed reserved.
Punch out the delalloc clusters of the write that the rollback leaves
wholly past the new size and below what the truncate keeps.

If the zeroing of the rollback fails, or the initialized size cannot
be restored, the rollback drops the folios past the new initialized
size. The punch above starts at the new data size, which can lie above
the new initialized size, and it does not run at all when
the initialized size could not be restored, so the write's delalloc
clusters wholly past the new initialized size stayed reserved.
An injected failure in ntfs_attr_set_initialized_size() during a failed
write past the end of a file left one cluster reserved. Punch out those
clusters right after dropping the folios.

Fixes: b041ca562526 ("ntfs: update iomap and address space operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c |  69 ++++++++++++++++++++++++++++++++++
 fs/ntfs/attrib.h |   1 +
 fs/ntfs/file.c   |  42 ++++++++++++++++++++-
 fs/ntfs/iomap.c  | 111 +++++++++++++++++++++++++++++++++++++++++++++++++------
 4 files changed, 211 insertions(+), 12 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 23963b75abd..a5e6b8c88d1 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -4502,6 +4502,75 @@ void ntfs_release_delalloc_evicted(struct ntfs_inode *ni)
 	__ntfs_release_delalloc_from(ni, 0);
 }
 
+/*
+ * ntfs_attr_punch_delalloc - turn delalloc runs back into holes
+ * @ni:		non-resident ntfs attribute
+ * @start_vcn:	first vcn of the range
+ * @len:	number of clusters in the range
+ *
+ * Turn the LCN_DELALLOC parts of [@start_vcn, @start_vcn + @len) into holes
+ * and give back their reservation.  Used when a buffered write that reserved
+ * them failed before it dirtied any folio over them, so that writeback will
+ * never allocate them.  Runs that are not delalloc (anymore) are left alone.
+ * Delalloc runs are stored as holes on disk, so the mapping pairs need no
+ * update.
+ *
+ * The caller holds the mrec_lock of the base inode and the runlist lock for
+ * writing.
+ */
+void ntfs_attr_punch_delalloc(struct ntfs_inode *ni, s64 start_vcn, s64 len)
+{
+	struct runlist_element *rl, *new_rl, *punch_rl;
+	s64 vcn = start_vcn, end_vcn = start_vcn + len, run_end;
+	size_t new_rl_count;
+	int err;
+
+	lockdep_assert_held_write(&ni->runlist.lock);
+
+	err = ntfs_attr_map_whole_runlist(ni);
+	if (err) {
+		ntfs_error(ni->vol->sb,
+			   "Failed to map the runlist to drop delalloc runs: %d", err);
+		return;
+	}
+
+	rl = ntfs_rl_find_vcn_nolock(ni->runlist.rl, vcn);
+	while (vcn < end_vcn && rl && rl->length) {
+		run_end = min(rl->vcn + rl->length, end_vcn);
+		if (rl->lcn != LCN_DELALLOC) {
+			/* runs are contiguous: the next one starts at run_end */
+			vcn = run_end;
+			rl++;
+			continue;
+		}
+
+		new_rl = ntfs_rl_punch_hole(ni->runlist.rl,
+					    (int)ni->runlist.count, vcn,
+					    run_end - vcn, &punch_rl,
+					    &new_rl_count);
+		if (!IS_ERR(new_rl)) {
+			kvfree(punch_rl);
+			ni->runlist.rl = new_rl;
+			ni->runlist.count = new_rl_count;
+		} else if (vcn == rl->vcn && run_end == rl->vcn + rl->length) {
+			/* A whole run needs no memory to become a hole. */
+			rl->lcn = LCN_HOLE;
+		} else {
+			ntfs_error(ni->vol->sb,
+				   "Failed to drop delalloc run at vcn 0x%llx: %ld",
+				   vcn, PTR_ERR(new_rl));
+			break;
+		}
+
+		ntfs_release_dirty_clusters(ni->vol, run_end - vcn);
+		ni->i_dealloc_clusters -= min_t(s64, run_end - vcn,
+						ni->i_dealloc_clusters);
+		vcn = run_end;
+		/* the punch may have given the runlist a new array */
+		rl = ntfs_rl_find_vcn_nolock(ni->runlist.rl, vcn);
+	}
+}
+
 /*
  * ntfs_non_resident_attr_shrink - shrink a non-resident, open ntfs attribute
  * @ni:		non-resident ntfs attribute to shrink
diff --git a/fs/ntfs/attrib.h b/fs/ntfs/attrib.h
index e894ee50340..b89fbea5771 100644
--- a/fs/ntfs/attrib.h
+++ b/fs/ntfs/attrib.h
@@ -111,6 +111,7 @@ int ntfs_non_resident_attr_insert_range(struct ntfs_inode *ni, s64 start_vcn, s6
 int ntfs_non_resident_attr_collapse_range(struct ntfs_inode *ni, s64 start_vcn, s64 len);
 int ntfs_non_resident_attr_punch_hole(struct ntfs_inode *ni, s64 start_vcn, s64 len);
 void ntfs_release_delalloc_evicted(struct ntfs_inode *ni);
+void ntfs_attr_punch_delalloc(struct ntfs_inode *ni, s64 start_vcn, s64 len);
 int __ntfs_attr_truncate_vfs(struct ntfs_inode *ni, const s64 newsize,
 		const s64 i_size);
 int ntfs_attr_expand(struct ntfs_inode *ni, const s64 newsize, const s64 prealloc_size);
diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index 5a041108cec..49bf3886221 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -947,6 +947,34 @@ static int ntfs_zero_range_unkillable(struct inode *inode, loff_t pos,
 	return zw.err;
 }
 
+/*
+ * ->iomap_end() punches out the delalloc clusters of a failed write that no
+ * dirty folio covers, and keeps those that do, such as a cluster that
+ * ->iomap_begin() zeroed in part.  The rollback then drops such a folio along
+ * with the size, and its cluster, wholly past the new size, would stay
+ * reserved: writeback never allocates it.  __ntfs_attr_truncate_vfs()
+ * releases what lies past @keep, so punch out the clusters of [@pos, @end)
+ * between the new size and @keep, where a FALLOC_FL_KEEP_SIZE preallocation
+ * keeps the attribute allocated.  The caller holds the invalidate lock and
+ * the base inode's mrec_lock, and has truncated the page cache to @new_size.
+ */
+static void ntfs_write_punch_past_eof(struct ntfs_inode *ni, loff_t pos,
+				      loff_t end, loff_t new_size, loff_t keep)
+{
+	struct ntfs_volume *vol = ni->vol;
+	loff_t start = max(round_up(new_size, vol->cluster_size),
+			   round_down(pos, vol->cluster_size));
+	loff_t stop = min(round_up(keep, vol->cluster_size),
+			  round_up(end, vol->cluster_size));
+
+	if (start >= stop)
+		return;
+	down_write(&ni->runlist.lock);
+	ntfs_attr_punch_delalloc(ni, ntfs_bytes_to_cluster(vol, start),
+				 ntfs_bytes_to_cluster(vol, stop - start));
+	up_write(&ni->runlist.lock);
+}
+
 /*
  * Both sizes were moved to the end of the write before the copy, so a short
  * write, like a failed one, must take back what it did not write.  @written
@@ -1013,17 +1041,27 @@ static void ntfs_write_rollback(struct kiocb *iocb, ssize_t written,
 	if (ni->initialized_size != new_init_size &&
 	    NInoNonResident(ni)) {
 		struct ntfs_inode *mrec_ni = ntfs_base_inode(ni);
+		bool dropped = ni->initialized_size > new_init_size;
 
 		/*
 		 * Only reached when the zeroing above failed or did not apply.
 		 * Drop what was cached past the new initialized size, as
 		 * __ntfs_extend_initialized_size() does.
 		 */
-		if (ni->initialized_size > new_init_size)
+		if (dropped)
 			truncate_pagecache_range(vi, new_init_size,
 					max_t(loff_t, i_size_read(vi),
 					      ni->initialized_size) - 1);
 		mutex_lock(&mrec_ni->mrec_lock);
+		/*
+		 * The write's delalloc clusters wholly past the new initialized
+		 * size lost their folios, so writeback would never allocate
+		 * them.  The punch after the data size update below starts at
+		 * the new data size and misses those under it.
+		 */
+		if (dropped && !NInoCompressed(ni))
+			ntfs_write_punch_past_eof(ni, pos, end, new_init_size,
+						  end);
 		init_err = ntfs_attr_set_initialized_size(ni,
 				new_init_size);
 		mutex_unlock(&mrec_ni->mrec_lock);
@@ -1047,6 +1085,8 @@ static void ntfs_write_rollback(struct kiocb *iocb, ssize_t written,
 			loff_t keep = max(new_data_size,
 					  old_alloc_size);
 
+			ntfs_write_punch_past_eof(ni, pos, end, new_data_size,
+						  keep);
 			if (ni->allocated_size > keep)
 				data_err = __ntfs_attr_truncate_vfs(ni,
 						keep, keep);
diff --git a/fs/ntfs/iomap.c b/fs/ntfs/iomap.c
index 616a40a7925..8cb1524779e 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -377,6 +377,10 @@ static int ntfs_zero_range(struct inode *inode, loff_t offset, loff_t length)
 				NULL);
 }
 
+static void ntfs_write_delalloc_release(struct inode *inode, loff_t pos,
+					loff_t length, ssize_t written,
+					unsigned int flags, struct iomap *iomap);
+
 static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_t offset,
 						      loff_t length, struct iomap *iomap)
 {
@@ -513,10 +517,17 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 		else
 			iomap->length = length;
 
-		iomap->flags = IOMAP_F_NEW;
+		iomap->flags = 0;
 		if (lcn <= LCN_HOLE) {
 			loff_t end = offset + length;
 
+			/*
+			 * The whole mapping was a hole before this write.  Only
+			 * then are its delalloc clusters new: ->iomap_end()
+			 * punches out what such a write did not copy.
+			 */
+			iomap->flags |= IOMAP_F_NEW;
+
 			if (vcn_ofs || ((vol->cluster_size > iomap->length) &&
 					end < ni->initialized_size)) {
 				loff_t z_start, z_end;
@@ -548,7 +559,13 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 			if (err == -EPERM)
 				err = 0;
 			if (err) {
-				ntfs_release_dirty_clusters(vol, max_clu_count);
+				/*
+				 * Nothing will be copied: drop the delalloc
+				 * clusters that no zeroed folio covers.
+				 */
+				ntfs_write_delalloc_release(inode, offset,
+							    iomap->length, 0,
+							    IOMAP_WRITE, iomap);
 				return err;
 			}
 		}
@@ -805,18 +822,75 @@ static int ntfs_write_iomap_begin(struct inode *inode, loff_t offset,
 			NTFS_IOMAP_FLAGS_BEGIN);
 }
 
-static DEFINE_IOMAP_ITER_NEXT(ntfs_write_iomap_next, ntfs_write_iomap_begin);
+static void ntfs_write_delalloc_punch(struct inode *inode, loff_t offset,
+				      loff_t length, struct iomap *iomap)
+{
+	struct ntfs_inode *ni = NTFS_I(inode);
+	struct ntfs_inode *mrec_ni = ntfs_inode_is_named_stream(ni) ?
+			ntfs_base_inode(ni) : ni;
+	struct ntfs_volume *vol = ni->vol;
+	/* Clusters that still hold some dirty data stay delalloc. */
+	loff_t start = round_up(offset, vol->cluster_size);
+	loff_t end = round_down(offset + length, vol->cluster_size);
+
+	if (start >= end)
+		return;
 
-ssize_t ntfs_file_buffered_write(struct kiocb *iocb, struct iov_iter *from)
+	mutex_lock(&mrec_ni->mrec_lock);
+	down_write(&ni->runlist.lock);
+	ntfs_attr_punch_delalloc(ni, ntfs_bytes_to_cluster(vol, start),
+				 ntfs_bytes_to_cluster(vol, end - start));
+	up_write(&ni->runlist.lock);
+	mutex_unlock(&mrec_ni->mrec_lock);
+}
+
+/*
+ * A buffered write that failed or copied less than it mapped leaves delalloc
+ * clusters that no dirty folio covers: writeback never allocates them, so
+ * their reservation would stay until the inode is evicted, and the stale
+ * delalloc runs would outlive the flush done by fallocate() and friends.
+ * Punch them out again, keeping every cluster that has dirty data in the
+ * page cache.
+ */
+static void ntfs_write_delalloc_release(struct inode *inode, loff_t pos,
+					loff_t length, ssize_t written,
+					unsigned int flags, struct iomap *iomap)
 {
-	const struct iomap_write_ops *ops = &ntfs_iomap_folio_ops;
-	struct inode *inode = file_inode(iocb->ki_filp);
+	struct ntfs_volume *vol = NTFS_I(inode)->vol;
+	loff_t start_byte, end_byte;
 
-	/* The inode lock serializes changes to residency. */
-	if (!NInoNonResident(NTFS_I(inode)))
-		ops = &ntfs_resident_write_ops;
-	return iomap_file_buffered_write(iocb, from, ntfs_write_iomap_next, ops,
-					 NULL);
+	/*
+	 * Delalloc is reserved per cluster, which can be larger than the
+	 * block size iomap_last_written_block() would round to.
+	 */
+	if (written)
+		start_byte = round_up(pos + written, vol->cluster_size);
+	else
+		start_byte = round_down(pos, vol->cluster_size);
+	end_byte = round_up(pos + length, vol->cluster_size);
+	if (start_byte >= end_byte)
+		return;
+
+	filemap_invalidate_lock(inode->i_mapping);
+	iomap_write_delalloc_release(inode, start_byte, end_byte, flags, iomap,
+				     ntfs_write_delalloc_punch);
+	filemap_invalidate_unlock(inode->i_mapping);
+}
+
+/*
+ * ->iomap_end of a buffered write.  A resident write maps its record in
+ * ->get_folio() and drops mrec_lock in ->put_folio(), so there is nothing
+ * to unlock here.
+ */
+static int ntfs_buffered_write_iomap_end(struct inode *inode, loff_t pos,
+					 loff_t length, ssize_t written,
+					 unsigned int flags, struct iomap *iomap)
+{
+	if (iomap->type == IOMAP_DELALLOC && iomap->flags & IOMAP_F_NEW &&
+	    !(flags & IOMAP_FAULT) && written < length)
+		ntfs_write_delalloc_release(inode, pos, length, written, flags,
+					    iomap);
+	return written;
 }
 
 static int ntfs_write_iomap_end(struct inode *inode, loff_t pos, loff_t length,
@@ -831,6 +905,21 @@ static int ntfs_write_iomap_end(struct inode *inode, loff_t pos, loff_t length,
 	return written;
 }
 
+static DEFINE_IOMAP_ITER_NEXT_END(ntfs_write_iomap_next, ntfs_write_iomap_begin,
+		ntfs_buffered_write_iomap_end);
+
+ssize_t ntfs_file_buffered_write(struct kiocb *iocb, struct iov_iter *from)
+{
+	const struct iomap_write_ops *ops = &ntfs_iomap_folio_ops;
+	struct inode *inode = file_inode(iocb->ki_filp);
+
+	/* The inode lock serializes changes to residency. */
+	if (!NInoNonResident(NTFS_I(inode)))
+		ops = &ntfs_resident_write_ops;
+	return iomap_file_buffered_write(iocb, from, ntfs_write_iomap_next, ops,
+					 NULL);
+}
+
 static int ntfs_page_mkwrite_iomap_begin(struct inode *inode, loff_t offset,
 				  loff_t length, unsigned int flags,
 				  struct iomap *iomap, struct iomap *srcmap)

-- 
2.56.1

