From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 09:47:06 +0100
Subject: [PATCH v7 4/4] btrfs: drop extents left past EOF when a NO_HOLES
 file grows
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-btrfs-truncate-qgroup-v7-4-5e1459bbf026@proton.me>
References: <20261221-btrfs-truncate-qgroup-v7-0-5e1459bbf026@proton.me>
In-Reply-To: <20261221-btrfs-truncate-qgroup-v7-0-5e1459bbf026@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3120;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=+MJSju/HKZ08dnLS4DfQJJHj02gCgXs1AU9p6C+UlpM=;
 b=kA0DAAoWcwdpo3piFP8ByyZiAGso54eixKpAPYYAoGK0AOKCD+CnV4gxGaELBIAY4RZLw+NxO
 Ih1BAAWCgAdFiEEiP/YVExU9vKmXiqOcwdpo3piFP8FAmso54cACgkQcwdpo3piFP8LxQD/adOh
 uA0KSYmyVrsOVZ/Q1+/d/qaZQuNoE4w+FNlODycA/31LKYBYaAV8BgGrgCWdnppKQd/d8UW5Q8c
 imTCyIAQF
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
to drop.

Found with fault injection. A 64 KiB file, truncated to 20000 bytes with
a failed allocation and extended to 64 KiB, showed old data after
a remount.

Fixes: 16e7549f045d ("Btrfs: incompatible format change to remove hole extents")
CC: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/inode.c | 15 +++++++++++----
 1 file changed, 11 insertions(+), 4 deletions(-)

diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index 799b8fe876e..f5058198e5a 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -5244,12 +5244,14 @@ int btrfs_truncate_block(struct btrfs_inode *inode, u64 offset, u64 start, u64 e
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
@@ -5257,8 +5259,11 @@ static int maybe_insert_hole(struct btrfs_inode *inode, u64 offset, u64 len)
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
@@ -5281,7 +5286,9 @@ static int maybe_insert_hole(struct btrfs_inode *inode, u64 offset, u64 len)
 		return ret;
 	}
 
-	ret = btrfs_insert_hole_extent(trans, root, btrfs_ino(inode), offset, len);
+	if (!no_holes)
+		ret = btrfs_insert_hole_extent(trans, root, btrfs_ino(inode),
+					       offset, len);
 	if (unlikely(ret)) {
 		btrfs_abort_transaction(trans, ret);
 	} else {
@@ -5341,7 +5348,7 @@ int btrfs_cont_expand(struct btrfs_inode *inode, loff_t oldsize, loff_t size)
 		if (!(em->flags & EXTENT_FLAG_PREALLOC)) {
 			struct extent_map *hole_em;
 
-			ret = maybe_insert_hole(inode, cur_offset, hole_size);
+			ret = maybe_insert_hole(inode, em, cur_offset, hole_size);
 			if (ret)
 				break;
 

-- 
2.56.1

