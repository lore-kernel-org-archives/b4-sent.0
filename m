From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:26:05 +0100
Subject: [PATCH v13 16/22] ntfs: write through the page cache when direct
 I/O hits a hole
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v13-16-6c1c5ef47a43@proton.me>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=14678;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=oSOoy/sIFAot22gtQxSVgi9AQvlsxOiuVrn0uwEU8Pc=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNwxP/pN39p+X/Vau4pj+zZU+o/xLBzod3q66eOsqV0
 1R5KFSwo5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABOZtYbhn0LE/elGP3cWzTGb
 Kd5U0zZ5fc4exX0JS9sndLQF5hU6TWb4p5X37K3Trfhrpj2JhRMnzUzPs18fs+X7xoPXFUMm+Pz
 S5wEA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A direct I/O write into a hole allocates the clusters
in ntfs_write_da_iomap_begin_non_resident(): ntfs_attr_map_cluster()
puts the new cluster numbers into the runlist, and the data reaches them
only when the bios complete. Buffered reads that do not take the inode
lock (page faults, splice()), and any read once an asynchronous write
has dropped it, map the new clusters in that window and read what they
held before, data of deleted files. The partial clusters at the start
and the end of the write are zeroed on disk only after the runlist shows
them, which opens the same window for the parts the write does
not cover; a reader can leave the old data in the page cache there.
initialized_size covers the write before it is issued, so appending
writes are affected as well.

Reproducer: fill the free space of a volume with a marker pattern and
delete it, create a sparse file, and fill its holes with O_DIRECT writes
while other processes read the clusters being written through new
mappings and splice() after dropping the page cache. The marker shows
up within the first two writes, with 4 KiB and with 64 KiB clusters.

NTFS has no unwritten extents to hide the clusters until the data
is there, so do what ext2 and gfs2 do: ->iomap_begin() returns -ENOTBLK
for a hole instead of allocating, and ntfs_dio_write_iter() writes
the rest of the request through the page cache with delayed allocation.
That fallback was not reached before, and it had two bugs: it wrote back
the wrong range, and when the buffered write failed it lost the bytes
direct I/O had written. Return what both parts wrote, and write back
and drop the whole edge clusters, which the buffered write zeroed
in the page cache where it does not cover them. The fallback clears
IOCB_DIRECT for the buffered write; set it again afterwards, so that
the rollback of a failed write still writes back what it zeroes
for direct reads.
A NOWAIT write checks its whole range before the first mapping and gets
-EAGAIN when the range has a hole, since -ENOTBLK would make iomap wait
for the bios it has already submitted. Overwrites of allocated clusters
stay direct.

A direct write that starts at or past the end of the file also stays
direct, since the sizes can hide its clusters: raise initialized_size
and i_size in ->end_io(), after the data is on disk, instead of before
the write. This also covers clusters that were allocated before.

Direct I/O also still allocates the clusters of a delalloc run whose
folios are gone (writeback failed to allocate it). Zero them on disk
before the runlist shows them, like a write fault does, instead
of zeroing only the partial clusters at the edges after they are mapped.

