From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 22:49:28 +0100
Subject: [PATCH v9 5/5] btrfs: finish a failed truncate before its extents
 are used again
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-btrfs-truncate-qgroup-v9-5-24654387af75@proton.me>
References: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
In-Reply-To: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=20614;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=RlTcQlHpAItlGOARTnWfaKetR1H6ldkV1Tw3sa7sWE8=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyzs08aZgmzFjyx2/vz3+1orr3JfI7bIv+80M+O6N7wk
 I/v/U2njlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAEzkvDUjw/VN7tO+5diV/eAS
 SbvA6BkuaDKD4XScaIaq5V3DCMn6B4wMr2oCDxeW9pev2lfrdqksd1fPLJ2Dhq1hRVrM19IM46L
 YAQ==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate lowers i_size first and drops the extents after
that. An ordered extent that completes in between sets disk_i_size
to the new i_size. If the truncate then fails, for example because
of a failed allocation, the file has the new size with file extent items
past it. When it grows again, the old data shows up, or "btrfs check"
reports "nbytes wrong".

If no ordered extent completed, btrfs_setsize() goes back to the old
size. But the page cache past the new size is gone, and the rest
of the last block was zeroed. The file then has zeroes or older data
in place of what was written to it.

Keep the new i_size when a truncate fails, as ext4 does, and set
a runtime flag. Drop the extents that are left before the file grows,
in an fsync, and when a writer closes the file, unless the filesystem
is frozen then. A truncate without a file open for writing tries again
at once. If a write error made the first try fail and the second one
works, the truncate returns 0, and fsync() returns the error. Update
the times and clear the setuid and setgid bits also when the truncate
fails, since the size has changed.

Until the extents are gone, the size on disk goes down only as far
as they were dropped, and is never above the old size. So a crash,
a snapshot or an eviction brings back the old size, or a part
of it if some extents were dropped, with the data that is on disk.
As long as finishing the truncate fails, everything that grows the file
fails too, and so do fsync(), synchronous writes, fallocate(), cloning
into the file and enabling verity. The inode is not logged, and send
fails instead of reading the file through the page cache.

One older problem stays. While the size on disk is still below the new
one, as for a new file, writeback that is still running can set the new
size before the extents are dropped. A crash or a snapshot at that
moment leaves extents past EOF, also when the truncate works.

Found with fault injection. A 64 KiB file, truncated to 20000 bytes with
a failed allocation and extended to 64 KiB, showed old data after
a remount.

Fixes: 7f4f6e0a3f6d ("Btrfs: only update disk_i_size as we remove extents")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/btrfs_inode.h |  7 ++++
 fs/btrfs/file-item.c   | 59 ++++++++++++++++++++++++---------
 fs/btrfs/file-item.h   |  1 +
 fs/btrfs/file.c        | 50 ++++++++++++++++++++++++++--
 fs/btrfs/inode.c       | 88 ++++++++++++++++++++++++++++++++++++++------------
 fs/btrfs/reflink.c     |  4 +++
 fs/btrfs/send.c        |  6 ++++
 fs/btrfs/tree-log.c    |  8 ++++-
 fs/btrfs/verity.c      |  5 +++
 9 files changed, 189 insertions(+), 39 deletions(-)

