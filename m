From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:40:43 +0100
Subject: [PATCH v14 18/23] ntfs: zero a partly initialized cluster before
 raising initialized_size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v14-18-bd44bfa84fa7@proton.me>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=9289;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=uYnjOPXwqiVsXBbwS2mUOlbHaufVZtYhsv8XAZMO5sc=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5X82vbw6a6ZmtsyUObfshWfOaNVKfeWlo6gkffiy7
 6PKwqSGjlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAEykgJnhf/XCtTeOLGn3YE0W
 /ff70LJ295+yD6x70re8ffd5zoJZYnMYGd5OXxZjF5bJ4iGg0+K990mZ/2yZzE/xIW+59M9ume8
 jxwAA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A buffered write that ends past the initialized size raises
initialized_size before it copies its data, and
__ntfs_extend_initialized_size() zeroes from the old initialized size
only up to the start of the write. When the write starts at or below
the old initialized size, the rest of the cluster that contains the old
initialized size is left untouched: its blocks in the page cache stay
clean, and on disk the cluster still holds old data. Writeback that runs
during the copy (the flusher, sync_file_range(), fadvise(DONTNEED))
writes only the dirty blocks of the cluster. If writeback allocates
the cluster, page faults and splice(), which do not wait for the inode
lock, can read the rest of the cluster from the disk. That range is now
below initialized_size, so they see data of deleted files.

Reproducer: fill the free space with a pattern and delete that data.
Write one block of a 1 to 4 KiB cluster, and then write the whole
cluster from a buffer that faults through userfaultfd. While the copy
waits, write the file back with sync_file_range(), drop the page, and
read the cluster through a shared mapping: the rest of the cluster shows
the pattern.

To fix this, also zero what the write will copy into, up to the end
of the cluster that holds the old initialized size, so that those blocks
are dirty and writeback writes them. If the cluster is not allocated
yet, record the range of the write before raising the size instead.
Writeback then zeroes a cluster of that range on disk when it allocates
it.

A write that ends in the block of the old initialized size does not need
this. For a direct write into a cluster that is already allocated,
the zeroes would reach the disk right before the data, so skip them,
too. Such a cluster can show old data until the write reaches it, like
the clusters after it that fallocate() allocated. That needs a patch
of its own.

Fixes: af0db57d4293 ("ntfs: update inode operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/file.c  | 10 ++++++----
 fs/ntfs/inode.c | 46 +++++++++++++++++++++++++++++++++++++++-------
 fs/ntfs/inode.h |  4 ++--
 fs/ntfs/iomap.c | 12 +++++++++---
 4 files changed, 56 insertions(+), 16 deletions(-)

diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index 4f58f09b069..db896df7096 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -834,7 +834,7 @@ static int ntfs_dio_append_to_buffered(struct kiocb *iocb,
 	filemap_invalidate_lock(vi->i_mapping);
 	ntfs_pagecache_zero_eof(vi, end);
 	i_size_write(vi, end);
-	err = __ntfs_extend_initialized_size(vi, iocb->ki_pos, end);
+	err = __ntfs_extend_initialized_size(vi, iocb->ki_pos, end, false);
 	filemap_invalidate_unlock(vi->i_mapping);
 	return err;
 }
@@ -1313,13 +1313,15 @@ ssize_t ntfs_file_write_iter(struct kiocb *iocb, struct iov_iter *from)
 			i_size_write(vi, new_size);
 		if (!ret && NInoNonResident(ni) && !NInoCompressed(ni) &&
 		    end > old_init_size)
-			ret = __ntfs_extend_initialized_size(vi, pos, new_size);
+			ret = __ntfs_extend_initialized_size(vi, pos, new_size,
+					iocb->ki_flags & IOCB_DIRECT);
 		filemap_invalidate_unlock(vi->i_mapping);
 		if (ret < 0)
 			goto out;
 	} else if (NInoNonResident(ni) && !NInoCompressed(ni) &&
 		   end > old_init_size) {
-		ret = ntfs_extend_initialized_size(vi, pos, end);
+		ret = ntfs_extend_initialized_size(vi, pos, end,
+						   iocb->ki_flags & IOCB_DIRECT);
 		if (ret < 0)
 			goto out;
 	}
@@ -1422,7 +1424,7 @@ int ntfs_file_mmap_prepare(struct vm_area_desc *desc)
 			   from + desc->end - desc->start);
 
 		if (NTFS_I(inode)->initialized_size < to) {
-			err = ntfs_extend_initialized_size(inode, to, to);
+			err = ntfs_extend_initialized_size(inode, to, to, false);
 			if (err)
 				return err;
 		}
diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index 83c4303f850..4ab017dfdf6 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -2614,15 +2614,28 @@ int ntfs_show_options(struct seq_file *sf, struct dentry *root)
 	return 0;
 }
 
