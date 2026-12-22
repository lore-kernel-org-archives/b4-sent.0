From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:25:49 +0100
Subject: [PATCH v8 4/6] btrfs: drop extents left past EOF when a NO_HOLES
 file grows
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-btrfs-truncate-qgroup-v8-4-a7a07963701b@proton.me>
References: <20261222-btrfs-truncate-qgroup-v8-0-a7a07963701b@proton.me>
In-Reply-To: <20261222-btrfs-truncate-qgroup-v8-0-a7a07963701b@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5037;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=/11yUhAIkSsBN04ZiPaNAydDBMITLiiGDBTK5sr0VrI=;
 b=kA0DAAoWcwdpo3piFP8ByyZiAGspw4qig+y7xoHLOGZbBkGKQn0tel2pU/zfhZWzEO98/Fbli
 Ih1BAAWCgAdFiEEiP/YVExU9vKmXiqOcwdpo3piFP8FAmspw4oACgkQcwdpo3piFP96qAEA1+hz
 kYkc7eaH5r7v4Gw5P2MH/VB0HJS87E1udv9U1T0BAJFAToNm1viHdFQvnBhtTYatA//4t91nmCj
 pb2Be86MP
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a shrinking truncate fails, ordered extents that completed
in the meantime can already have set disk_i_size to the new size.
The file then keeps the new size, with file extent items still past it.

When the file grows again, maybe_insert_hole() drops these extents and
inserts a hole, but with NO_HOLES, the default, it returns early. Once
the inode is evicted, the old data shows up in a range that must read
as zeroes. After a write to that range, "btrfs check" reports "nbytes
wrong".

Drop the extents with NO_HOLES too, and only skip the insertion
of the hole. With NO_HOLES, still return early when there is no extent
to drop. Check if the inode update fails, since extents are deleted now.

fallocate() can also grow the file over such an extent. It replaces
extents that start past EOF, but not one that starts below EOF
and reaches past it. Replace the part past EOF of such an extent too.

Found with fault injection. A 64 KiB file, truncated to 20000 bytes with
a failed allocation and extended to 64 KiB, showed old data after
a remount.

Fixes: 16e7549f045d ("Btrfs: incompatible format change to remove hole extents")
CC: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/file.c  |  9 +++++++++
 fs/btrfs/inode.c | 31 ++++++++++++++++++++-----------
 2 files changed, 29 insertions(+), 11 deletions(-)

diff --git a/fs/btrfs/file.c b/fs/btrfs/file.c
index 7166f2e4a3c..bb5351ac633 100644
--- a/fs/btrfs/file.c
+++ b/fs/btrfs/file.c
@@ -3261,6 +3261,15 @@ static long btrfs_fallocate(struct file *file, int mode,
 		last_byte = min(btrfs_extent_map_end(em), alloc_end);
 		actual_end = min_t(u64, btrfs_extent_map_end(em), offset + len);
 		last_byte = ALIGN(last_byte, blocksize);
+		/*
+		 * A truncate that failed can have left a regular extent across
+		 * EOF. Stop at EOF, so that the next iteration replaces the rest.
+		 */
+		if (em->disk_bytenr != EXTENT_MAP_HOLE &&
+		    cur_offset < inode->i_size &&
+		    !(em->flags & EXTENT_FLAG_PREALLOC))
+			last_byte = min_t(u64, last_byte,
+					  ALIGN(inode->i_size, blocksize));
 		if (em->disk_bytenr == EXTENT_MAP_HOLE ||
 		    (cur_offset >= inode->i_size &&
 		     !(em->flags & EXTENT_FLAG_PREALLOC))) {
diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index 73aa9c266e7..976a41b87b4 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -5245,12 +5245,14 @@ int btrfs_truncate_block(struct btrfs_inode *inode, u64 offset, u64 start, u64 e
 	return ret;
 }
 
-static int maybe_insert_hole(struct btrfs_inode *inode, u64 offset, u64 len)
+static int maybe_insert_hole(struct btrfs_inode *inode,
+			     const struct extent_map *em, u64 offset, u64 len)
 {
 	struct btrfs_root *root = inode->root;
 	struct btrfs_fs_info *fs_info = root->fs_info;
 	struct btrfs_trans_handle *trans;
 	struct btrfs_drop_extents_args drop_args = { 0 };
+	const bool no_holes = btrfs_fs_incompat(fs_info, NO_HOLES);
 	int ret;
 
 	/*
@@ -5258,16 +5260,19 @@ static int maybe_insert_hole(struct btrfs_inode *inode, u64 offset, u64 len)
 	 * Later, up in the call chain, either btrfs_set_inode_last_sub_trans()
 	 * or btrfs_update_inode() will be called, which guarantee that the next
 	 * fsync will know this inode was changed and needs to be logged.
+	 *
+	 * But if a truncate failed and left an extent past i_size, drop it, or
+	 * its data shows up again.
 	 */
-	if (btrfs_fs_incompat(fs_info, NO_HOLES))
+	if (no_holes && em->disk_bytenr == EXTENT_MAP_HOLE)
 		return 0;
 
 	/*
 	 * 1 - for the one we're dropping
-	 * 1 - for the one we're adding
+	 * 1 - for the one we're adding, without NO_HOLES
 	 * 1 - for updating the inode.
 	 */
-	trans = btrfs_start_transaction(root, 3);
+	trans = btrfs_start_transaction(root, no_holes ? 2 : 3);
 	if (IS_ERR(trans))
 		return PTR_ERR(trans);
 
@@ -5282,15 +5287,19 @@ static int maybe_insert_hole(struct btrfs_inode *inode, u64 offset, u64 len)
 		return ret;
 	}
 
-	ret = btrfs_insert_hole_extent(trans, root, btrfs_ino(inode), offset, len);
+	if (!no_holes)
+		ret = btrfs_insert_hole_extent(trans, root, btrfs_ino(inode),
+					       offset, len);
+	if (!ret) {
+		btrfs_update_inode_bytes(inode, 0, drop_args.bytes_found);
+		ret = btrfs_update_inode(trans, inode);
+	}
 	if (unlikely(ret)) {
 		btrfs_abort_transaction(trans, ret);
-	} else {
-		btrfs_update_inode_bytes(inode, 0, drop_args.bytes_found);
-		btrfs_update_inode(trans, inode);
+		btrfs_end_transaction(trans);
+		return ret;
 	}
-	btrfs_end_transaction(trans);
-	return ret;
+	return btrfs_end_transaction(trans);
 }
 
 /*
@@ -5342,7 +5351,7 @@ int btrfs_cont_expand(struct btrfs_inode *inode, loff_t oldsize, loff_t size)
 		if (!(em->flags & EXTENT_FLAG_PREALLOC)) {
 			struct extent_map *hole_em;
 
-			ret = maybe_insert_hole(inode, cur_offset, hole_size);
+			ret = maybe_insert_hole(inode, em, cur_offset, hole_size);
 			if (ret)
 				break;
 

-- 
2.56.1

