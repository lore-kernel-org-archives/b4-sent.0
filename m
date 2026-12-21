From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 08:06:31 +0100
Subject: [PATCH v6 1/3] btrfs: keep the size when truncating a compressed
 inline extent fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-btrfs-truncate-qgroup-v6-1-4b9d44211fbe@proton.me>
References: <20261221-btrfs-truncate-qgroup-v6-0-4b9d44211fbe@proton.me>
In-Reply-To: <20261221-btrfs-truncate-qgroup-v6-0-4b9d44211fbe@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=8373;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=tQb8N31RacycUYzoLd4FBSsLDj1GQCu0JbBgesCoHFA=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN8996T0Zz/cipNTGecJv3lt3xgxHqT1LfN+gfOecs0
 3VXxGp7RykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACaybT7DP5OguP7aiIwDxidn
 BKyK/pCnkyTL2fv/VO73fqfM2vjqfIb/3tmmOduTe0tXbpIJ5/128PhM5396mXbsS/rblt/U1BR
 kBgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate cannot shrink a compressed inline extent in place,
so btrfs_truncate_inode_items() returns BTRFS_NEED_TRUNCATE_BLOCK and
btrfs_truncate() sets disk_i_size to control.last_size before it calls
btrfs_truncate_block() outside the transaction. Nothing was deleted
before bailing out, so control.last_size is the new size, while
the inline extent holds the old data up to its end.
If btrfs_truncate_block() then fails, for example with -EDQUOT
or -ENOSPC when it reserves space for the block, btrfs_setsize()
restores i_size from that disk_i_size: the truncate returns the error,
but the file has the new size. The next inode update writes that size
to the inode item, and the inline extent still holds the old bytes past
it, which a read through mmap of the last page returns.

Make btrfs_truncate_inode_items() tell when it deleted nothing, and keep
disk_i_size then, so that a failed truncate leaves the file size
unchanged. If it did delete extents, the size is the offset of the last
one, but no longer more than the old size: a deleted extent that
was preallocated past the end of the file made the file larger. Once
btrfs_truncate_block() has zeroed the rest of the block, set the new
size before starting the next transaction, which can fail too.

With the old size restored, the page cache has to match it again.
truncate_setsize() has zeroed the part of the folio past the new size,
so reads would return zeroes in place of the data, and a later write
to that folio would write them to disk. Drop the folio when the truncate
fails. Hold i_mmap_lock from before the writeback, because a write
through mmap after it would be lost with the folio. Hold the invalidate
lock until the size is restored, because a folio read in before that
would be zeroed past the new size again.

In a subvolume 16 KiB below its qgroup limit, with the truncate
transactions allowed to use the global reserve, a 3000-byte file
in a compressed inline extent truncated to 1000 bytes failed with
-EDQUOT but kept a size of 1000. After a touch and drop_caches,
the 2000 old bytes were readable past EOF. With this change the file
keeps its size of 3000 and its data.

