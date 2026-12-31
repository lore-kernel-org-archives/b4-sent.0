From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 22:49:24 +0100
Subject: [PATCH v9 1/5] btrfs: do not fail a truncate that can't rewrite an
 inline extent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-btrfs-truncate-qgroup-v9-1-24654387af75@proton.me>
References: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
In-Reply-To: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=7195;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=MP+SBOEK+rdtiNgpbkIGPF8ssIxOczxE84gcOxr1M/o=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyzs493d5/MdT2ocvPeBZXkY7XvdAX5e+rmHNdRttH95
 a0e8HxdRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACYy6yPD/9yVPNe15329uyuS
 ecEJNc/6RgOnX7v6EwXYyq5vPyOr8oHhn+obzSah/8pqdutzfD39zk1nlNp7VJKjm6PofNLpPb/
 ZuQE=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate cannot cut a compressed inline extent in place.
btrfs_truncate() ends its transaction and calls btrfs_truncate_block(),
to have the block written again. That needs a reservation, which can
fail, for example with -EDQUOT. The truncate then returns an error with
disk_i_size already lowered, the bytes of extents it deleted past EOF
are still counted in the inode item, and a read of the last page through
mmap returns the old data past EOF.

The end of a regular extent past EOF stays on disk too, and
end_bbio_data_read() zeroes it. Do the same for inline extents
in read_inline_extent(). Then the rewrite is no longer needed
for the truncate to be complete: update the inode in the transaction
that deleted the other extents, rewrite the block after that, and ignore
an error. A file that grows later reads the block first, which zeroes
the rest of it.

A clone took the length of the inline extent for the length of the data.
Limit it to the size of the source file.

At the qgroup limit, the failed rewrite shows once a later patch lets
the truncate transactions start there. In a subvolume 16 KiB below
its limit, truncating a 3000-byte file to 1000 bytes then failed but
left a size of 1000.

Fixes: ddfae63cc8e0 ("btrfs: move btrfs_truncate_block out of trans handle")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/inode.c   | 65 ++++++++++++++++++++++++++++++------------------------
 fs/btrfs/reflink.c | 13 ++++++++---
 2 files changed, 46 insertions(+), 32 deletions(-)

diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index b7bfe02b48e..3fca15284b3 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -7217,6 +7217,8 @@ static int read_inline_extent(struct btrfs_path *path, struct folio *folio)
 	struct btrfs_file_extent_item *fi;
 	void *kaddr;
 	size_t copy_size;
+	loff_t i_size;
+	int ret = 0;
 
 	if (!folio || folio_test_uptodate(folio))
 		return 0;
@@ -7225,18 +7227,24 @@ static int read_inline_extent(struct btrfs_path *path, struct folio *folio)
 
 	fi = btrfs_item_ptr(path->nodes[0], path->slots[0],
 			    struct btrfs_file_extent_item);
-	if (btrfs_file_extent_compression(path->nodes[0], fi) != BTRFS_COMPRESS_NONE)
-		return uncompress_inline(path, folio, fi);
-
-	copy_size = min_t(u64, blocksize,
-			  btrfs_file_extent_ram_bytes(path->nodes[0], fi));
-	kaddr = kmap_local_folio(folio, 0);
-	read_extent_buffer(path->nodes[0], kaddr,
-			   btrfs_file_extent_inline_start(fi), copy_size);
-	kunmap_local(kaddr);
-	if (copy_size < blocksize)
-		folio_zero_range(folio, copy_size, blocksize - copy_size);
-	return 0;
+	if (btrfs_file_extent_compression(path->nodes[0], fi) != BTRFS_COMPRESS_NONE) {
+		ret = uncompress_inline(path, folio, fi);
+	} else {
+		copy_size = min_t(u64, blocksize,
+				  btrfs_file_extent_ram_bytes(path->nodes[0], fi));
+		kaddr = kmap_local_folio(folio, 0);
+		read_extent_buffer(path->nodes[0], kaddr,
+				   btrfs_file_extent_inline_start(fi), copy_size);
+		kunmap_local(kaddr);
+		if (copy_size < blocksize)
+			folio_zero_range(folio, copy_size, blocksize - copy_size);
+	}
+
+	/* A truncate can leave a compressed extent that is longer than the file. */
+	i_size = i_size_read(folio->mapping->host);
+	if (i_size < blocksize)
+		folio_zero_range(folio, i_size, blocksize - i_size);
+	return ret;
 }
 
 /*
@@ -7879,6 +7887,7 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 	const u64 min_size = btrfs_calc_metadata_size(fs_info, 1);
 	const u64 lock_start = round_down(inode->vfs_inode.i_size, fs_info->sectorsize);
 	const u64 i_size_up = round_up(inode->vfs_inode.i_size, fs_info->sectorsize);
+	bool rewrite_block = false;
 
 	/* Our inode is locked and the i_size can't be changed concurrently. */
 	btrfs_assert_inode_locked(inode);
