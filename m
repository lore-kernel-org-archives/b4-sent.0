From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:40:46 +0100
Subject: [PATCH v14 21/23] ntfs: zero delalloc clusters that a failure left
 partly filled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v14-21-bd44bfa84fa7@proton.me>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=14023;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=sQyuc9RxT98n8r2FRUSB0SRUneLpboxAkEY8C4TX9DY=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5X8VJH8n1G3pFeuaurxlaoTg9j0KXszdMUcW77rxM
 fzED+PXHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZiIey0jw9PoF3rnXF+c+ft+
 Xvu/Y/V/9dtlbvzy31t4dVZv/6aVBpEM//2efAnrWdmRwdRq8nxe0u0i+7yum3N8ls3PuiPKeUj
 Hgw8A
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writeback writes the dirty blocks of a delalloc cluster and relies
on all of its blocks being dirty: a write into a hole zeroes the parts
of the cluster that it does not cover. These cases leave a delalloc
cluster that is dirty only in part:

When writeback cannot allocate the cluster, for example with -ENOMEM,
iomap leaves the folio clean.

When a write cannot zero the edges of a new cluster larger than a page,
some of its folios are zeroed and others are not.

When a short write cannot zero the rest of the cluster its copy stopped
in, only the first blocks of the cluster are dirty.

When the source page of a copy goes away after it was faulted in,
__iomap_write_end() sets the dirty tag of an uptodate folio although
nothing was copied into it. At the start of a cluster larger than
a page, that dirty folio can keep the cluster delalloc while its other
folios are clean.

When a store through a mapping raises initialized_size, the cluster
of the old size can be delalloc with nothing dirty past that size.

When the memory failure code removes a dirty folio, the other folios
of its cluster stay dirty.

Later writes find a delalloc run there, not a hole, so they do not zero
around the bytes they write. Writeback then allocates the cluster and
writes the dirty blocks only. The other blocks show what the cluster
held before, such as data of deleted files. After a failed writeback,
one 512-byte write is enough on a volume with 512-byte sectors and 4 KiB
clusters.

Remember in the inode up to where a delalloc cluster can be incomplete,
and let writeback zero every cluster that it allocates below that.
A flag for the whole file would make all later writes go to the disk
twice, because a cluster that writeback could not allocate stays
delalloc. The limit is reset when a write adds a delalloc cluster and
no other one is left, because then none can be incomplete.