Fixes: ddfae63cc8e0 ("btrfs: move btrfs_truncate_block out of trans handle")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/free-space-cache.c |  2 +-
 fs/btrfs/inode-item.c       |  2 +-
 fs/btrfs/inode-item.h       |  5 ++++-
 fs/btrfs/inode.c            | 44 +++++++++++++++++++++++++++++++++++++-------
 4 files changed, 43 insertions(+), 10 deletions(-)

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
index a864f8c9972..0409c07b935 100644
--- a/fs/btrfs/inode-item.c
+++ b/fs/btrfs/inode-item.c
@@ -464,7 +464,7 @@ int btrfs_truncate_inode_items(struct btrfs_trans_handle *trans,
 	ASSERT(control->inode || !control->clear_extent_range);
 	ASSERT(new_size == 0 || control->min_type == BTRFS_EXTENT_DATA_KEY);
 
-	control->last_size = new_size;
+	control->last_size = (u64)-1;
 	control->sub_bytes = 0;
 
 	/*
diff --git a/fs/btrfs/inode-item.h b/fs/btrfs/inode-item.h
index 6d9f5ad2064..f5bebe4192f 100644
--- a/fs/btrfs/inode-item.h
+++ b/fs/btrfs/inode-item.h
@@ -35,7 +35,10 @@ struct btrfs_truncate_control {
 	/* OUT: the number of extents truncated. */
 	u64 extents_found;
 
-	/* OUT: the last size we truncated this inode to. */
+	/*
+	 * OUT: the last size we truncated this inode to. If we did not finish,
+	 * the offset of the last extent deleted, or (u64)-1 if there is none.
+	 */
 	u64 last_size;
 
 	/* OUT: the number of bytes to sub from this inode. */
diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index b7bfe02b48e..36c2e404639 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -116,7 +116,7 @@ static const struct file_operations btrfs_dir_file_operations;
 static struct kmem_cache *btrfs_inode_cachep;
 
 static int btrfs_setsize(struct inode *inode, struct iattr *attr);
-static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback);
+static int btrfs_truncate(struct btrfs_inode *inode, u64 old_size);
 
 static noinline int run_delalloc_cow(struct btrfs_inode *inode,
 				     struct folio *locked_folio, u64 start,
@@ -5460,8 +5460,9 @@ static int btrfs_setsize(struct inode *inode, struct iattr *attr)
 
 		inode_dio_wait(inode);
 
-		ret = btrfs_truncate(BTRFS_I(inode), newsize == oldsize);
+		ret = btrfs_truncate(BTRFS_I(inode), oldsize);
 		if (ret && inode->i_nlink) {
+			struct folio *folio;
 			int ret2;
 
 			/*
@@ -5469,11 +5470,32 @@ static int btrfs_setsize(struct inode *inode, struct iattr *attr)
 			 * adjusted disk_i_size down as we removed extents, so
 			 * wait for disk_i_size to be stable and then update the
 			 * in-memory size to match.
+			 *
+			 * truncate_setsize() zeroed the folio past the new size,
+			 * so drop it, to have it read from disk again. Lock out
+			 * writes through mmap, they would be lost with it, and
+			 * new folios until the size is back.
 			 */
+			down_write(&BTRFS_I(inode)->i_mmap_lock);
 			ret2 = btrfs_wait_ordered_range(BTRFS_I(inode), 0, (u64)-1);
-			if (ret2)
+			if (ret2) {
+				up_write(&BTRFS_I(inode)->i_mmap_lock);
 				return ret2;
+			}
+			filemap_invalidate_lock(inode->i_mapping);
+			folio = filemap_get_folio(inode->i_mapping,
+						  newsize >> PAGE_SHIFT);
+			if (!IS_ERR(folio)) {
+				loff_t start = folio_pos(folio);
+				loff_t end = folio_next_pos(folio) - 1;
+
+				folio_put(folio);
+				truncate_inode_pages_range(inode->i_mapping,
+							   start, end);
+			}
 			i_size_write(inode, BTRFS_I(inode)->disk_i_size);
+			filemap_invalidate_unlock(inode->i_mapping);
+			up_write(&BTRFS_I(inode)->i_mmap_lock);
 		}
 	}
 
@@ -7862,7 +7884,7 @@ static void btrfs_invalidate_folio(struct folio *folio, size_t offset,
 	clear_folio_extent_mapped(folio);
 }
 
-static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
+static int btrfs_truncate(struct btrfs_inode *inode, u64 old_size)
 {
 	struct btrfs_truncate_control control = {
 		.inode = inode,
@@ -7883,7 +7905,7 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 	/* Our inode is locked and the i_size can't be changed concurrently. */
 	btrfs_assert_inode_locked(inode);
 
-	if (!skip_writeback) {
+	if (control.new_size != old_size) {
 		ret = btrfs_wait_ordered_range(inode, lock_start, (u64)-1);
 		if (ret)
 			return ret;
@@ -7960,7 +7982,14 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 		ret = btrfs_truncate_inode_items(trans, root, &control);
 
 		inode_sub_bytes(&inode->vfs_inode, control.sub_bytes);
-		btrfs_inode_safe_disk_i_size_write(inode, control.last_size);
+		/*
+		 * On an error btrfs_setsize() sets i_size to disk_i_size. Keep
+		 * it if nothing was deleted, and do not make the file larger
+		 * for deleted extents that were preallocated past its end.
+		 */
+		if (control.last_size != (u64)-1)
+			btrfs_inode_safe_disk_i_size_write(inode,
+							   min(control.last_size, old_size));
 
 		btrfs_unlock_extent(&inode->io_tree, lock_start, (u64)-1, &cached_state);
 
@@ -8010,12 +8039,13 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 					   inode->vfs_inode.i_size, (u64)-1);
 		if (ret)
 			goto out;
+		/* The rest of the block is zeroed now, so the old size is gone. */
+		btrfs_inode_safe_disk_i_size_write(inode, 0);
 		trans = btrfs_start_transaction(root, 1);
 		if (IS_ERR(trans)) {
 			ret = PTR_ERR(trans);
 			goto out;
 		}
-		btrfs_inode_safe_disk_i_size_write(inode, 0);
 	}
 
 	if (trans) {

-- 
2.56.1