Fixes: b041ca562526 ("ntfs: update iomap and address space operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c |   3 +-
 fs/ntfs/file.c   | 115 +++++++++++++++++++++++++++++++++++++++++++++----------
 fs/ntfs/iomap.c  |  91 +++++++++++++++++++++++++++++++------------
 3 files changed, 162 insertions(+), 47 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 92a66dabe24..2e41707373c 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -5513,6 +5513,7 @@ int __ntfs_attr_truncate_vfs(struct ntfs_inode *ni, const s64 newsize,
 	return err;
 }
 
+/* The caller updates i_size. */
 int ntfs_attr_expand_locked(struct ntfs_inode *ni, const s64 newsize,
 			    const s64 prealloc_size,
 			   struct ntfs_inode *locked_ni)
@@ -5553,8 +5554,6 @@ int ntfs_attr_expand_locked(struct ntfs_inode *ni, const s64 newsize,
 		err = ntfs_resident_attr_resize(ni, newsize, prealloc_size,
 						NVolDisableSparse(ni->vol) ?
 						HOLES_NO : HOLES_OK);
-	if (!err)
-		i_size_write(VFS_I(ni), newsize);
 	ntfs_debug("Return status %d\n", err);
 	return err;
 }
diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index 5a430d681b8..198ae9b5d7e 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -775,6 +775,26 @@ static int ntfs_file_write_dio_end_io(struct kiocb *iocb, ssize_t size,
 		return error;
 
 	if (size) {
+		struct ntfs_inode *ni = NTFS_I(inode);
+		loff_t end = iocb->ki_pos + size;
+
+		/*
+		 * A direct append raises the sizes only now that its data is
+		 * on disk, see ntfs_file_write_iter().  It waits for its I/O,
+		 * so this is not a completion interrupt.
+		 */
+		if (end > ni->initialized_size) {
+			struct ntfs_inode *mrec_ni = ntfs_base_inode(ni);
+			int err;
+
+			lockdep_assert_held_write(&inode->i_rwsem);
+			mutex_lock(&mrec_ni->mrec_lock);
+			err = ntfs_attr_set_initialized_size(ni, end);
+			mutex_unlock(&mrec_ni->mrec_lock);
+			if (err)
+				return err;
+		}
+
 		if (i_size_read(inode) < iocb->ki_pos + size) {
 			i_size_write(inode, iocb->ki_pos + size);
 			if (ntfs_inode_is_named_stream(NTFS_I(inode)))
@@ -792,6 +812,29 @@ static const struct iomap_dio_ops ntfs_write_dio_ops = {
 	.end_io			= ntfs_file_write_dio_end_io,
 };
 
+/*
+ * The rest of a direct append is written through the page cache: raise the
+ * sizes that ntfs_file_write_iter() left for ->end_io() before the copy, as it
+ * does for a buffered write.
+ */
+static int ntfs_dio_append_to_buffered(struct kiocb *iocb,
+				       struct iov_iter *from)
+{
+	struct inode *vi = file_inode(iocb->ki_filp);
+	loff_t end = iocb->ki_pos + iov_iter_count(from);
+	int err;
+
+	if (i_size_read(vi) >= end)
+		return 0;
+
+	filemap_invalidate_lock(vi->i_mapping);
+	err = __ntfs_extend_initialized_size(vi, iocb->ki_pos, end);
+	if (!err)
+		i_size_write(vi, end);
+	filemap_invalidate_unlock(vi->i_mapping);
+	return err;
+}
+
 static ssize_t ntfs_dio_write_iter(struct kiocb *iocb, struct iov_iter *from,
 				   unsigned int dio_flags)
 {
@@ -805,9 +848,11 @@ static ssize_t ntfs_dio_write_iter(struct kiocb *iocb, struct iov_iter *from,
 		goto out;
 
 	if (iov_iter_count(from)) {
-		loff_t offset, end;
+		struct address_space *mapping = iocb->ki_filp->f_mapping;
+		u32 cs = NTFS_I(file_inode(iocb->ki_filp))->vol->cluster_size;
+		loff_t pos = iocb->ki_pos;
 		ssize_t written;
-		int ret2;
+		int err;
 
 		if (iocb->ki_flags & IOCB_NOWAIT) {
 			if (!ret)
@@ -815,7 +860,6 @@ static ssize_t ntfs_dio_write_iter(struct kiocb *iocb, struct iov_iter *from,
 			goto out;
 		}
 
-		offset = iocb->ki_pos;
 		iocb->ki_flags &= ~IOCB_DIRECT;
 
 		/*
@@ -824,23 +868,39 @@ static ssize_t ntfs_dio_write_iter(struct kiocb *iocb, struct iov_iter *from,
 		 */
 		inode_dio_wait(file_inode(iocb->ki_filp));
 
-		written = ntfs_file_buffered_write(iocb, from);
-		if (written < 0) {
-			ret = written;
-			goto out;
-		}
-
-		ret += written;
-		end = iocb->ki_pos + written - 1;
-		ret2 = filemap_write_and_wait_range(iocb->ki_filp->f_mapping,
-				offset, end);
-		if (ret2) {
-			ret = ret2;
-			goto out;
+		written = ntfs_dio_append_to_buffered(iocb, from);
+		if (!written)
+			written = ntfs_file_buffered_write(iocb, from);
+		/*
+		 * Write the data back and drop it from the page cache, as
+		 * direct_write_fallback() does, but with the whole edge
+		 * clusters: the write zeroed the parts of them that it does
+		 * not cover.
+		 */
+		if (written > 0) {
+			loff_t start = round_down(pos, cs);
+			loff_t end = round_up(iocb->ki_pos, cs) - 1;
+
+			err = filemap_write_and_wait_range(mapping, start, end);
+			if (err) {
+				iocb->ki_pos -= written;
+				written = err;
+			} else {
+				invalidate_mapping_pages(mapping,
+							 start >> PAGE_SHIFT,
+							 end >> PAGE_SHIFT);
+			}
 		}
-		invalidate_mapping_pages(iocb->ki_filp->f_mapping,
-					 offset >> PAGE_SHIFT,
-					 end >> PAGE_SHIFT);
+		/* What direct I/O wrote counts even when the rest failed. */
+		if (written >= 0)
+			ret += written;
+		else if (!ret)
+			ret = written;
+		/*
+		 * The caller's rollback writes back what it zeroes only for
+		 * direct I/O, which a direct read would otherwise miss.
+		 */
+		iocb->ki_flags |= IOCB_DIRECT;
 	}
 
 out:
@@ -1200,12 +1260,27 @@ ssize_t ntfs_file_write_iter(struct kiocb *iocb, struct iov_iter *from)
 	 * whose source may be a mapping of this file.
 	 */
 	if (end > old_data_size) {
+		bool dio_append;
+
 		filemap_invalidate_lock(vi->i_mapping);
 		ntfs_pagecache_zero_eof(vi, end);
 		ret = ntfs_expand_for_write(ni, end);
+		/*
+		 * Nobody can read or fault in what a direct append writes until
+		 * both sizes cover it, so it can allocate its clusters without
+		 * zeroing them.  Raise the sizes only to its start, so that the
+		 * gap it leaves is zeroed and written back, and leave the rest
+		 * to ->end_io() after the I/O.
+		 */
+		dio_append = iocb->ki_flags & IOCB_DIRECT &&
+			     NInoNonResident(ni) && !NInoCompressed(ni) &&
+			     pos >= old_data_size;
+		if (!ret)
+			i_size_write(vi, dio_append ? pos : end);
 		if (!ret && NInoNonResident(ni) && !NInoCompressed(ni) &&
 		    end > old_init_size)
-			ret = __ntfs_extend_initialized_size(vi, pos, end);
+			ret = __ntfs_extend_initialized_size(vi, pos,
+						dio_append ? pos : end);
 		filemap_invalidate_unlock(vi->i_mapping);
 		if (ret < 0)
 			goto out;
diff --git a/fs/ntfs/iomap.c b/fs/ntfs/iomap.c
index adbc593f4cc..04aec497964 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -742,6 +742,27 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 /* Zero the clusters ->iomap_begin() allocates before mapping them. */
 #define	NTFS_IOMAP_FLAGS_ZERO_NEW	BIT(5)
 
+/*
+ * Return true if clusters [vcn, end) of @ni are all allocated, false if a
+ * hole, a delalloc run or a part of the runlist that is not mapped lies in
+ * the range.
+ */
+static bool ntfs_range_is_allocated(struct ntfs_inode *ni, s64 vcn, s64 end)
+{
+	struct runlist_element *rl;
+
+	lockdep_assert_held(&ni->runlist.lock);
+	rl = __ntfs_attr_find_vcn_nolock(&ni->runlist, vcn);
+	if (IS_ERR(rl))
+		return false;
+	for (; vcn < end; rl++) {
+		if (!rl->length || rl->lcn < 0)
+			return false;
+		vcn = rl->vcn + rl->length;
+	}
+	return true;
+}
+
 static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 		loff_t offset, loff_t length, unsigned int flags,
 		struct iomap *iomap, int ntfs_iomap_flags)
@@ -751,8 +772,8 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 			ntfs_base_inode(ni) : ni;
 	struct ntfs_volume *vol = ni->vol;
 	loff_t vcn_ofs, rl_length;
-	s64 vcn, start_lcn, lcn_count;
-	bool balloc = false, update_mp, zero_new;
+	s64 vcn, end_vcn, start_lcn, lcn_count;
+	bool balloc = false, update_mp, zero_new, dio_append = false;
 	int err;
 	s64 max_clu_count =
 		ntfs_bytes_to_cluster(vol, round_up(length, vol->cluster_size));
@@ -770,7 +791,36 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 	zero_new = (ntfs_iomap_flags & NTFS_IOMAP_FLAGS_MKWRITE &&
 		    (offset | length) & vol->cluster_size_mask) ||
 		   ntfs_iomap_flags & NTFS_IOMAP_FLAGS_ZERO_NEW;
+	/*
+	 * Direct I/O does not fill holes: the new clusters would be in the
+	 * runlist, readable by buffered reads, page faults and splice(),
+	 * before the data reaches them.  ntfs_dio_write_iter() writes the
+	 * rest of the request through the page cache instead.  It can still
+	 * allocate a delalloc run whose folios are gone (writeback failed to
+	 * allocate it), so zero what it allocates before the runlist shows it.
+	 * A direct append allocates its clusters: they are past the end of the
+	 * file for readers until ->end_io() raises the sizes.
+	 */
+	if (ntfs_iomap_flags & NTFS_IOMAP_FLAGS_DIO) {
+		dio_append = round_down(offset, vol->cluster_size) >=
+			     i_size_read(inode);
+		zero_new = !dio_append;
+	}
 	down_write(&ni->runlist.lock);
+	/*
+	 * iomap submits the bios of each mapping before it asks for the next,
+	 * so a NOWAIT write that met a hole after the first mapping would
+	 * return -EAGAIN with that part written, and one that met a delalloc
+	 * run would block to allocate it.  Check the whole range first.
+	 */
+	end_vcn = ntfs_bytes_to_cluster(vol, round_up(offset + length,
+						      vol->cluster_size));
+	if (ntfs_iomap_flags & NTFS_IOMAP_FLAGS_DIO && flags & IOMAP_NOWAIT &&
+	    !ntfs_range_is_allocated(ni, vcn, end_vcn)) {
+		up_write(&ni->runlist.lock);
+		mutex_unlock(&mrec_ni->mrec_lock);
+		return -EAGAIN;
+	}
 	/*
 	 * ntfs_writeback_range() checked the uncopied range under an earlier
 	 * hold of this lock.  A write may have started since and made clusters
@@ -785,11 +835,24 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 	}
 	err = ntfs_attr_map_cluster(ni, vcn, &start_lcn, &lcn_count,
 			max_clu_count, &balloc, update_mp,
-			ntfs_iomap_flags & NTFS_IOMAP_FLAGS_WRITEBACK, zero_new);
+			ntfs_iomap_flags & (NTFS_IOMAP_FLAGS_WRITEBACK |
+					    NTFS_IOMAP_FLAGS_DIO) && !dio_append,
+			zero_new);
 	up_write(&ni->runlist.lock);
 	mutex_unlock(&mrec_ni->mrec_lock);
 	if (err)
 		return err;
+	/*
+	 * ntfs_dio_write_iter() falls back to a buffered write, but not for
+	 * an unaligned one, which iomap refuses for allocated clusters too.
+	 * A NOWAIT write does not get here, the check above found the hole.
+	 */
+	if (ntfs_iomap_flags & NTFS_IOMAP_FLAGS_DIO && start_lcn == LCN_HOLE) {
+		if ((offset | length) &
+		    (bdev_logical_block_size(inode->i_sb->s_bdev) - 1))
+			return -EINVAL;
+		return -ENOTBLK;
+	}
 
 	iomap->bdev = inode->i_sb->s_bdev;
 	iomap->offset = offset;
@@ -809,28 +872,6 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 
 	iomap->addr = ntfs_cluster_to_bytes(vol, start_lcn) + vcn_ofs;
 
-	if (balloc == true) {
-		if (flags & IOMAP_DIRECT) {
-			loff_t end = offset + length;
-
-			if (vcn_ofs || ((vol->cluster_size > iomap->length) &&
-					end < ni->initialized_size))
-				err = ntfs_dio_zero_range(inode,
-							  start_lcn <<
-							  vol->cluster_size_bits,
-							  vol->cluster_size);
-			if (!err && lcn_count > 1 &&
-			    (iomap->length & vol->cluster_size_mask &&
-			     end < ni->initialized_size))
-				err = ntfs_dio_zero_range(inode,
-							  (start_lcn + lcn_count - 1) <<
-							  vol->cluster_size_bits,
-							  vol->cluster_size);
-		}
-		if (err < 0)
-			return err;
-	}
-
 	if (ntfs_iomap_flags & NTFS_IOMAP_FLAGS_MKWRITE &&
 	    iomap->offset + iomap->length > ni->initialized_size) {
 		err = ntfs_attr_set_initialized_size(ni,

-- 
2.56.1

