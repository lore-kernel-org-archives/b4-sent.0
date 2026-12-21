From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 08:06:33 +0100
Subject: [PATCH v6 3/3] btrfs: do not enforce qgroup limits on truncate
 transactions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-btrfs-truncate-qgroup-v6-3-4b9d44211fbe@proton.me>
References: <20261221-btrfs-truncate-qgroup-v6-0-4b9d44211fbe@proton.me>
In-Reply-To: <20261221-btrfs-truncate-qgroup-v6-0-4b9d44211fbe@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3211;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=o+FFODFd6Fufv/syNUPcssfuUH9bJ0bouuo76V2CDi8=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN89/jmgokzvKmFM+S2O73s3K318GkN7cVnjJ0qxnE1
 7JlPjrRUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgIm4BTEyHDdoftG/OHrDwq0d
 L7I6xDwPet7m7WAIkI/wOrqTf1orDyPD5IXpaQt6xW/5vFg03e2GR9z+QOEZQt/mRwTEPHikd+Q
 0OwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btrfs_setsize() calls truncate_setsize() before btrfs_truncate().
btrfs_truncate() then writes back and waits for the ordered extents at
and past the new EOF, whose completion calls
btrfs_inode_safe_disk_i_size_write(inode, 0) and lowers disk_i_size to
the new i_size. If btrfs_start_transaction() then fails with -EDQUOT
near a qgroup limit, no extent items are dropped, yet btrfs_setsize()
resets i_size to the lowered disk_i_size. The inode is left with extent
items past EOF and no BTRFS_INODE_PREALLOC flag.

btrfs_set_extent_delalloc() and btrfs_dirty_folio() assume such an
inode has no extents past EOF and mark writes past EOF with
EXTENT_DELALLOC_NEW without searching the tree. Since commit
2766ff61762c ("btrfs: update the number of bytes used by an inode
atomically"), buffered COW completion adds EXTENT_DELALLOC_NEW bytes to
nbytes without subtracting the extents it drops, so "btrfs check"
reports "nbytes wrong" (seen in 11 of 360 btrfs/232 runs).

Like unlink, truncate frees space and should not fail on qgroup limits.
Start the truncate transactions with
btrfs_start_transaction_fallback_global_rsv(), which skips qgroup
enforcement and falls back to the global reserve. Rarer failures (an
ordered extent I/O error or an exhausted global reserve) can still
leave extent items past EOF.

Fixes: 2766ff61762c ("btrfs: update the number of bytes used by an inode atomically")
Cc: stable@vger.kernel.org # 5.11+
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/inode.c | 12 +++++++++---
 1 file changed, 9 insertions(+), 3 deletions(-)

diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index 07c331b747a..9205df2e4ab 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -7972,8 +7972,14 @@ static int btrfs_truncate(struct btrfs_inode *inode, u64 old_size)
 	/*
 	 * 1 for the truncate slack space
 	 * 1 for updating the inode.
+	 *
+	 * Like unlink, a truncate frees space, so do not enforce qgroup limits
+	 * and use the global reserve if needed. Failing here would leave the
+	 * file extent items past the new size in place, while btrfs_setsize()
+	 * resets i_size to a disk_i_size that the ordered extents we waited
+	 * for may have lowered to the new size.
 	 */
-	trans = btrfs_start_transaction(root, 2);
+	trans = btrfs_start_transaction_fallback_global_rsv(root, 2);
 	if (IS_ERR(trans)) {
 		ret = PTR_ERR(trans);
 		goto out;
@@ -8030,7 +8036,7 @@ static int btrfs_truncate(struct btrfs_inode *inode, u64 old_size)
 		btrfs_end_transaction(trans);
 		btrfs_btree_balance_dirty(fs_info);
 
-		trans = btrfs_start_transaction(root, 2);
+		trans = btrfs_start_transaction_fallback_global_rsv(root, 2);
 		if (IS_ERR(trans)) {
 			ret = PTR_ERR(trans);
 			trans = NULL;
@@ -8067,7 +8073,7 @@ static int btrfs_truncate(struct btrfs_inode *inode, u64 old_size)
 			goto out;
 		/* The rest of the block is zeroed now, so the old size is gone. */
 		btrfs_inode_safe_disk_i_size_write(inode, 0);
-		trans = btrfs_start_transaction(root, 1);
+		trans = btrfs_start_transaction_fallback_global_rsv(root, 1);
 		if (IS_ERR(trans)) {
 			ret = PTR_ERR(trans);
 			goto out;

-- 
2.56.1