diff --git a/fs/btrfs/btrfs_inode.h b/fs/btrfs/btrfs_inode.h
index 289d29a2591..25a8ac264ce 100644
--- a/fs/btrfs/btrfs_inode.h
+++ b/fs/btrfs/btrfs_inode.h
@@ -109,6 +109,12 @@ enum {
 	 * set after acquiring it must retry with the exclusive lock.
 	 */
 	BTRFS_INODE_REFLINK_SRC,
+	/*
+	 * A truncate has lowered i_size but not dropped all extents past it yet.
+	 * If it failed, this stays set until btrfs_finish_truncate() drops them.
+	 * Changed with the inode locked.
+	 */
+	BTRFS_INODE_TRUNCATE_PENDING,
 	/*
 	 * Indicate this is a directory that points to a subvolume for which
 	 * there is no root reference item. That's a case like the following:
@@ -596,6 +602,7 @@ int btrfs_update_inode_fallback(struct btrfs_trans_handle *trans,
 int btrfs_orphan_add(struct btrfs_trans_handle *trans, struct btrfs_inode *inode);
 int btrfs_orphan_cleanup(struct btrfs_root *root);
 int btrfs_cont_expand(struct btrfs_inode *inode, loff_t oldsize, loff_t size);
+int btrfs_finish_truncate(struct btrfs_inode *inode);
 void btrfs_add_delayed_iput(struct btrfs_inode *inode);
 void btrfs_run_delayed_iputs(struct btrfs_fs_info *fs_info);
 int btrfs_wait_on_delayed_iputs(struct btrfs_fs_info *fs_info);
diff --git a/fs/btrfs/file-item.c b/fs/btrfs/file-item.c
index 10980648273..eda408ab5e9 100644
--- a/fs/btrfs/file-item.c
+++ b/fs/btrfs/file-item.c
@@ -26,6 +26,28 @@
 #define MAX_CSUM_ITEMS(r, size) (min_t(u32, __MAX_CSUM_ITEMS(r, size), \
 				       PAGE_SIZE))
 
+/* Set disk_i_size to @i_size, or to where the first gap in the extents is. */
+static void set_safe_disk_i_size(struct btrfs_inode *inode, u64 i_size)
+{
+	u64 start, end;
+	bool found;
+
+	lockdep_assert_held(&inode->lock);
+
+	if (!inode->file_extent_tree) {
+		inode->disk_i_size = i_size;
+		return;
+	}
+
+	found = btrfs_find_contiguous_extent_bit(inode->file_extent_tree, 0, &start,
+						 &end, EXTENT_DIRTY);
+	if (found && start == 0)
+		i_size = min(i_size, end + 1);
+	else
+		i_size = 0;
+	inode->disk_i_size = i_size;
+}
+
 /*
  * Set inode's size according to filesystem options.
  *
@@ -40,29 +62,34 @@
  * from the 0 offset of the file.  Otherwise we could end up adjust i_size up
  * to an extent that has a gap in between.
  *
- * Finally new_i_size should only be set in the case of truncate where we're not
- * ready to use i_size_read() as the limiter yet.
+ * Finally new_i_size should only be set where i_size_read() can't be the limiter.
+ * A truncate uses btrfs_inode_truncate_disk_i_size().
  */
 void btrfs_inode_safe_disk_i_size_write(struct btrfs_inode *inode, u64 new_i_size)
 {
-	u64 start, end, i_size;
-	bool found;
+	u64 i_size;
 
 	spin_lock(&inode->lock);
 	i_size = new_i_size ?: i_size_read(&inode->vfs_inode);
-	if (!inode->file_extent_tree) {
-		inode->disk_i_size = i_size;
-		goto out_unlock;
-	}
+	/*
+	 * Only btrfs_truncate() lowers it then, as it drops the extents. A write
+	 * that completes meanwhile must not.
+	 */
+	if (new_i_size || i_size >= inode->disk_i_size ||
+	    !test_bit(BTRFS_INODE_TRUNCATE_PENDING, &inode->runtime_flags))
+		set_safe_disk_i_size(inode, i_size);
+	spin_unlock(&inode->lock);
+}
 
-	found = btrfs_find_contiguous_extent_bit(inode->file_extent_tree, 0, &start,
-						 &end, EXTENT_DIRTY);
-	if (found && start == 0)
-		i_size = min(i_size, end + 1);
-	else
-		i_size = 0;
-	inode->disk_i_size = i_size;
-out_unlock:
+/*
+ * The same for btrfs_truncate(), which has dropped the extents past @i_size.
+ * If there are more to drop, that can be the start of a preallocated extent past
+ * @old_size, the i_size before the truncate. The file never had such a size.
+ */
+void btrfs_inode_truncate_disk_i_size(struct btrfs_inode *inode, u64 i_size, u64 old_size)
+{
+	spin_lock(&inode->lock);
+	set_safe_disk_i_size(inode, min(i_size, max(old_size, inode->disk_i_size)));
 	spin_unlock(&inode->lock);
 }
 
diff --git a/fs/btrfs/file-item.h b/fs/btrfs/file-item.h
index 60a0eb17b3f..9c7a56fbf91 100644
--- a/fs/btrfs/file-item.h
+++ b/fs/btrfs/file-item.h
@@ -82,6 +82,7 @@ int btrfs_inode_clear_file_extent_range(struct btrfs_inode *inode, u64 start,
 					u64 len);
 int btrfs_inode_set_file_extent_range(struct btrfs_inode *inode, u64 start, u64 len);
 void btrfs_inode_safe_disk_i_size_write(struct btrfs_inode *inode, u64 new_i_size);
+void btrfs_inode_truncate_disk_i_size(struct btrfs_inode *inode, u64 i_size, u64 old_size);
 u64 btrfs_file_extent_end(const struct btrfs_path *path);
 
 #endif
diff --git a/fs/btrfs/file.c b/fs/btrfs/file.c
index 7166f2e4a3c..05be44bc977 100644
--- a/fs/btrfs/file.c
+++ b/fs/btrfs/file.c
@@ -1061,6 +1061,16 @@ int btrfs_write_check(struct kiocb *iocb, size_t count)
 	    !(BTRFS_I(inode)->flags & (BTRFS_INODE_NODATACOW | BTRFS_INODE_PREALLOC)))
 		return -EAGAIN;
 