+static bool ntfs_offset_is_allocated(struct ntfs_inode *ni, loff_t offset)
+{
+	struct runlist_element *rl;
+	bool ret;
+
+	down_read(&ni->runlist.lock);
+	rl = __ntfs_attr_find_vcn_nolock(&ni->runlist,
+					 ntfs_bytes_to_cluster(ni->vol, offset));
+	ret = !IS_ERR(rl) && rl->lcn >= 0;
+	up_read(&ni->runlist.lock);
+	return ret;
+}
+
 /*
  * The caller must hold @vi's mapping invalidate lock.
  */
 int __ntfs_extend_initialized_size(struct inode *vi, const loff_t offset,
-				   const loff_t new_size)
+				   const loff_t new_size, const bool direct)
 {
 	struct ntfs_inode *ni = NTFS_I(vi);
 	struct ntfs_inode *mrec_ni = ntfs_base_inode(ni);
-	loff_t old_init_size, clear_size;
+	loff_t old_init_size, clear_size, zero_end;
 	unsigned long flags;
 	int err = 0;
 
@@ -2650,9 +2663,28 @@ int __ntfs_extend_initialized_size(struct inode *vi, const loff_t offset,
 		clear_size = max_t(loff_t, i_size_read(vi), new_size);
 		truncate_pagecache_range(vi, old_init_size, clear_size - 1);
 
-		if (old_init_size < offset) {
+		/*
+		 * Zero up to the write.  Then its clusters come below the new
+		 * size before it has written them.  Writeback zeroes those that
+		 * it allocates from now on, see ntfs_writeback_limit().  When
+		 * the cluster of the old size is allocated already, zero the
+		 * rest of it here, up to the end of the write.
+		 *
+		 * A write within the block of the old size leaves nothing to
+		 * zero.  For direct I/O, the zeroes would be written right
+		 * before the data.
+		 */
+		if (offset < new_size)
+			ntfs_set_uncopied(ni, offset, new_size);
+		zero_end = min(new_size, round_up(old_init_size,
+						  ni->vol->cluster_size));
+		if (zero_end <= offset || direct ||
+		    new_size <= round_up(old_init_size, i_blocksize(vi)) ||
+		    !ntfs_offset_is_allocated(ni, old_init_size))
+			zero_end = offset;
+		if (old_init_size < zero_end) {
 			err = iomap_zero_range(vi, old_init_size,
-					       offset - old_init_size,
+					       zero_end - old_init_size,
 					       NULL, ntfs_seek_iomap_next,
 					       &ntfs_iomap_folio_ops, NULL);
 			if (err)
@@ -2668,12 +2700,12 @@ int __ntfs_extend_initialized_size(struct inode *vi, const loff_t offset,
 }
 
 int ntfs_extend_initialized_size(struct inode *vi, const loff_t offset,
-				 const loff_t new_size)
+				 const loff_t new_size, const bool direct)
 {
 	int err;
 
 	filemap_invalidate_lock(vi->i_mapping);
-	err = __ntfs_extend_initialized_size(vi, offset, new_size);
+	err = __ntfs_extend_initialized_size(vi, offset, new_size, direct);
 	filemap_invalidate_unlock(vi->i_mapping);
 	return err;
 }
@@ -4207,7 +4239,7 @@ s64 ntfs_inode_attr_pwrite(struct inode *vi, s64 pos, s64 count, u8 *buf, bool s
 		 * invalidate lock.
 		 */
 		ret = __ntfs_extend_initialized_size(vi, pos + count,
-				pos + count);
+				pos + count, false);
 		modified |= ni->initialized_size != old_init_size;
 		if (!ret)
 			ret = ntfs_attr_fallocate(ni, pos, count, true);
diff --git a/fs/ntfs/inode.h b/fs/ntfs/inode.h
index 95e6f455e7a..fc89982c2f9 100644
--- a/fs/ntfs/inode.h
+++ b/fs/ntfs/inode.h
@@ -390,9 +390,9 @@ static inline void ntfs_commit_inode(struct inode *vi)
 
 int ntfs_inode_sync_filename(struct ntfs_inode *ni);
 int __ntfs_extend_initialized_size(struct inode *vi, const loff_t offset,
-				   const loff_t new_size);
+				   const loff_t new_size, const bool direct);
 int ntfs_extend_initialized_size(struct inode *vi, const loff_t offset,
-		const loff_t new_size);
+		const loff_t new_size, const bool direct);
 void ntfs_set_vfs_operations(struct inode *inode, mode_t mode, dev_t dev);
 struct folio *ntfs_get_locked_folio(struct address_space *mapping,
 		pgoff_t index, pgoff_t end_index, struct file_ra_state *ra);
diff --git a/fs/ntfs/iomap.c b/fs/ntfs/iomap.c
index d31ea7f8b94..dccda08fac9 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -192,7 +192,8 @@ static bool ntfs_iomap_valid(struct inode *inode, const struct iomap *iomap)
 	start = iomap->offset;
 	/*
 	 * Writeback may allocate the clusters this write has copied into
-	 * already; only those from the one the copy is in on matter.
+	 * already; only those from the one the copy is in on matter.  While
+	 * the gap before the write is zeroed, the copy is not in this mapping.
 	 */
 	read_lock_irqsave(&ni->size_lock, flags);
 	if (ni->uncopied_start < ni->uncopied_end &&
@@ -669,8 +670,13 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 			iomap->length = rl_length - vcn_ofs;
 		else
 			iomap->length = length;
-		/* before writeback can see the new delalloc clusters */
-		ntfs_set_uncopied(ni, offset, offset + iomap->length);
+		/*
+		 * Before writeback can see the new delalloc clusters.  The range
+		 * can end after this mapping: a later part of the write can
+		 * have a delalloc cluster that is dirty only in part.
+		 */
+		ntfs_set_uncopied(ni, offset, max_t(loff_t, ni->uncopied_end,
+						    offset + iomap->length));
 		up_write(&ni->runlist.lock);
 		mutex_unlock(&mrec_ni->mrec_lock);
 

-- 
2.56.1

