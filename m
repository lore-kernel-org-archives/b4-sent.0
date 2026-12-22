From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:25:51 +0100
Subject: [PATCH v8 6/6] btrfs: update the inode before truncating a
 compressed inline extent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-btrfs-truncate-qgroup-v8-6-a7a07963701b@proton.me>
References: <20261222-btrfs-truncate-qgroup-v8-0-a7a07963701b@proton.me>
In-Reply-To: <20261222-btrfs-truncate-qgroup-v8-0-a7a07963701b@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1517;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=lRZfzDEtlvaHu+x9uhIU8ekUruHjtoBByFuiBoegWZw=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNw10rDAXPXtj7vuF21p97pomrpDpuJJpsfbNHNWZy7
 raZ1YYfO0pZGMS4GGTFFFk6/t8I8Qn59mlZnFYfzBxWJpAhDFycAjCRiG+MDGv4uNX2MMs3vNUI
 7H6v/ShArsll85Zyf+dZxudcdNbMKGD4Hz75AZeUI1tO4pqVPgqXzog++WVnpcn5UO3uagnT6cn
 xHAA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shrinking truncate deletes the extents past the new size from the end
of the file on. When it gets to a compressed inline extent,
btrfs_truncate() ends the transaction and calls btrfs_truncate_block().
The extents deleted before, preallocated past EOF, are gone then,
but the inode item still counts their bytes: it is only updated after
btrfs_truncate_block(), and not at all if that fails. After a failure
or a crash "btrfs check" reports "nbytes wrong".

Update the inode item in the transaction that deleted the extents.

Fixes: ddfae63cc8e0 ("btrfs: move btrfs_truncate_block out of trans handle")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/inode.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)

diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index 988e37bd327..e4643a324c5 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -8122,7 +8122,15 @@ static int btrfs_truncate(struct btrfs_inode *inode, u64 old_size,
 	 * do btrfs_truncate_block and then update the disk_i_size.
 	 */
 	if (ret == BTRFS_NEED_TRUNCATE_BLOCK) {
-		btrfs_end_transaction(trans);
+		int ret2;
+
+		/* Extents preallocated past EOF may be gone already. */
+		ret = btrfs_update_inode(trans, inode);
+		ret2 = btrfs_end_transaction(trans);
+		if (!ret)
+			ret = ret2;
+		if (ret)
+			goto out;
 		btrfs_btree_balance_dirty(fs_info);
 
 		ret = btrfs_truncate_block(inode, inode->vfs_inode.i_size,

-- 
2.56.1