+	if (pos + count > i_size_read(inode)) {
+		if ((iocb->ki_flags & IOCB_NOWAIT) &&
+		    test_bit(BTRFS_INODE_TRUNCATE_PENDING,
+			     &BTRFS_I(inode)->runtime_flags))
+			return -EAGAIN;
+		ret = btrfs_finish_truncate(BTRFS_I(inode));
+		if (ret)
+			return ret;
+	}
+
 	ret = file_remove_privs(file);
 	if (ret)
 		return ret;
@@ -1476,6 +1486,27 @@ int btrfs_release_file(struct inode *inode, struct file *filp)
 		filp->private_data = NULL;
 	}
 
+	/*
+	 * Do not leave this to the eviction of the inode, which can happen in
+	 * memory reclaim and must not start a transaction there. Skip it on
+	 * a frozen filesystem, or the close hangs until the thaw.
+	 */
+	if ((filp->f_mode & FMODE_WRITE) &&
+	    test_bit(BTRFS_INODE_TRUNCATE_PENDING, &BTRFS_I(inode)->runtime_flags) &&
+	    sb_start_write_trylock(inode->i_sb)) {
+		int ret;
+
+		btrfs_inode_lock(BTRFS_I(inode), 0);
+		ret = btrfs_finish_truncate(BTRFS_I(inode));
+		btrfs_inode_unlock(BTRFS_I(inode), 0);
+		sb_end_write(inode->i_sb);
+		if (ret)
+			btrfs_warn_rl(inode_to_fs_info(inode),
+				      "root %llu ino %llu: failed truncate not finished: %d",
+				      btrfs_root_id(BTRFS_I(inode)->root),
+				      btrfs_ino(BTRFS_I(inode)), ret);
+	}
+
 	/*
 	 * Set by setattr when we are about to truncate a file from a non-zero
 	 * size to a zero size.  This tries to flush down new bytes that may
@@ -1584,7 +1615,7 @@ int btrfs_sync_file(struct file *file, loff_t start, loff_t end, int datasync)
 	struct btrfs_fs_info *fs_info = root->fs_info;
 	struct btrfs_trans_handle *trans;
 	struct btrfs_log_ctx ctx;
-	int ret = 0, err;
+	int ret = 0, err, truncate_err = 0;
 	u64 len;
 	bool full_sync;
 	bool skip_ilock = false;
@@ -1626,6 +1657,12 @@ int btrfs_sync_file(struct file *file, loff_t start, loff_t end, int datasync)
 	else
 		btrfs_inode_lock(inode, BTRFS_ILOCK_MMAP);
 
+	/*
+	 * If this fails, the size on disk can still be the one before the
+	 * truncate. Sync the data anyway, and return the error at the end.
+	 */
+	truncate_err = btrfs_finish_truncate(inode);
+
 	/*
 	 * Before we acquired the inode's lock and the mmap lock, someone may
 	 * have dirtied more pages in the target range. We need to make sure
@@ -1843,7 +1880,7 @@ int btrfs_sync_file(struct file *file, loff_t start, loff_t end, int datasync)
 	 */
 	err = file_check_and_advance_wb_err(file);
 	if (!ret)
-		ret = err;
+		ret = err ?: truncate_err;
 	trace_btrfs_sync_file_exit(file, ret);
 
 	return ret;
