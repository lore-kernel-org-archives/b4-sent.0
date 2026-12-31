From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 22:49:27 +0100
Subject: [PATCH v9 4/5] btrfs: lock the inode exclusively before a direct
 write expands it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-btrfs-truncate-qgroup-v9-4-24654387af75@proton.me>
References: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
In-Reply-To: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1670;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=LXxphGxS1dzA+PCFTciM8z+uSOSUqGwXlEgt2ugTE8M=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyzs08Mnvw+J7dN/6v3sVe/jiU7ir7/6Dv/8hp+3y3MJ
 wqPzd7J0FHKwiDGxSArpsjS8f9GiE/It0/L4rT6YOawMoEMYeDiFICJuNUyMlxcIJEp7WJ8ftrF
 67pL1JZ4qW503KRZcPipCs+hroM9sxcyMqz8IbFJ97sWi7BPE5OM0dmLrJ4X+p+cL8s6cFBXuWT
 zJHYA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A direct write that ends within i_size takes the inode lock shared.
If a truncate shrinks the file before the write gets the lock, the write
can start past the new EOF. btrfs_write_check() then calls
btrfs_cont_expand(), which zeroes the end of the last block and inserts
file extent items for the hole. It needs the exclusive lock for that,
but btrfs_direct_write() checks i_size again and takes the exclusive
lock only after btrfs_write_check().

Do that check first. Found by reading the code.

Fixes: e9adabb9712e ("btrfs: use shared lock for direct writes within EOF")
Cc: stable@vger.kernel.org # 5.11+
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/direct-io.c | 12 ++++++------
 1 file changed, 6 insertions(+), 6 deletions(-)

diff --git a/fs/btrfs/direct-io.c b/fs/btrfs/direct-io.c
index e714decb708..2a7199af64e 100644
--- a/fs/btrfs/direct-io.c
+++ b/fs/btrfs/direct-io.c
@@ -1100,12 +1100,6 @@ ssize_t btrfs_direct_write(struct kiocb *iocb, struct iov_iter *from)
 		return ret;
 	}
 
-	ret = btrfs_write_check(iocb, ret);
-	if (ret < 0) {
-		btrfs_inode_unlock(BTRFS_I(inode), ilock_flags);
-		goto out;
-	}
-
 	pos = iocb->ki_pos;
 	/*
 	 * Re-check since file size may have changed just before taking the
@@ -1118,6 +1112,12 @@ ssize_t btrfs_direct_write(struct kiocb *iocb, struct iov_iter *from)
 		goto relock;
 	}
 
+	ret = btrfs_write_check(iocb, ret);
+	if (ret < 0) {
+		btrfs_inode_unlock(BTRFS_I(inode), ilock_flags);
+		goto out;
+	}
+
 	if (check_direct_IO(fs_info, from, pos)) {
 		btrfs_inode_unlock(BTRFS_I(inode), ilock_flags);
 		goto buffered;

-- 
2.98.0

