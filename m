From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:25:46 +0100
Subject: [PATCH v8 1/6] btrfs: keep the size when truncating a compressed
 inline extent fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-btrfs-truncate-qgroup-v8-1-a7a07963701b@proton.me>
References: <20261222-btrfs-truncate-qgroup-v8-0-a7a07963701b@proton.me>
In-Reply-To: <20261222-btrfs-truncate-qgroup-v8-0-a7a07963701b@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=9560;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=0LNJHJ9kp0/9r0fvfDdlS4OXOnl4MyC1X85ESqNX+8o=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNw523FjC0slx9e+6sD+OdyS0LpyrfkVuk8/JSwpcJT
 6Ozru6O7ShlYRDjYpAVU2Tp+H8jxCfk26dlcVp9MHNYmUCGMHBxCsBEbs1h+F/9L5+HN3BxddTT
 U2/LJuZaT+RbYCt1SDl9RfZazZ2HRWsYGe4ctgv9E6l2h3mWjsHu3T/ijDlX9/gqqC7++/5kDtd
 Nbg4A
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate cannot shrink a compressed inline extent in place,
so btrfs_truncate() sets disk_i_size to the new size and then calls
btrfs_truncate_block(). If that fails, for example with -EDQUOT,
the truncate returns an error, but the file has the new size and
the inline extent still holds the old data past it. A read through mmap
of the last page returns that data.

Make btrfs_truncate_inode_items() tell when it deleted nothing, and keep
disk_i_size then. If it did delete extents, use the offset of the last
one, but at most the old size. Otherwise a deleted extent that
was preallocated past EOF makes the file larger when the truncate fails.

truncate_setsize() has already zeroed the page cache past the new size.
When the truncate fails, drop the page cache from the folio at the new
size on, because reads would return the zeroes and a later write would
store them. Hold i_mmap_lock from before the writeback, so that no write
through mmap is lost with the page cache. Hold the invalidate lock until
the size is restored, so that no folio is read in and zeroed again
before that. Do all this for a file without links too, which can still be
in use, and get a link later if it was opened with O_TMPFILE.

truncate_setsize() drops dirty data past the new size before
the truncate can fail. If it did, keep the new size, as before, since
the old data on disk would come back in place of the dirty data. Before
dropping the folio at the new size, also wait for one that a page pin
dirtied after writeback, which writeback leaves to the fixup worker.

In a subvolume 16 KiB below its qgroup limit, with the truncate
transactions allowed to use the global reserve, truncating a 3000-byte
file to 1000 bytes failed but left a size of 1000. With this change
the file keeps its size and its data.

Fixes: ddfae63cc8e0 ("btrfs: move btrfs_truncate_block out of trans handle")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/free-space-cache.c |  2 +-
 fs/btrfs/inode-item.c       |  7 +++--
 fs/btrfs/inode-item.h       |  6 +++-
 fs/btrfs/inode.c            | 74 ++++++++++++++++++++++++++++++++++++++++-----
 4 files changed, 77 insertions(+), 12 deletions(-)