@@ -2710,6 +2747,10 @@ static int btrfs_punch_hole(struct file *file, loff_t offset, loff_t len)
 
 	btrfs_inode_lock(BTRFS_I(inode), BTRFS_ILOCK_MMAP);
 
+	ret = btrfs_finish_truncate(BTRFS_I(inode));
+	if (ret)
+		goto out_only_mutex;
+
 	ret = btrfs_wait_ordered_range(BTRFS_I(inode), offset, len);
 	if (ret)
 		goto out_only_mutex;
@@ -3191,6 +3232,10 @@ static long btrfs_fallocate(struct file *file, int mode,
 
 	btrfs_inode_lock(BTRFS_I(inode), BTRFS_ILOCK_MMAP);
 
+	ret = btrfs_finish_truncate(BTRFS_I(inode));
+	if (ret)
+		goto out;
+
 	if (!(mode & FALLOC_FL_KEEP_SIZE) && offset + len > inode->i_size) {
 		ret = inode_newsize_ok(inode, offset + len);
 		if (ret)
@@ -3613,6 +3658,7 @@ static loff_t find_desired_extent(struct file *file, loff_t offset, int whence)
 	 */
 	if (whence == SEEK_HOLE &&
 	    !(inode->flags & BTRFS_INODE_PREALLOC) &&
+	    !test_bit(BTRFS_INODE_TRUNCATE_PENDING, &inode->runtime_flags) &&
 	    inode_get_bytes(&inode->vfs_inode) == i_size)
 		return i_size;
 
diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index 24d58c27f4b..415b2f02ecc 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -116,7 +116,7 @@ static const struct file_operations btrfs_dir_file_operations;
 static struct kmem_cache *btrfs_inode_cachep;
 
 static int btrfs_setsize(struct inode *inode, struct iattr *attr);
-static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback);
+static int btrfs_truncate(struct btrfs_inode *inode, u64 old_size, bool skip_writeback);
 
 static noinline int run_delalloc_cow(struct btrfs_inode *inode,
 				     struct folio *locked_folio, u64 start,
@@ -5410,6 +5410,10 @@ static int btrfs_setsize(struct inode *inode, struct iattr *attr)
 	}
 
 	if (newsize > oldsize) {
+		ret = btrfs_finish_truncate(BTRFS_I(inode));
+		if (ret)
+			return ret;
+
 		/*
 		 * Don't do an expanding truncate while snapshotting is ongoing.
 		 * This is to ensure the snapshot captures a fully consistent
@@ -5456,25 +5460,38 @@ static int btrfs_setsize(struct inode *inode, struct iattr *attr)
 			set_bit(BTRFS_INODE_FLUSH_ON_CLOSE,
 				&BTRFS_I(inode)->runtime_flags);
 
+		/*
+		 * Under the lock, so that btrfs_inode_safe_disk_i_size_write()
+		 * can't see the new i_size without the flag.
+		 */
+		if (newsize < oldsize) {
+			spin_lock(&BTRFS_I(inode)->lock);
+			set_bit(BTRFS_INODE_TRUNCATE_PENDING,
+				&BTRFS_I(inode)->runtime_flags);
+			spin_unlock(&BTRFS_I(inode)->lock);
+		}
+
 		truncate_setsize(inode, newsize);
 
 		inode_dio_wait(inode);
 
-		ret = btrfs_truncate(BTRFS_I(inode), newsize == oldsize);
-		if (ret && inode->i_nlink) {
-			int ret2;
+		/*
+		 * If this fails, i_size stays at the new size. The page cache
+		 * past it is gone, and it can have been newer than the extents,
+		 * so the old size can't be restored.
+		 */
+		ret = btrfs_truncate(BTRFS_I(inode), oldsize, newsize == oldsize &&
+				     !test_bit(BTRFS_INODE_TRUNCATE_PENDING,
+					       &BTRFS_I(inode)->runtime_flags));
 
-			/*
-			 * Truncate failed, so fix up the in-memory size. We
-			 * adjusted disk_i_size down as we removed extents, so
-			 * wait for disk_i_size to be stable and then update the
-			 * in-memory size to match.
-			 */
-			ret2 = btrfs_wait_ordered_range(BTRFS_I(inode), 0, (u64)-1);
-			if (ret2)
-				return ret2;
-			i_size_write(inode, BTRFS_I(inode)->disk_i_size);
-		}
+		/*
+		 * Without a file open for writing there may be no close to finish
+		 * it. Most failures do not last, so try again now.
+		 */
+		if (ret &&
+		    !((mask & ATTR_FILE) && (attr->ia_file->f_mode & FMODE_WRITE)) &&
+		    test_bit(BTRFS_INODE_TRUNCATE_PENDING, &BTRFS_I(inode)->runtime_flags))
+			ret = btrfs_finish_truncate(BTRFS_I(inode));
 	}
 
 	return ret;
@@ -5487,6 +5504,7 @@ static int btrfs_setattr(const struct mnt_idmap *idmap, struct dentry *dentry,
 	struct btrfs_root *root = BTRFS_I(inode)->root;
 	umode_t old_mode = inode->i_mode;
 	bool update_acl = attr->ia_valid & ATTR_MODE;
+	loff_t old_size = i_size_read(inode);
 	bool truncated = false;
 	int ret;
 
@@ -5499,8 +5517,14 @@ static int btrfs_setattr(const struct mnt_idmap *idmap, struct dentry *dentry,
 
 	if (S_ISREG(inode->i_mode) && (attr->ia_valid & ATTR_SIZE)) {
 		ret = btrfs_setsize(inode, attr);
-		if (ret)
+		if (ret) {
+			/* Finishing the truncate will write the inode. */
+			if (i_size_read(inode) < old_size) {
+				setattr_copy(idmap, inode, attr);
+				inode_inc_iversion(inode);
+			}
 			return ret;
+		}
 		truncated = true;
 	}
 
@@ -7896,7 +7920,7 @@ static void btrfs_invalidate_folio(struct folio *folio, size_t offset,
 	clear_folio_extent_mapped(folio);
 }
 
-static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
+static int btrfs_truncate(struct btrfs_inode *inode, u64 old_size, bool skip_writeback)
 {
 	struct btrfs_truncate_control control = {
 		.inode = inode,
@@ -7986,6 +8010,7 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 
 	while (1) {
 		struct extent_state *cached_state = NULL;
+		const u64 extents_found = control.extents_found;
 
 		btrfs_lock_extent(&inode->io_tree, lock_start, (u64)-1, &cached_state);
 		/*
@@ -7998,7 +8023,10 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 		ret = btrfs_truncate_inode_items(trans, root, &control);
 
 		inode_sub_bytes(&inode->vfs_inode, control.sub_bytes);
-		btrfs_inode_safe_disk_i_size_write(inode, control.last_size);
+		/* If nothing was dropped before an error, last_size is the new size. */
+		if (ret >= 0 || control.extents_found > extents_found)
+			btrfs_inode_truncate_disk_i_size(inode, control.last_size,
+							 old_size);
 
 		btrfs_unlock_extent(&inode->io_tree, lock_start, (u64)-1, &cached_state);
 
@@ -8039,7 +8067,7 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 	 * be cut in place.
 	 */
 	if (ret == BTRFS_NEED_TRUNCATE_BLOCK) {
-		btrfs_inode_safe_disk_i_size_write(inode, control.new_size);
+		btrfs_inode_truncate_disk_i_size(inode, control.new_size, old_size);
 		rewrite_block = true;
 		ret = 0;
 	}
@@ -8086,9 +8114,28 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 	if (control.extents_found > 0)
 		btrfs_set_inode_full_sync(inode);
 
+	if (!ret)
+		clear_bit(BTRFS_INODE_TRUNCATE_PENDING, &inode->runtime_flags);
+
 	return ret;
 }
 
+/*
+ * Drop the extents that a failed truncate left past i_size, if there are any.
+ * Call this with the inode locked before the file grows, or their data shows up
+ * again, and before the inode is logged.
+ */
+int btrfs_finish_truncate(struct btrfs_inode *inode)
+{
+	if (!test_bit(BTRFS_INODE_TRUNCATE_PENDING, &inode->runtime_flags))
+		return 0;
+
+	if (sb_rdonly(inode->vfs_inode.i_sb) || btrfs_root_readonly(inode->root))
+		return -EROFS;
+
+	return btrfs_truncate(inode, i_size_read(&inode->vfs_inode), false);
+}
+
 struct inode *btrfs_new_subvol_inode(const struct mnt_idmap *idmap,
 				     struct inode *dir)
 {
@@ -10140,9 +10187,10 @@ ssize_t btrfs_do_encoded_write(struct kiocb *iocb, struct iov_iter *from,
 	if (ret)
 		goto out_qgroup_free_data;
 
-	/* Try an inline extent first. */
+	/* Try an inline extent first, unless a failed truncate has left others. */
 	if (encoded->unencoded_len == encoded->len &&
 	    encoded->unencoded_offset == 0 &&
+	    !test_bit(BTRFS_INODE_TRUNCATE_PENDING, &inode->runtime_flags) &&
 	    can_cow_file_range_inline(inode, start, encoded->len, orig_count)) {
 		ret = __cow_file_range_inline(inode, encoded->len,
 					      orig_count, compression,
diff --git a/fs/btrfs/reflink.c b/fs/btrfs/reflink.c
index cca489f5bdd..eb554ba4225 100644
--- a/fs/btrfs/reflink.c
+++ b/fs/btrfs/reflink.c
@@ -895,6 +895,10 @@ static int btrfs_remap_file_range_prep(struct file *file_in, loff_t pos_in,
 			return -EROFS;
 
 		ASSERT(inode_in->vfs_inode.i_sb == inode_out->vfs_inode.i_sb);
+
+		ret = btrfs_finish_truncate(inode_out);
+		if (ret)
+			return ret;
 	}
 
 	/* Can only reflink encrypted files if both files are encrypted. */
diff --git a/fs/btrfs/send.c b/fs/btrfs/send.c
index 768d135c2f8..97349c527f2 100644
--- a/fs/btrfs/send.c
+++ b/fs/btrfs/send.c
@@ -5643,6 +5643,12 @@ static int send_extent_data(struct send_ctx *sctx, struct btrfs_path *path,
 		if (IS_ERR(btrfs_inode))
 			return PTR_ERR(btrfs_inode);
 
+		/* It reads as zeroes past i_size, unlike the extents on disk. */
+		if (test_bit(BTRFS_INODE_TRUNCATE_PENDING, &btrfs_inode->runtime_flags)) {
+			iput(&btrfs_inode->vfs_inode);
+			return -EBUSY;
+		}
+
 		sctx->cur_inode = &btrfs_inode->vfs_inode;
 		memset(&sctx->ra, 0, sizeof(struct file_ra_state));
 		file_ra_state_init(&sctx->ra, sctx->cur_inode->i_mapping);
diff --git a/fs/btrfs/tree-log.c b/fs/btrfs/tree-log.c
index 5841ed53802..c1f73deeea0 100644
--- a/fs/btrfs/tree-log.c
+++ b/fs/btrfs/tree-log.c
@@ -6965,7 +6965,7 @@ static int btrfs_log_inode(struct btrfs_trans_handle *trans,
 			   enum btrfs_log_mode log_mode,
 			   struct btrfs_log_ctx *ctx)
 {
-	struct btrfs_path *path;
+	struct btrfs_path *path = NULL;
 	struct btrfs_path *dst_path = NULL;
 	struct btrfs_key min_key;
 	struct btrfs_key max_key;
@@ -6984,6 +6984,12 @@ static int btrfs_log_inode(struct btrfs_trans_handle *trans,
 
 	trace_btrfs_log_inode_enter(trans, inode, ctx, log_mode);
 
+	/* A log replay would leave the extents past the new i_size. */
+	if (test_bit(BTRFS_INODE_TRUNCATE_PENDING, &inode->runtime_flags)) {
+		ret = BTRFS_LOG_FORCE_COMMIT;
+		goto out;
+	}
+
 	path = btrfs_alloc_path();
 	if (!path) {
 		ret = -ENOMEM;
diff --git a/fs/btrfs/verity.c b/fs/btrfs/verity.c
index 36e74b71334..46e093a79d0 100644
--- a/fs/btrfs/verity.c
+++ b/fs/btrfs/verity.c
@@ -611,6 +611,11 @@ static int btrfs_begin_enable_verity(struct file *filp)
 	if (test_bit(BTRFS_INODE_VERITY_IN_PROGRESS, &inode->runtime_flags))
 		return -EBUSY;
 
+	/* The descriptor gets i_size, so the size on disk must be the same. */
+	ret = btrfs_finish_truncate(inode);
+	if (ret)
+		return ret;
+
 	/*
 	 * This should almost never do anything, but theoretically, it's
 	 * possible that we failed to enable verity on a file, then were

-- 
2.98.0

