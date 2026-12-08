From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 08 Dec 2026 02:27:48 +0100
Subject: [PATCH v4 1/3] btrfs: keep the size when truncating a compressed
 inline extent fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-btrfs-truncate-qgroup-v4-1-e9d91abe72b8@proton.me>
References: <20261208-btrfs-truncate-qgroup-v4-0-e9d91abe72b8@proton.me>
In-Reply-To: <20261208-btrfs-truncate-qgroup-v4-0-e9d91abe72b8@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2488;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=11M74Q5Q0OX9OUqmOvbMCKy5znf4I/YiBYnBboGqwQ0=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzxWJE7LovSWd5Orz0uXvdiCne58bP8C7vnvTt3p4pFm
 69ZxaGuo5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABO5XcXI8GmF9cvcutP3Iw57
 T91XIfmsUPRJz/Ndc9KsM/KFemcfEGH4Z8/X/0Xz4JSoh5LNcm94Uwsvty/fYl7uf3oBR4NVmZk
 vHwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate cannot shrink a compressed inline extent in place,
so btrfs_truncate_inode_items() returns BTRFS_NEED_TRUNCATE_BLOCK and
btrfs_truncate() sets disk_i_size to control.last_size before it calls
btrfs_truncate_block() outside the transaction. Nothing was deleted
before bailing out, so control.last_size still holds the new size, while
the inline extent holds the old data up to its end. If
btrfs_truncate_block() then fails, for example with -EDQUOT or -ENOSPC
when it reserves space for the block, btrfs_setsize() restores i_size
from that disk_i_size: the truncate returns the error, but the file has
the new size. The next inode update writes that size to the inode item,
and the inline extent still holds the old bytes past it, which a read
through mmap of the last page returns.

Set control->last_size to the end of the inline extent when bailing out,
so that a failed truncate leaves the file size unchanged. In a subvolume
16 KiB below its qgroup limit, with the truncate transactions allowed to
use the global reserve, a 3000-byte file in a compressed inline extent
truncated to 1000 bytes failed with -EDQUOT but kept a size of 1000.
After a touch and drop_caches, the 2000 old bytes were readable past
EOF. With this change the file keeps its size of 3000.

Fixes: ddfae63cc8e0 ("btrfs: move btrfs_truncate_block out of trans handle")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/inode-item.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/fs/btrfs/inode-item.c b/fs/btrfs/inode-item.c
index a864f8c9972..ea92ea166f5 100644
--- a/fs/btrfs/inode-item.c
+++ b/fs/btrfs/inode-item.c
@@ -601,9 +601,16 @@ int btrfs_truncate_inode_items(struct btrfs_trans_handle *trans,
 				btrfs_truncate_item(trans, path, size, 1);
 			} else if (!del_item) {
 				/*
-				 * We have to bail so the last_size is set to
-				 * just before this extent.
+				 * We have to bail so the caller can truncate
+				 * the block outside the transaction. The
+				 * extent keeps all its data until then. If
+				 * that fails, btrfs_setsize() sets i_size to
+				 * the disk_i_size btrfs_truncate() set from
+				 * last_size, so last_size must not end inside
+				 * the extent.
 				 */
+				control->last_size = max(control->last_size,
+							 item_end + 1);
 				ret = BTRFS_NEED_TRUNCATE_BLOCK;
 				break;
 			} else {

-- 
2.56.1