tests/delalloc_error_rewrite.sh and tests/delalloc_writeback_error.sh
in linux-ntfs [1] cover the failed writeback.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: b041ca562526 ("ntfs: update iomap and address space operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/aops.c   | 10 +++++++-
 fs/ntfs/attrib.c |  9 +++++++-
 fs/ntfs/inode.c  |  1 +
 fs/ntfs/inode.h  |  3 +++
 fs/ntfs/iomap.c  | 69 +++++++++++++++++++++++++++++++++++++++++++++++++-------
 fs/ntfs/iomap.h  |  1 +
 6 files changed, 83 insertions(+), 10 deletions(-)

diff --git a/fs/ntfs/aops.c b/fs/ntfs/aops.c
index d0d1a8402bc..733c6f44a84 100644
--- a/fs/ntfs/aops.c
+++ b/fs/ntfs/aops.c
@@ -364,6 +364,14 @@ struct folio *ntfs_read_metadata_folio(struct address_space *mapping,
 	return folio;
 }
 
+/* A delalloc cluster loses a dirty folio here, but not its other ones. */
+static int ntfs_error_remove_folio(struct address_space *mapping,
+				   struct folio *folio)
+{
+	ntfs_set_partial(NTFS_I(mapping->host), folio_next_pos(folio));
+	return generic_error_remove_folio(mapping, folio);
+}
+
 const struct address_space_operations ntfs_aops = {
 	.read_folio		= ntfs_read_folio,
 	.readahead		= ntfs_readahead,
@@ -372,7 +380,7 @@ const struct address_space_operations ntfs_aops = {
 	.bmap			= ntfs_bmap,
 	.migrate_folio		= filemap_migrate_folio,
 	.is_partially_uptodate	= iomap_is_partially_uptodate,
-	.error_remove_folio	= generic_error_remove_folio,
+	.error_remove_folio	= ntfs_error_remove_folio,
 	.release_folio		= iomap_release_folio,
 	.invalidate_folio	= iomap_invalidate_folio,
 	.swap_activate          = ntfs_swap_activate,
diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index e7d45ef4033..91e9960e48e 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -4554,7 +4554,8 @@ static struct runlist_element *ntfs_rl_run_to_hole(struct runlist *runlist,
  * Turn the LCN_DELALLOC parts of [@start_vcn, @start_vcn + @len) back into
  * holes and give back their reservation, when no dirty folio covers them and
  * writeback would never allocate them.  They are holes on disk, so the mapping
- * pairs need no update.
+ * pairs need no update.  Writeback zeroes the clusters of a run that cannot be
+ * dropped.
  *
  * The caller holds the mrec_lock of the base inode and the runlist lock for
  * writing.
@@ -4588,6 +4589,7 @@ void ntfs_attr_punch_delalloc(struct ntfs_inode *ni, s64 start_vcn, s64 len)
 				ntfs_error(ni->vol->sb,
 					   "Failed to drop delalloc run at vcn 0x%llx: %ld",
 					   vcn, PTR_ERR(new_rl));
+				ntfs_set_partial(ni, ntfs_cluster_to_bytes(ni->vol, end_vcn));
 				break;
 			}
 			kvfree(punch_rl);
@@ -6110,6 +6112,7 @@ int ntfs_non_resident_attr_insert_range(struct ntfs_inode *ni, s64 start_vcn, s6
 	struct ntfs_inode *base_ni = ntfs_base_inode(ni);
 	struct ntfs_volume *vol = ni->vol;
 	struct ntfs_attr_search_ctx *ctx;
+	unsigned long flags;
 	int ret;
 
 	if (ni->type != AT_DATA)
@@ -6125,6 +6128,10 @@ int ntfs_non_resident_attr_insert_range(struct ntfs_inode *ni, s64 start_vcn, s6
 		up_write(&ni->runlist.lock);
 		return ret;
 	}
+	write_lock_irqsave(&ni->size_lock, flags);
+	if (ni->partial_end > ntfs_cluster_to_bytes(vol, start_vcn))
+		ni->partial_end += ntfs_cluster_to_bytes(vol, len);
+	write_unlock_irqrestore(&ni->size_lock, flags);
 
 	ni->allocated_size += ntfs_cluster_to_bytes(vol, len);
 	ni->data_size += ntfs_cluster_to_bytes(vol, len);
diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index 4ab017dfdf6..d0c64b22c0f 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -560,6 +560,7 @@ void __ntfs_init_inode(struct super_block *sb, struct ntfs_inode *ni)
 	ni->alloc_seq = 0;
 	ni->uncopied_start = 0;
 	ni->uncopied_end = 0;
+	ni->partial_end = 0;
 }
 
 /*
diff --git a/fs/ntfs/inode.h b/fs/ntfs/inode.h
index fc89982c2f9..718c936261d 100644
--- a/fs/ntfs/inode.h
+++ b/fs/ntfs/inode.h
@@ -100,6 +100,8 @@ enum ntfs_inode_mutex_lock_class {
  *   progress has not written yet, see ntfs_writeback_limit().  Guarded by
  *   @size_lock.
  * @uncopied_end: end of that range; none when not above @uncopied_start.
+ * @partial_end: a delalloc cluster below this offset may be dirty in part, see
+ *   ntfs_set_partial().  Guarded by @size_lock.
  * @target: symlink buffer.
  * @linuxflags: Linux-specific file attributes loaded from the $LINUXFLAGS EA.
  */
@@ -153,6 +155,7 @@ struct ntfs_inode {
 	unsigned int alloc_seq;
 	loff_t uncopied_start;
 	loff_t uncopied_end;
+	loff_t partial_end;
 	__le32 reparse_tag;
 	__le32 reparse_flags;
 	char *target;
diff --git a/fs/ntfs/iomap.c b/fs/ntfs/iomap.c
index 1aa7db32630..31f8a681790 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -30,16 +30,32 @@ void ntfs_set_uncopied(struct ntfs_inode *ni, loff_t start, loff_t end)
 	write_unlock_irqrestore(&ni->size_lock, flags);
 }
 
+/*
+ * A delalloc cluster up to the one before @end may be dirty only in part, after
+ * a failure or a store through a mapping past initialized_size.
+ */
+void ntfs_set_partial(struct ntfs_inode *ni, loff_t end)
+{
+	unsigned long flags;
+
+	end = round_up(end, ni->vol->cluster_size);
+	write_lock_irqsave(&ni->size_lock, flags);
+	ni->partial_end = max(ni->partial_end, end);
+	write_unlock_irqrestore(&ni->size_lock, flags);
+}
+
 /*
  * Return where a writeback mapping from @offset may end, at most @end.
  *
  * A delalloc cluster is dirty as a whole up to initialized_size, so writeback
- * can allocate a run of them at once and write what is dirty.  The exception
- * is a cluster that the write in progress has not copied into yet: readers that
- * do not take the inode lock (page faults, splice()) would find its old
- * contents.  Stop before those.  iomap dirties a folio before ->put_folio()
- * moves uncopied_start, so writeback can also start in one of them.  Map that
- * one alone then, and set @zero, to zero it on disk before the runlist shows it.
+ * can allocate a run of them at once and write what is dirty.  There are two
+ * exceptions, where readers that do not take the inode lock (page faults,
+ * splice()) would find the old contents of the new clusters.  Set @zero for
+ * them, to zero the clusters on disk before the runlist shows them:
+ *  - The write in progress has not copied into its clusters yet.  Stop before
+ *    them.  iomap dirties a folio before ->put_folio() moves uncopied_start, so
+ *    writeback can also start in one of them: map that one alone.
+ *  - The cluster may be dirty only in part, see ntfs_set_partial().
  *
  * The caller holds the runlist lock for writing.
  */
@@ -61,6 +77,10 @@ static loff_t ntfs_writeback_limit(struct ntfs_inode *ni, loff_t offset,
 			*zero = true;
 		}
 	}
+	if (offset < ni->partial_end) {
+		end = min(end, ni->partial_end);
+		*zero = true;
+	}
 	read_unlock_irqrestore(&ni->size_lock, flags);
 	return end;
 }
@@ -501,8 +521,8 @@ static int ntfs_zero_range(struct inode *inode, loff_t offset, loff_t length)
  * That can still fail part way (ENOMEM).  When it fails below
  * initialized_size, drop the folios it zeroed, so that the cluster is not
  * left zeroed in part.  They hold nothing but zeroes of the former hole.
- * If writeback has allocated the cluster since, it found a folio there that
- * was not dirty and zeroed the cluster on disk, so nothing is lost either.
+ * If writeback has allocated the cluster since, it zeroed the cluster on disk
+ * (ntfs_writeback_limit()), so nothing is lost either.
  * Past initialized_size nothing has to be dropped: whoever raises that size
  * zeroes up to it.
  */
@@ -550,6 +570,7 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 	struct runlist_element *rl, *rlc;
 	bool is_retry = false;
 	int err = 0, map_err = 0;
+	unsigned long flags;
 	s64 vcn, lcn;
 	s64 max_clu_count =
 		ntfs_bytes_to_cluster(vol, round_up(length, vol->cluster_size));
@@ -663,6 +684,12 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 
 			ni->runlist.rl = rl;
 			ni->runlist.count = new_rl_count;
+			/* No delalloc cluster is left that could be partial. */
+			if (!ni->i_dealloc_clusters) {
+				write_lock_irqsave(&ni->size_lock, flags);
+				ni->partial_end = 0;
+				write_unlock_irqrestore(&ni->size_lock, flags);
+			}
 			ni->i_dealloc_clusters += max_clu_count;
 		}
 		iomap->validity_cookie = ntfs_alloc_cookie(ni);
