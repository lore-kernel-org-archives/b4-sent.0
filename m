From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 22:49:25 +0100
Subject: [PATCH v9 2/5] btrfs: do not fail setattr at the qgroup limit
 after a size change
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-btrfs-truncate-qgroup-v9-2-24654387af75@proton.me>
References: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
In-Reply-To: <20261231-btrfs-truncate-qgroup-v9-0-24654387af75@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5645;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=om6kYfn0mWSbAFL3JzTl/NFnpaZpaA5uDYNlzn66mjU=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyzs49jn63hqT2w6mV2wQyrOWY+nz1vMK+L23Z96sFn5
 rq+X/d+6yhlYRDjYpAVU2Tp+H8jxCfk26dlcVp9MHNYmUCGMHBxCsBEWjcz/E+8+2d7lcqjmPdX
 HxhmvJ1dbHRHxYJ/wuajN0KEY+4qztZlZJg3q/O8yANjNvXY/kViXK7diRdt1ghbOAku1ooOfbZ
 DmgEA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btrfs_setattr() changes the size with btrfs_setsize() first, then calls
setattr_copy() and btrfs_dirty_inode() to record the new times and
the new mode. When the truncate was done by a caller without CAP_FSETID,
the new mode has the setuid and setgid bits cleared. btrfs_dirty_inode()
joins a transaction and updates the delayed inode. If the delayed inode
was flushed after the size change, that update reserves metadata and
enforces the qgroup limit, and so does the retry with
btrfs_start_transaction(). Near the limit, the truncate then returns
-EDQUOT although the size change was done, and the new times and
the cleared setuid and setgid bits stay only in memory until the next
inode update. If the inode is evicted before that, the bits come back.

After a truncate, let the retry use
btrfs_start_transaction_fallback_global_rsv(), which does not enforce
qgroup limits and falls back to the global reserve, as unlink does.
Updating one inode item after a truncate has a bounded cost, and failing
it leaves the inode in a worse state than going over the limit by one
inode update. Do the same for a truncate to the size the file already
has, because it drops the blocks preallocated past EOF and clears
the setuid and setgid bits too.

For a file with an access ACL, btrfs_setattr() then calls
posix_acl_chmod(). That calls btrfs_set_acl(), which starts
a transaction of its own and can fail on the limit in the same way.
The ACL holds only the read, write and execute bits of the mode, and
a truncate changes the mode only to clear the setuid and setgid bits.
So after a truncate, skip posix_acl_chmod() when the read, write and
execute bits did not change. nfsd sends the size in a setattr call
of its own, and ksmbd and the truncate system calls go through
do_truncate(), so none of them combines a size change with a change
of those bits.

Cc: stable@vger.kernel.org # 5.11+
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/inode.c | 40 +++++++++++++++++++++++++++++++++-------
 1 file changed, 33 insertions(+), 7 deletions(-)

diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index 3fca15284b3..71ec6f832b2 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -401,7 +401,7 @@ static inline void btrfs_cleanup_ordered_extents(struct btrfs_inode *inode,
 	return btrfs_mark_ordered_io_finished(inode, offset, bytes, false);
 }
 
-static int btrfs_dirty_inode(struct btrfs_inode *inode);
+static int btrfs_dirty_inode(struct btrfs_inode *inode, bool global_rsv);
 
 static int btrfs_init_inode_security(struct btrfs_trans_handle *trans,
 				     struct btrfs_new_inode_args *args)
@@ -5485,6 +5485,9 @@ static int btrfs_setattr(const struct mnt_idmap *idmap, struct dentry *dentry,
 {
 	struct inode *inode = d_inode(dentry);
 	struct btrfs_root *root = BTRFS_I(inode)->root;
+	umode_t old_mode = inode->i_mode;
+	bool update_acl = attr->ia_valid & ATTR_MODE;
+	bool truncated = false;
 	int ret;
 
 	if (btrfs_root_readonly(root))
@@ -5498,14 +5501,30 @@ static int btrfs_setattr(const struct mnt_idmap *idmap, struct dentry *dentry,
 		ret = btrfs_setsize(inode, attr);
 		if (ret)
 			return ret;
+		truncated = true;
 	}
 
 	if (attr->ia_valid) {
 		setattr_copy(idmap, inode, attr);
 		inode_inc_iversion(inode);
-		ret = btrfs_dirty_inode(BTRFS_I(inode));
+		/*
+		 * The truncate is already done, so failing now would return an
+		 * error for a truncate that happened, and lose the new times
+		 * and the cleared setuid and setgid bits on disk. One to the
+		 * same size counts too, it drops the extents past EOF.
+		 */
+		ret = btrfs_dirty_inode(BTRFS_I(inode), truncated);
+
+		/*
+		 * A truncate changes the mode only to clear the setuid and
+		 * setgid bits, and the ACL does not hold those.  Updating it
+		 * anyway would start a transaction that can fail on the qgroup
+		 * limit after the truncate is done.
+		 */
+		if (truncated && !((inode->i_mode ^ old_mode) & S_IRWXUGO))
+			update_acl = false;
 
-		if (!ret && attr->ia_valid & ATTR_MODE)
+		if (!ret && update_acl)
 			ret = posix_acl_chmod(idmap, dentry, inode->i_mode);
 	}
 
@@ -6442,7 +6461,7 @@ static int btrfs_real_readdir(struct file *file, struct dir_context *ctx)
  * FIXME, needs more benchmarking...there are no reasons other than performance
  * to keep or drop this code.
  */
-static int btrfs_dirty_inode(struct btrfs_inode *inode)
+static int btrfs_dirty_inode(struct btrfs_inode *inode, bool global_rsv)
 {
 	struct btrfs_root *root = inode->root;
 	struct btrfs_fs_info *fs_info = root->fs_info;
@@ -6458,9 +6477,16 @@ static int btrfs_dirty_inode(struct btrfs_inode *inode)
 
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
 
@@ -6491,7 +6517,7 @@ static int btrfs_update_time(struct inode *inode, enum fs_update_time type,
 	dirty = inode_update_time(inode, type, flags);
 	if (dirty <= 0)
 		return dirty;
-	return btrfs_dirty_inode(BTRFS_I(inode));
+	return btrfs_dirty_inode(BTRFS_I(inode), false);
 }
 
 /*

-- 
2.98.0

