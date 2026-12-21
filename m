From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 08:03:27 +0100
Subject: [PATCH v11 10/20] ntfs: zero the rest of a new cluster after a
 short buffered write
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-ntfs-delalloc-fixes-v11-10-b474fb252ff4@proton.me>
References: <20261221-b4-ntfs-delalloc-fixes-v11-0-b474fb252ff4@proton.me>
In-Reply-To: <20261221-b4-ntfs-delalloc-fixes-v11-0-b474fb252ff4@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=13406;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=WLdLWpG5s3U6RIGK93TDHNVV9TfW3FHVdTo+neFiXdA=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN8+Zc9SsW8uo333rqlvvsRMkx7ciLjxumTedYonhD9
 sbkORHBHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZiIjT0jQ79jXfdenm5R3/IV
 d5WtHOecsEtzflO8ZMvcrS8ZriYmsDEynOOt1P/2TnARQ1OdF1Ngmomxpf11scLgOOn6Eu7riwR
 4AA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_write_simple_iomap_begin_non_resident() turns the holes a buffered
write covers into LCN_DELALLOC runs, and zeroes in the page cache only
the parts of the first and last cluster that the write will not cover.
When the copy from user space stops inside a cluster (the source buffer
runs into an unmapped page, or a fatal signal), only the bytes copied
are dirty. Writeback allocates the whole cluster and writes the dirty
blocks, and the rest of the cluster keeps what the reused clusters held
before. Below initialized_size, for example a write into a hole
of a sparse file, reads return that old data.

Reproducer: fill a file, fsync, truncate it to 0 and back up, write the
last byte, then pwrite() 2.5 clusters at a cluster boundary from
a buffer whose readable part ends 5096 bytes in. The write returns 5096,
and after fsync and drop_caches the rest of the second cluster (4 KiB
clusters) or of the first (64 KiB clusters) reads back the old file
contents.

Mark the mappings that ->iomap_begin() made out of a hole, and
on a short copy make writeback write the rest of the cluster the copy
stopped in, before the unused delalloc clusters after it are punched
out. This runs under the invalidate lock. While the cluster is still
delalloc, only the write and its zeroing of the cluster's edges have put
data there (a write fault would have allocated it), so zero the rest
of the cluster. iomap_zero_range() dirties exactly the blocks it zeroes.
Once a write fault or writeback has allocated the cluster during
the copy, an mmap write's data may be on the disk only, and zeroing
would overwrite it. Then mark the blocks of the range in folios
in the page cache dirty as they are, with iomap_dirty_folio_range(), and
leave the rest to writeback and write faults, which have to zero
a partly written cluster on the disk before they map it. Either way
the other blocks of those folios stay clean, so the punch still releases
the clusters the write did not reach. When the writer has a fatal signal
pending, iomap_zero_range() refuses to run in its context (-EINTR),
so the zeroing goes through ntfs_zero_range_unkillable(), which
the short write fix added to file.c for the same case and which zeroes
from a worker then. It is no longer static, and it now checks with
lockdep that its caller holds the invalidate lock, as both callers do.

If the zeroing after a short copy fails, the write still returns
the bytes it copied, so the error is also recorded in the mapping with
mapping_set_error(), and a later fsync() reports it.

The zeroing of the edges of a new cluster in ->iomap_begin() can stop
part way as well, on a fatal signal or when a folio cannot be allocated.
Its error path keeps every cluster with a dirty folio, so the cluster
stays delalloc with only its first folios zeroed. A later write into
the cluster maps it as delalloc, not as a hole, and zeroes nothing,
so after writeback the unzeroed blocks outside that write read back old
data. Zero the edges with ntfs_zero_range_unkillable() as well. When
the zeroing of a cluster still fails below initialized_size, drop
the folios it zeroed there before the delalloc clusters are punched out,
so that the whole cluster is a hole again. Other clusters keep
their folios: writeback may have allocated them by then, and their dirty
folios may be the only copy of the zeroes.