@@ -703,6 +730,10 @@ static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_
 							    max_clu_count - 1);
 
 			if (err) {
+				/* It is zeroed folio by folio. */
+				if (vol->cluster_size > PAGE_SIZE)
+					ntfs_set_partial(ni, offset +
+							 iomap->length);
 				/* Nothing will be copied. */
 				__ntfs_write_delalloc_release(inode, offset,
 							      iomap->length, 0,
@@ -800,6 +831,13 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 			ntfs_iomap_flags & (NTFS_IOMAP_FLAGS_WRITEBACK |
 					    NTFS_IOMAP_FLAGS_DIO) && !dio_append,
 			zero_new);
+	/*
+	 * iomap leaves the folio clean, while the cluster stays delalloc: a
+	 * later write to one block of it does not bring the others back.
+	 */
+	if (err && ntfs_iomap_flags & NTFS_IOMAP_FLAGS_WRITEBACK)
+		ntfs_set_partial(ni, round_up(offset + 1,
+				mapping_max_folio_size(inode->i_mapping)));
 	up_write(&ni->runlist.lock);
 	mutex_unlock(&mrec_ni->mrec_lock);
 	if (err)
@@ -831,6 +869,9 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 
 	if (ntfs_iomap_flags & NTFS_IOMAP_FLAGS_MKWRITE &&
 	    iomap->offset + iomap->length > ni->initialized_size) {
+		/* The cluster of the old size may be delalloc and not full. */
+		if (ni->initialized_size & vol->cluster_size_mask)
+			ntfs_set_partial(ni, ni->initialized_size);
 		err = ntfs_attr_set_initialized_size(ni,
 				iomap->offset + iomap->length);
 	}
@@ -1111,6 +1152,7 @@ static void ntfs_write_delalloc_release(struct inode *inode, loff_t pos,
 					unsigned int flags, struct iomap *iomap)
 {
 	struct ntfs_volume *vol = NTFS_I(inode)->vol;
+	loff_t stop = pos + written;
 
 	filemap_invalidate_lock(inode->i_mapping);
 	/*
@@ -1132,12 +1174,23 @@ static void ntfs_write_delalloc_release(struct inode *inode, loff_t pos,
 				   "Failed to zero [%lld, %lld) of inode 0x%llx after a short write: %d",
 				   start, end, NTFS_I(inode)->mft_no, err);
 			NVolSetErrors(vol);
+			ntfs_set_partial(NTFS_I(inode), start);
 			/* the write returns the bytes copied; let fsync() see it */
 			mapping_set_error(inode->i_mapping, err);
 		}
 	}
 	__ntfs_write_delalloc_release(inode, pos, length, written, flags,
 				      iomap);
