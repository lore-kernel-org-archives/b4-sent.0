From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 08 Dec 2026 02:27:49 +0100
Subject: [PATCH v4 2/3] btrfs: do not fail setattr at the qgroup limit
 after a size change
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-btrfs-truncate-qgroup-v4-2-e9d91abe72b8@proton.me>
References: <20261208-btrfs-truncate-qgroup-v4-0-e9d91abe72b8@proton.me>
In-Reply-To: <20261208-btrfs-truncate-qgroup-v4-0-e9d91abe72b8@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5564;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=hLMbynUM4JNx2al+ZoiUvKGrnLYMzKHaTVO9JLc0zvs=;
 b=kA0DAAoWcwdpo3piFP8ByyZiAGsXXRSiJ9zCj7db+DbE38bVBXxZMmUZTZwLj6eCl/n3gP8YG
 Ih1BAAWCgAdFiEEiP/YVExU9vKmXiqOcwdpo3piFP8FAmsXXRQACgkQcwdpo3piFP/GYQD/UP5f
 O2iMY49MooEju1vVdpsABx/OyMAei1Xxe+hiVKIA/iAoNEYFc0ocXF3P/XqhxtQFaWYbKpp7yok
 56F6kxJEN
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btrfs_setattr() changes the size with btrfs_setsize() first, then calls
setattr_copy() and btrfs_dirty_inode() to record the new times and the
new mode. When the truncate was done by a caller without CAP_FSETID,
the new mode has the setuid and setgid bits cleared.
btrfs_dirty_inode() joins a transaction and updates the delayed inode.
If the delayed inode was flushed after the size change, that update
reserves metadata and enforces the qgroup limit, and so does the retry
with btrfs_start_transaction(). Near the limit, the truncate then
returns -EDQUOT although the size change was done, and the new times
and the cleared setuid and setgid bits stay only in memory until the
next inode update. If the inode is evicted before that, the bits come
back.

When the size was changed, let the retry use
btrfs_start_transaction_fallback_global_rsv(), which does not enforce
qgroup limits and falls back to the global reserve, as unlink does.
Updating one inode item after a size change has a bounded cost, and
failing it leaves the inode in a worse state than going over the limit
by one inode update.

For a file with an access ACL, btrfs_setattr() then calls
posix_acl_chmod(). That calls btrfs_set_acl(), which starts a
transaction of its own and can fail on the limit in the same way. The
ACL holds only the read, write and execute bits of the mode, and a
truncate changes the mode only to clear the setuid and setgid bits. So
after a size change, skip posix_acl_chmod() when the read, write and
execute bits are the same. nfsd sends the size in a setattr call of its
own, and ksmbd and the truncate system calls go through do_truncate(),
so none of them combines a size change with a change of those bits.

Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/inode.c | 41 ++++++++++++++++++++++++++++++++++-------
 1 file changed, 34 insertions(+), 7 deletions(-)

diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index 9f75a0bef4e..643afe608bf 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -401,7 +401,7 @@ static inline void btrfs_cleanup_ordered_extents(struct btrfs_inode *inode,
 	return btrfs_mark_ordered_io_finished(inode, offset, bytes, false);
 }
 
-static int btrfs_dirty_inode(struct btrfs_inode *inode);
+static int btrfs_dirty_inode(struct btrfs_inode *inode, bool global_rsv);
 
 static int btrfs_init_inode_security(struct btrfs_trans_handle *trans,
 				     struct btrfs_new_inode_args *args)
@@ -5477,6 +5477,9 @@ static int btrfs_setattr(const struct mnt_idmap *idmap, struct dentry *dentry,
 {
 	struct inode *inode = d_inode(dentry);
 	struct btrfs_root *root = BTRFS_I(inode)->root;
+	umode_t old_mode = inode->i_mode;
+	bool update_acl = attr->ia_valid & ATTR_MODE;
+	bool size_changed = false;
 	int ret;
 
 	if (btrfs_root_readonly(root))
@@ -5487,17 +5490,34 @@ static int btrfs_setattr(const struct mnt_idmap *idmap, struct dentry *dentry,
 		return ret;
 
 	if (S_ISREG(inode->i_mode) && (attr->ia_valid & ATTR_SIZE)) {
+		loff_t old_size = i_size_read(inode);
+
 		ret = btrfs_setsize(inode, attr);
 		if (ret)
 			return ret;
+		size_changed = attr->ia_size != old_size;
 	}
 
 	if (attr->ia_valid) {
 		setattr_copy(idmap, inode, attr);
 		inode_inc_iversion(inode);
-		ret = btrfs_dirty_inode(BTRFS_I(inode));
+		/*
+		 * The size change is already done, so failing now would return
+		 * an error for a truncate that happened, and lose the new times
+		 * and the cleared setuid and setgid bits on disk.
+		 */
+		ret = btrfs_dirty_inode(BTRFS_I(inode), size_changed);
+
+		/*
+		 * A truncate changes the mode only to clear the setuid and
+		 * setgid bits, and the ACL does not hold those.  Updating it
+		 * anyway would start a transaction that can fail on the qgroup
+		 * limit after the size change is done.
+		 */
+		if (size_changed && !((inode->i_mode ^ old_mode) & S_IRWXUGO))
+			update_acl = false;
 
-		if (!ret && attr->ia_valid & ATTR_MODE)
+		if (!ret && update_acl)
 			ret = posix_acl_chmod(idmap, dentry, inode->i_mode);
 	}
 
@@ -6434,7 +6454,7 @@ static int btrfs_real_readdir(struct file *file, struct dir_context *ctx)
  * FIXME, needs more benchmarking...there are no reasons other than performance
  * to keep or drop this code.
  */
-static int btrfs_dirty_inode(struct btrfs_inode *inode)
+static int btrfs_dirty_inode(struct btrfs_inode *inode, bool global_rsv)
 {
 	struct btrfs_root *root = inode->root;
 	struct btrfs_fs_info *fs_info = root->fs_info;
@@ -6450,9 +6470,16 @@ static int btrfs_dirty_inode(struct btrfs_inode *inode)
 
 	ret = btrfs_update_inode(trans, inode);
 	if (ret == -ENOSPC || ret == -EDQUOT) {
-		/* whoops, lets try again with the full transaction */
+		/*
+		 * Whoops, let's try again with the full transaction.  With
+		 * @global_rsv, do not enforce qgroup limits and fall back to the
+		 * global reserve, as for an unlink.
+		 */
 		btrfs_end_transaction(trans);
-		trans = btrfs_start_transaction(root, 1);
+		if (global_rsv)
+			trans = btrfs_start_transaction_fallback_global_rsv(root, 1);
+		else
+			trans = btrfs_start_transaction(root, 1);
 		if (IS_ERR(trans))
 			return PTR_ERR(trans);
 
@@ -6483,7 +6510,7 @@ static int btrfs_update_time(struct inode *inode, enum fs_update_time type,
 	dirty = inode_update_time(inode, type, flags);
 	if (dirty <= 0)
 		return dirty;
-	return btrfs_dirty_inode(BTRFS_I(inode));
+	return btrfs_dirty_inode(BTRFS_I(inode), false);
 }
 
 /*

-- 
2.56.1