diff --git a/fs/btrfs/free-space-cache.c b/fs/btrfs/free-space-cache.c
index a569566f117..67e2648ea8a 100644
--- a/fs/btrfs/free-space-cache.c
+++ b/fs/btrfs/free-space-cache.c
@@ -239,7 +239,7 @@ int btrfs_truncate_free_space_cache(struct btrfs_trans_handle *trans,
 	ret = btrfs_truncate_inode_items(trans, root, &control);
 
 	inode_sub_bytes(&inode->vfs_inode, control.sub_bytes);
-	btrfs_inode_safe_disk_i_size_write(inode, control.last_size);
+	btrfs_inode_safe_disk_i_size_write(inode, 0);
 
 	btrfs_unlock_extent(&inode->io_tree, 0, (u64)-1, &cached_state);
 	if (ret)
diff --git a/fs/btrfs/inode-item.c b/fs/btrfs/inode-item.c
index a864f8c9972..4ae92861eb2 100644
--- a/fs/btrfs/inode-item.c
+++ b/fs/btrfs/inode-item.c
@@ -464,7 +464,7 @@ int btrfs_truncate_inode_items(struct btrfs_trans_handle *trans,
 	ASSERT(control->inode || !control->clear_extent_range);
 	ASSERT(new_size == 0 || control->min_type == BTRFS_EXTENT_DATA_KEY);
 
-	control->last_size = new_size;
+	control->last_size = (u64)-1;
 	control->sub_bytes = 0;
 
 	/*
@@ -601,8 +601,9 @@ int btrfs_truncate_inode_items(struct btrfs_trans_handle *trans,
 				btrfs_truncate_item(trans, path, size, 1);
 			} else if (!del_item) {
 				/*
-				 * We have to bail so the last_size is set to
-				 * just before this extent.
+				 * We have to bail, the caller truncates the
+				 * extent. last_size stays at the extent after
+				 * it, if there was one.
 				 */
 				ret = BTRFS_NEED_TRUNCATE_BLOCK;
 				break;
diff --git a/fs/btrfs/inode-item.h b/fs/btrfs/inode-item.h
index 6d9f5ad2064..b94e410c20d 100644
--- a/fs/btrfs/inode-item.h
+++ b/fs/btrfs/inode-item.h
@@ -35,7 +35,11 @@ struct btrfs_truncate_control {
 	/* OUT: the number of extents truncated. */
 	u64 extents_found;
 
-	/* OUT: the last size we truncated this inode to. */
+	/*
+	 * OUT: the last size we truncated this inode to. If we did not finish,
+	 * the offset of the last extent we deleted or queued for deletion, or
+	 * (u64)-1 if we got to none.
+	 */
 	u64 last_size;
 
 	/* OUT: the number of bytes to sub from this inode. */
diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index b7bfe02b48e..b7a1ee95567 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -116,7 +116,8 @@ static const struct file_operations btrfs_dir_file_operations;
 static struct kmem_cache *btrfs_inode_cachep;
 
 static int btrfs_setsize(struct inode *inode, struct iattr *attr);
-static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback);
+static int btrfs_truncate(struct btrfs_inode *inode, u64 old_size,
+			  u64 max_size);
 
 static noinline int run_delalloc_cow(struct btrfs_inode *inode,
 				     struct folio *locked_folio, u64 start,
@@ -5438,6 +5439,7 @@ static int btrfs_setsize(struct inode *inode, struct iattr *attr)
 		btrfs_end_transaction(trans);
 	} else {
 		struct btrfs_fs_info *fs_info = inode_to_fs_info(inode);
+		u64 max_size = oldsize;
 
 		if (btrfs_is_zoned(fs_info)) {
 			ret = btrfs_wait_ordered_range(BTRFS_I(inode),
@@ -5456,12 +5458,23 @@ static int btrfs_setsize(struct inode *inode, struct iattr *attr)
 			set_bit(BTRFS_INODE_FLUSH_ON_CLOSE,
 				&BTRFS_I(inode)->runtime_flags);
 
+		/*
+		 * A failed truncate can give the file its old size back. Not
+		 * if dirty data past the new size is dropped now: the old data
+		 * on disk would show up in its place.
+		 */
+		if (filemap_range_needs_writeback(inode->i_mapping, newsize,
+						  oldsize - 1))
+			max_size = newsize;
+
 		truncate_setsize(inode, newsize);
 
 		inode_dio_wait(inode);
 
-		ret = btrfs_truncate(BTRFS_I(inode), newsize == oldsize);
-		if (ret && inode->i_nlink) {
+		ret = btrfs_truncate(BTRFS_I(inode), oldsize, max_size);
+		if (ret) {
+			loff_t start = round_down(newsize, PAGE_SIZE);
+			struct folio *folio;
 			int ret2;
 
 			/*
@@ -5469,11 +5482,47 @@ static int btrfs_setsize(struct inode *inode, struct iattr *attr)
 			 * adjusted disk_i_size down as we removed extents, so
 			 * wait for disk_i_size to be stable and then update the
 			 * in-memory size to match.
+			 *
+			 * truncate_setsize() zeroed the folio past the new size,
+			 * and a racing read can have added zeroed folios after it,
+			 * so drop them, to have them read from disk again. Lock
+			 * out writes through mmap, they would be lost with them,
+			 * and new folios until the size is back.
 			 */
+			down_write(&BTRFS_I(inode)->i_mmap_lock);
+again:
 			ret2 = btrfs_wait_ordered_range(BTRFS_I(inode), 0, (u64)-1);
-			if (ret2)
+			if (ret2) {
+				up_write(&BTRFS_I(inode)->i_mmap_lock);
 				return ret2;
+			}
+			filemap_invalidate_lock(inode->i_mapping);
+			folio = ERR_PTR(-ENOENT);
+			if (BTRFS_I(inode)->disk_i_size > newsize)
+				folio = filemap_lock_folio(inode->i_mapping,
+							   newsize >> PAGE_SHIFT);
+			if (!IS_ERR(folio)) {
+				const bool dirty = folio_test_dirty(folio);
+
+				start = folio_pos(folio);
+				folio_unlock(folio);
+				folio_put(folio);
+				/*
+				 * Writeback skips a folio that was dirtied through
+				 * a page pin until the fixup worker reserved space
+				 * for it. Do not drop it before it was written.
+				 */
+				if (dirty) {
+					filemap_invalidate_unlock(inode->i_mapping);
+					flush_workqueue(fs_info->fixup_workers);
+					goto again;
+				}
+			}
+			if (BTRFS_I(inode)->disk_i_size > newsize)
+				truncate_inode_pages(inode->i_mapping, start);
 			i_size_write(inode, BTRFS_I(inode)->disk_i_size);
+			filemap_invalidate_unlock(inode->i_mapping);
+			up_write(&BTRFS_I(inode)->i_mmap_lock);
 		}
 	}
 
@@ -7862,7 +7911,8 @@ static void btrfs_invalidate_folio(struct folio *folio, size_t offset,
 	clear_folio_extent_mapped(folio);
 }
 
-static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
+static int btrfs_truncate(struct btrfs_inode *inode, u64 old_size,
+			  u64 max_size)
 {
 	struct btrfs_truncate_control control = {
 		.inode = inode,
@@ -7883,7 +7933,7 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 	/* Our inode is locked and the i_size can't be changed concurrently. */
 	btrfs_assert_inode_locked(inode);
 
-	if (!skip_writeback) {
+	if (control.new_size != old_size) {
 		ret = btrfs_wait_ordered_range(inode, lock_start, (u64)-1);
 		if (ret)
 			return ret;
@@ -7960,7 +8010,17 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 		ret = btrfs_truncate_inode_items(trans, root, &control);
 
 		inode_sub_bytes(&inode->vfs_inode, control.sub_bytes);
-		btrfs_inode_safe_disk_i_size_write(inode, control.last_size);
+		/*
+		 * On an error btrfs_setsize() sets i_size to disk_i_size. Keep
+		 * it if nothing was deleted, and do not make the file larger
+		 * than max_size for deleted extents, which can have been
+		 * preallocated past its end.
+		 */
+		if (control.last_size != (u64)-1)
+			btrfs_inode_safe_disk_i_size_write(inode,
+							   min(control.last_size, max_size));
+		else if (max_size < old_size)
+			btrfs_inode_safe_disk_i_size_write(inode, control.new_size);
 
 		btrfs_unlock_extent(&inode->io_tree, lock_start, (u64)-1, &cached_state);
 

-- 
2.56.1

