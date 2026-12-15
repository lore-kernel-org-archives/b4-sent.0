From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 15 Dec 2026 02:14:11 +0100
Subject: [PATCH v5 1/3] btrfs: keep the size when truncating a compressed
 inline extent fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-btrfs-truncate-qgroup-v5-1-902ae52bca92@proton.me>
References: <20261215-btrfs-truncate-qgroup-v5-0-902ae52bca92@proton.me>
In-Reply-To: <20261215-btrfs-truncate-qgroup-v5-0-902ae52bca92@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3293;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=K3fLAfknvGEzba1t49dOmUIK/ZC9e4kLpIoLFA0Fv0A=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyFKcntcxeUbfmudHv+Z32TAul5SSu/nuKfdO524gyZN
 tG3P7Y2dJSyMIhxMciKKbJ0/L8R4hPy7dOyOK0+mDmsTCBDGLg4BWAiMcGMDMe3Rx+vjnhf5Ld5
 t8se65+LDryct8g4/V2mX/SOpPBPt8UY/qkt3L8ir/Wk73OlIpYYTu/0Yv1/Dyolvp9zUW/6wHQ
 znhcA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate cannot shrink a compressed inline extent in place,
so btrfs_truncate_inode_items() returns BTRFS_NEED_TRUNCATE_BLOCK and
btrfs_truncate() sets disk_i_size to control.last_size before it calls
btrfs_truncate_block() outside the transaction. Nothing was deleted
before bailing out, so control.last_size still holds the new size, while
the inline extent holds the old data up to its end.
If btrfs_truncate_block() then fails, for example with -EDQUOT
or -ENOSPC when it reserves space for the block, btrfs_setsize()
restores i_size from that disk_i_size: the truncate returns the error,
but the file has the new size. The next inode update writes that size
to the inode item, and the inline extent still holds the old bytes past
it, which a read through mmap of the last page returns.

Set control->last_size to the old disk_i_size when bailing out, so that
a failed truncate leaves the file size unchanged. The end of the inline
extent would be wrong there. After an earlier truncate, the extent holds
more bytes than the file until the zeroed block is written back, and
if the system crashes in between, the next truncate that fails would
make the file larger and bring back the bytes that were cut off. Limit
the size to one block, which an inline extent never exceeds, in case
extents after it were already dropped. In a subvolume 16 KiB below
its qgroup limit, with the truncate transactions allowed to use
the global reserve, a 3000-byte file in a compressed inline extent
truncated to 1000 bytes failed with -EDQUOT but kept a size of 1000.
After a touch and drop_caches, the 2000 old bytes were readable past
EOF. With this change the file keeps its size of 3000.

Fixes: ddfae63cc8e0 ("btrfs: move btrfs_truncate_block out of trans handle")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/inode-item.c | 18 ++++++++++++++++--
 1 file changed, 16 insertions(+), 2 deletions(-)

diff --git a/fs/btrfs/inode-item.c b/fs/btrfs/inode-item.c
index a864f8c9972..cab94ca6163 100644
--- a/fs/btrfs/inode-item.c
+++ b/fs/btrfs/inode-item.c
@@ -600,10 +600,24 @@ int btrfs_truncate_inode_items(struct btrfs_trans_handle *trans,
 				size = btrfs_file_extent_calc_inline_size(size);
 				btrfs_truncate_item(trans, path, size, 1);
 			} else if (!del_item) {
+				u64 end = found_key.offset + fs_info->sectorsize;
+
 				/*
-				 * We have to bail so the last_size is set to
-				 * just before this extent.
+				 * We have to bail so the caller can truncate
+				 * the block outside the transaction. The
+				 * extent keeps all its data until then. If
+				 * that fails, btrfs_setsize() sets i_size to
+				 * the disk_i_size btrfs_truncate() set from
+				 * last_size, so keep the old size there. That
+				 * can differ from ram_bytes when an earlier
+				 * size change has not rewritten the extent
+				 * yet. An inline extent is never larger than
+				 * a block. Log trees have no inode here and do
+				 * not use last_size.
 				 */
+				if (control->inode)
+					end = min(end, control->inode->disk_i_size);
+				control->last_size = max(control->last_size, end);
 				ret = BTRFS_NEED_TRUNCATE_BLOCK;
 				break;
 			} else {

-- 
2.56.1