@@ -7997,25 +8006,13 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 	}
 
 	/*
-	 * We can't call btrfs_truncate_block inside a trans handle as we could
-	 * deadlock with freeze, if we got BTRFS_NEED_TRUNCATE_BLOCK then we
-	 * know we've truncated everything except the last little bit, and can
-	 * do btrfs_truncate_block and then update the disk_i_size.
+	 * Everything is truncated but a compressed inline extent, which can't
+	 * be cut in place.
 	 */
 	if (ret == BTRFS_NEED_TRUNCATE_BLOCK) {
-		btrfs_end_transaction(trans);
-		btrfs_btree_balance_dirty(fs_info);
-
-		ret = btrfs_truncate_block(inode, inode->vfs_inode.i_size,
-					   inode->vfs_inode.i_size, (u64)-1);
-		if (ret)
-			goto out;
-		trans = btrfs_start_transaction(root, 1);
-		if (IS_ERR(trans)) {
-			ret = PTR_ERR(trans);
-			goto out;
-		}
-		btrfs_inode_safe_disk_i_size_write(inode, 0);
+		btrfs_inode_safe_disk_i_size_write(inode, control.new_size);
+		rewrite_block = true;
+		ret = 0;
 	}
 
 	if (trans) {
@@ -8031,6 +8028,16 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 			ret = ret2;
 		btrfs_btree_balance_dirty(fs_info);
 	}
+
+	/*
+	 * Write that extent again, without the part past the new size. The
+	 * truncate is done even if this fails, because reads zero that part.
+	 * We can't do this inside a trans handle as we could deadlock with
+	 * freeze.
+	 */
+	if (rewrite_block && !ret)
+		btrfs_truncate_block(inode, inode->vfs_inode.i_size,
+				     inode->vfs_inode.i_size, (u64)-1);
 out:
 	btrfs_block_rsv_release(fs_info, &rsv, (u64)-1, NULL);
 	/*
diff --git a/fs/btrfs/reflink.c b/fs/btrfs/reflink.c
index 7576107e812..cca489f5bdd 100644
--- a/fs/btrfs/reflink.c
+++ b/fs/btrfs/reflink.c
@@ -223,6 +223,7 @@ static int clone_copy_inline_extent(struct btrfs_inode *inode,
 				      fs_info->sectorsize);
 	struct btrfs_trans_handle *trans = NULL;
 	struct btrfs_drop_extents_args drop_args = { 0 };
+	const struct btrfs_file_extent_item *src_ei = (void *)inline_data;
 	int ret;
 	struct btrfs_key key;
 
@@ -329,7 +330,9 @@ static int clone_copy_inline_extent(struct btrfs_inode *inode,
 			    btrfs_item_ptr_offset(path->nodes[0],
 						  path->slots[0]),
 			    size);
-	btrfs_update_inode_bytes(inode, datal, drop_args.bytes_found);
+	/* Not datal: the extent can be longer than the file. */
+	btrfs_update_inode_bytes(inode, btrfs_stack_file_extent_ram_bytes(src_ei),
+				 drop_args.bytes_found);
 	btrfs_set_inode_full_sync(inode);
 	ret = btrfs_inode_set_file_extent_range(inode, 0, aligned_end);
 	if (unlikely(ret))
@@ -468,8 +471,12 @@ static int btrfs_clone(struct btrfs_inode *src, struct btrfs_inode *inode,
 			datao = btrfs_file_extent_offset(leaf, extent);
 			datal = btrfs_file_extent_num_bytes(leaf, extent);
 		} else if (type == BTRFS_FILE_EXTENT_INLINE) {
-			/* Take upper bound, may be compressed */
-			datal = btrfs_file_extent_ram_bytes(leaf, extent);
+			/*
+			 * Take upper bound, may be compressed. A truncate can
+			 * leave it longer than the file.
+			 */
+			datal = min_t(u64, btrfs_file_extent_ram_bytes(leaf, extent),
+				      i_size_read(&src->vfs_inode));
 		}
 
 		/*

-- 
2.98.0

