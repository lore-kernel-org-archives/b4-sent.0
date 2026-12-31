From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 22:49:26 +0100
Subject: [PATCH v9 3/5] btrfs: do not enforce qgroup limits on truncate
 transactions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-btrfs-truncate-qgroup-v9-3-24654387af75@proton.me>
References: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
In-Reply-To: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2556;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=B4QjB5+wkSA37RgwGGdhPVKEnWj+M/x9nOlH9Cw6evU=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyzs4/N8motija02fLt3DQ5MSzFPOLI5c+F/1rbWA1eT
 0tU33Slo5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABMJV2T4H/1SyUDxmUXH5frr
 t0XUTH+9vXZoZuj9QL1LaXuWPHhQUsrwVyLydJ3rIi+eG3c/bbqlq7L7skmV2kaOL7Hr73af3fz
 6IwcA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btrfs_setsize() calls truncate_setsize() before btrfs_truncate().
btrfs_truncate() then writes back and waits for the ordered extents
at and past the new EOF, whose completion calls
btrfs_inode_safe_disk_i_size_write(inode, 0) and lowers disk_i_size
to the new i_size. If btrfs_start_transaction() then fails with -EDQUOT
near a qgroup limit, no extent items are dropped, yet btrfs_setsize()
resets i_size to the lowered disk_i_size. The inode is left with extent
items past EOF and no BTRFS_INODE_PREALLOC flag.

btrfs_set_extent_delalloc() and btrfs_dirty_folio() assume such an inode
has no extents past EOF and mark writes past EOF with
EXTENT_DELALLOC_NEW without searching the tree. Since
commit 2766ff61762c ("btrfs: update the number of bytes used by an inode
atomically"), buffered COW completion adds EXTENT_DELALLOC_NEW bytes
to nbytes without subtracting the extents it drops, so "btrfs check"
reports "nbytes wrong" (seen in 11 of 360 btrfs/232 runs).

Like unlink, truncate frees space and should not fail on qgroup limits.
Start the truncate transactions with
btrfs_start_transaction_fallback_global_rsv(), which skips qgroup
enforcement and falls back to the global reserve. A later patch deals
with rarer failures, such as an ordered extent I/O error.

Fixes: 2766ff61762c ("btrfs: update the number of bytes used by an inode atomically")
Cc: stable@vger.kernel.org # 5.11+
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/inode.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index 71ec6f832b2..24d58c27f4b 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -7959,8 +7959,11 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 	/*
 	 * 1 for the truncate slack space
 	 * 1 for updating the inode.
+	 *
+	 * Like unlink, a truncate frees space, so do not enforce qgroup limits
+	 * and use the global reserve if needed.
 	 */
-	trans = btrfs_start_transaction(root, 2);
+	trans = btrfs_start_transaction_fallback_global_rsv(root, 2);
 	if (IS_ERR(trans)) {
 		ret = PTR_ERR(trans);
 		goto out;
@@ -8010,7 +8013,7 @@ static int btrfs_truncate(struct btrfs_inode *inode, bool skip_writeback)
 		btrfs_end_transaction(trans);
 		btrfs_btree_balance_dirty(fs_info);
 
-		trans = btrfs_start_transaction(root, 2);
+		trans = btrfs_start_transaction_fallback_global_rsv(root, 2);
 		if (IS_ERR(trans)) {
 			ret = PTR_ERR(trans);
 			trans = NULL;

-- 
2.98.0