Fixes: b041ca562526 ("ntfs: update iomap and address space operations")
Cc: stable@vger.kernel.org
Suggested-by: Hyunchul Lee <hyc.lee@gmail.com>
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/file.c  |   5 +-
 fs/ntfs/iomap.c | 169 +++++++++++++++++++++++++++++++++++++++++++++-----------
 fs/ntfs/iomap.h |   1 +
 3 files changed, 140 insertions(+), 35 deletions(-)

diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index 49bf3886221..5a430d681b8 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -925,12 +925,13 @@ static void ntfs_zero_workfn(struct work_struct *work)
  * still be zeroed: zero from a worker then, which has no signal to see.  The
  * caller holds the invalidate lock, which keeps page faults out meanwhile.
  */
-static int ntfs_zero_range_unkillable(struct inode *inode, loff_t pos,
-				      loff_t len)
+int ntfs_zero_range_unkillable(struct inode *inode, loff_t pos, loff_t len)
 {
 	struct ntfs_zero_work zw = { .inode = inode, .pos = pos, .len = len };
 	int err;
 
+	lockdep_assert_held_write(&inode->i_mapping->invalidate_lock);
+
 	if (!fatal_signal_pending(current)) {
 		err = iomap_zero_range(inode, pos, len, NULL,
 				       ntfs_seek_iomap_next,
diff --git a/fs/ntfs/iomap.c b/fs/ntfs/iomap.c
index ed4c08faeb6..105898dfc66 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -12,6 +12,9 @@
 #include "ntfs.h"
 #include "iomap.h"
 
+/* iomap->flags: ->iomap_begin() turned a hole into this delalloc mapping */
+#define NTFS_IOMAP_F_WAS_HOLE		IOMAP_F_PRIVATE
+
 static void ntfs_iomap_put_folio_non_resident(struct inode *inode, loff_t pos,
 					      unsigned int len, struct folio *folio)
 {
@@ -330,15 +333,53 @@ int ntfs_dio_zero_range(struct inode *inode, loff_t offset, loff_t length)
  * zeroed first are dirty), so the zeroing must not depend on the mapping
  * staying delalloc: iomap_zero_range() zeroes delalloc and mapped ranges
  * alike.  The caller holds the invalidate lock, which keeps page faults
- * from putting data into the cluster meanwhile.
+ * from putting data into the cluster meanwhile.  A fatal signal must not
+ * stop the zeroing part way: the cluster would stay delalloc with only its
+ * first folios zeroed, and a later write into it would not zero the rest.
  */
 static int ntfs_zero_range(struct inode *inode, loff_t offset, loff_t length)
 {
-	lockdep_assert_held_write(&inode->i_mapping->invalidate_lock);
+	return ntfs_zero_range_unkillable(inode, offset, length);
+}
 
-	return iomap_zero_range(inode, offset, length, NULL,
-				ntfs_seek_iomap_next, &ntfs_iomap_folio_ops,
-				NULL);
+/*
+ * Zero cluster @vcn of a new delalloc run with ntfs_zero_range(), up to the
+ * end of the file.
+ *
+ * That can still fail part way (ENOMEM).  When it fails below
+ * initialized_size, drop the folios it zeroed, so that the cluster is not
+ * left zeroed in part.  They hold nothing but zeroes of the former hole.
+ * If writeback has allocated the cluster since, it found a folio there that
+ * was not dirty and zeroed the cluster on disk, so nothing is lost either.
+ * Past initialized_size nothing has to be dropped: whoever raises that size
+ * zeroes up to it.
+ */
+static int ntfs_zero_new_cluster(struct inode *inode, s64 vcn)
+{
+	struct ntfs_inode *ni = NTFS_I(inode);
+	u32 cs = ni->vol->cluster_size;
+	loff_t start = ntfs_cluster_to_bytes(ni->vol, vcn);
+	loff_t end = min_t(loff_t, start + cs, i_size_read(inode));
+	loff_t init;
+	int err;
+
+	if (end <= start)
+		return 0;
+	init = clamp_t(loff_t, round_up(ni->initialized_size, PAGE_SIZE),
+		       start, end);
+	if (init > start) {
+		err = ntfs_zero_range(inode, start, init - start);
+		if (err) {
+			/* one folio is zeroed whole or not at all */
+			if (cs > PAGE_SIZE)
+				truncate_pagecache_range(inode, start,
+							 start + cs - 1);
+			return err;
+		}
+	}
+	if (end > init)
+		return ntfs_zero_range(inode, init, end - init);
+	return 0;
 }
 
 static void __ntfs_write_delalloc_release(struct inode *inode, loff_t pos,
@@ -491,40 +532,19 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 			 * then are its delalloc clusters new: ->iomap_end()
 			 * punches out what such a write did not copy.
 			 */
-			iomap->flags |= IOMAP_F_NEW;
+			iomap->flags |= IOMAP_F_NEW | NTFS_IOMAP_F_WAS_HOLE;
 
 			if (vcn_ofs || ((vol->cluster_size > iomap->length) &&
-					end < ni->initialized_size)) {
-				loff_t z_start, z_end;
-
-				z_start = vcn << vol->cluster_size_bits;
-				z_end = min_t(loff_t, z_start + vol->cluster_size,
-					      i_size_read(inode));
-				if (z_end > z_start)
-					err = ntfs_zero_range(inode,
-							      z_start,
-							      z_end - z_start);
-			}
+					end < ni->initialized_size))
+				err = ntfs_zero_new_cluster(inode, vcn);
 			if (!err && max_clu_count > 1 &&
 			    (iomap->length & vol->cluster_size_mask &&
-			     end < ni->initialized_size)) {
-				loff_t z_start, z_end;
-
-				z_start = (vcn + max_clu_count - 1) <<
-					vol->cluster_size_bits;
-				z_end = min_t(loff_t, z_start + vol->cluster_size,
-					      i_size_read(inode));
-				if (z_end > z_start)
-					err = ntfs_zero_range(inode,
-							      z_start,
-							      z_end - z_start);
-			}
+			     end < ni->initialized_size))
+				err = ntfs_zero_new_cluster(inode, vcn +
+							    max_clu_count - 1);
 
 			if (err) {
-				/*
-				 * Nothing will be copied: drop the delalloc
-				 * clusters that no zeroed folio covers.
-				 */
+				/* Nothing will be copied. */
 				__ntfs_write_delalloc_release(inode, offset,
 							      iomap->length, 0,
 							      IOMAP_WRITE,
@@ -850,11 +870,94 @@ static void __ntfs_write_delalloc_release(struct inode *inode, loff_t pos,
 				     ntfs_write_delalloc_punch);
 }
 
+/* True if the cluster at byte @pos is still a delalloc run. */
+static bool ntfs_pos_is_delalloc(struct inode *inode, loff_t pos)
+{
+	struct ntfs_inode *ni = NTFS_I(inode);
+	s64 vcn = ntfs_bytes_to_cluster(ni->vol, pos);
+	struct runlist_element *rl;
+	s64 lcn;
+
+	down_read(&ni->runlist.lock);
+	rl = __ntfs_attr_find_vcn_nolock(&ni->runlist, vcn);
+	lcn = IS_ERR(rl) ? LCN_EINVAL : ntfs_rl_vcn_to_lcn(rl, vcn);
+	up_read(&ni->runlist.lock);
+	return lcn == LCN_DELALLOC;
+}
+
+/*
+ * Make writeback write all of [start, end), the rest of a cluster that was a
+ * hole and that a short buffered write filled only in part.  While the
+ * cluster is still delalloc, nothing but the write and its zeroing of the
+ * cluster's edges has put data there (a write fault would have allocated
+ * it), so zero the range: iomap_zero_range() dirties just the blocks it
+ * zeroes.  Once a write fault or writeback has allocated the cluster, what
+ * an mmap write put there since may be on the disk only, and zeroing would
+ * overwrite it: then the blocks of the range in folios in the page cache are
+ * marked dirty as they are.  Either way the other clean blocks of a folio
+ * stay clean: they may be holes, or delalloc clusters the write did not
+ * reach, which the caller punches out.  The caller holds the invalidate lock.
+ */
+static int ntfs_dirty_cluster_tail(struct inode *inode, loff_t start,
+				   loff_t end)
+{
+	struct folio *folio;
+	loff_t next;
+
+	lockdep_assert_held_write(&inode->i_mapping->invalidate_lock);
+	/* [start, end) is part of a single cluster */
+	if (ntfs_pos_is_delalloc(inode, start))
+		return ntfs_zero_range_unkillable(inode, start, end - start);
+
+	for (; start < end; start = next) {
+		folio = filemap_lock_folio(inode->i_mapping,
+					   start >> PAGE_SHIFT);
+		if (IS_ERR(folio)) {
+			next = min_t(u64, round_up((u64)start + 1, PAGE_SIZE),
+				     end);
+			continue;
+		}
+		next = min_t(u64, folio_pos(folio) + folio_size(folio), end);
+		if (folio_test_uptodate(folio))
+			iomap_dirty_folio_range(folio,
+						offset_in_folio(folio, start),
+						next - start);
+		folio_unlock(folio);
+		folio_put(folio);
+	}
+	return 0;
+}
+
 static void ntfs_write_delalloc_release(struct inode *inode, loff_t pos,
 					loff_t length, ssize_t written,
 					unsigned int flags, struct iomap *iomap)
 {
+	struct ntfs_volume *vol = NTFS_I(inode)->vol;
+
 	filemap_invalidate_lock(inode->i_mapping);
+	/*
+	 * A copy that stopped inside a cluster which was a hole leaves the
+	 * rest of that cluster neither written nor zeroed, but writeback
+	 * allocates the whole cluster and writes only the dirty blocks, so
+	 * the old contents of the cluster would show through.
+	 */
+	if (written && iomap->flags & NTFS_IOMAP_F_WAS_HOLE) {
+		loff_t start = pos + written;
+		loff_t end = min_t(loff_t, round_up(start, vol->cluster_size),
+				   i_size_read(inode));
+		int err = 0;
+
+		if (end > start)
+			err = ntfs_dirty_cluster_tail(inode, start, end);
+		if (err) {
+			ntfs_error(vol->sb,
+				   "Failed to zero [%lld, %lld) of inode 0x%llx after a short write: %d",
+				   start, end, NTFS_I(inode)->mft_no, err);
+			NVolSetErrors(vol);
+			/* the write returns the bytes copied; let fsync() see it */
+			mapping_set_error(inode->i_mapping, err);
+		}
+	}
 	__ntfs_write_delalloc_release(inode, pos, length, written, flags,
 				      iomap);
 	filemap_invalidate_unlock(inode->i_mapping);
diff --git a/fs/ntfs/iomap.h b/fs/ntfs/iomap.h
index 726bd3e5f0f..12721eda51b 100644
--- a/fs/ntfs/iomap.h
+++ b/fs/ntfs/iomap.h
@@ -20,4 +20,5 @@ extern const struct iomap_writeback_ops ntfs_writeback_ops;
 extern const struct iomap_write_ops ntfs_iomap_folio_ops;
 ssize_t ntfs_file_buffered_write(struct kiocb *iocb, struct iov_iter *from);
 extern int ntfs_dio_zero_range(struct inode *inode, loff_t offset, loff_t length);
+int ntfs_zero_range_unkillable(struct inode *inode, loff_t pos, loff_t len);
 #endif /* _LINUX_NTFS_IOMAP_H */

-- 
2.56.1