+	/*
+	 * A copy that stopped before the first byte of a cluster can still
+	 * have dirtied the folio there: iomap does so when the source page
+	 * went away after it was faulted in.  The cluster then stays delalloc
+	 * with only that folio dirty.
+	 */
+	if (vol->cluster_size > PAGE_SIZE &&
+	    !(stop & vol->cluster_size_mask) &&
+	    ntfs_pos_is_delalloc(inode, stop))
+		ntfs_set_partial(NTFS_I(inode), stop + 1);
 	filemap_invalidate_unlock(inode->i_mapping);
 }
 
diff --git a/fs/ntfs/iomap.h b/fs/ntfs/iomap.h
index 58712db26da..7f7400da63d 100644
--- a/fs/ntfs/iomap.h
+++ b/fs/ntfs/iomap.h
@@ -19,6 +19,7 @@ DECLARE_IOMAP_ITER_NEXT(ntfs_dio_iomap_next);
 extern const struct iomap_writeback_ops ntfs_writeback_ops;
 extern const struct iomap_write_ops ntfs_iomap_folio_ops;
 void ntfs_set_uncopied(struct ntfs_inode *ni, loff_t start, loff_t end);
+void ntfs_set_partial(struct ntfs_inode *ni, loff_t end);
 ssize_t ntfs_file_buffered_write(struct kiocb *iocb, struct iov_iter *from);
 extern int ntfs_dio_zero_range(struct inode *inode, loff_t offset, loff_t length);
 int ntfs_zero_range_unkillable(struct inode *inode, loff_t pos, loff_t len);

-- 
2.56.1

