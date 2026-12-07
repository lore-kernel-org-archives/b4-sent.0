From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Sun, 06 Dec 2026 21:39:34 -0600
Subject: [PATCH] ocfs2: respect the destination layout when remapping
 inline data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-kbug-l1981-v1-1-88598e038644@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHUqFmsC/yXMTQ5AMBBA4avIrDXp1E/KVcSCGgyCtIhE3F2x/
 BbvXeDIMjnIgwssHex4mT0wDMD01dyR4MYblFQpKpmKsd47MWGmUVTGJFrJSMctgg9WSy2f36w
 of7u9Hshs7wHu+wEQgkRNbgAAAA==
X-Change-ID: 20261206-kbug-l1981-acc5820384f1
To: Mark Fasheh <mark@fasheh.com>, Joel Becker <jlbec@evilplan.org>, 
 Joseph Qi <joseph.qi@linux.alibaba.com>
Cc: Heming Zhao <heming.zhao@suse.com>, 
 "Darrick J. Wong" <djwong@kernel.org>, ocfs2-devel@lists.linux.dev, 
 stable@vger.kernel.org, Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796614773; l=5235;
 i=anhnh.4work@gmail.com; s=20261127; h=from:subject:message-id;
 bh=q9qXnQIHsHsF1hV3c+sf4AJ69qYs5kZk9kuhxuiFeeo=;
 b=NJ8+XhFeEP1aj31ETSXuhlAcsa1dobw1f8+a6j/2Vfyn/vjNsJJKWBnzScfGjbJ/+AmmtUMfi
 EbInnQQlIjbA6zsZ5tq7dXXaSgw8YW54JYQZp3iskUC+kiKnGJhRIWc
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=9NJ/0SKqaFZmt1/I5XY11TZSNY2ys6RWB3gvqzrLHmI=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261127 with auth_id=1662
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A whole-file remap from an inline-data file calls
ocfs2_duplicate_inline_data() on the existing destination. That helper
is meant for a new reflink target. It sets id_count to the source's
value and copies id_count bytes. If the destination has inline xattrs
and the source has none, the destination loses them and is left with an
id_count above its limit. If the destination has allocated clusters,
its extent list is overwritten.

On a default mkfs.ocfs2 volume, a plain cp of a 12-byte file into a
directory with a default ACL succeeds. After a remount, the copy fails
validation and the volume goes read-only:

  Invalid dinode #17944: inline data id_count 3896 exceeds max 3640

Copy only i_size bytes and keep the destination's id_count. If the
destination is not inline-data and has no clusters, make it inline
first. If the data does not fit or the destination has clusters, return
-EOPNOTSUPP and do not log it as an error.

Found by a static analysis tool.

Fixes: 29ac8e856cb3 ("ocfs2: implement the VFS clone_range, copy_range, and dedupe_range features")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Tested in QEMU on 292ac9b693fa (x86_64 defconfig + CONFIG_OCFS2_FS=y),
"mkfs.ocfs2 -M local" with default features and mount options, as uid
1000, cp from coreutils 9.4.

Before: the case above. Also: a clone over a file with a user xattr
drops the xattr; a 3800-byte source puts file data in the xattr header;
a clone over a 3-byte file that has a cluster leaks the cluster. Each
ends with the volume read-only.

After: xattrs and ACLs are kept and fsck.ocfs2 -fn is clean. If the data
does not fit or the destination has clusters, the clone gets -EOPNOTSUPP
and plain cp falls back to a normal copy. Clones with no xattrs, onto a
truncated file and onto a hole-only file still work.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/ocfs2/file.o
  fs/ocfs2/refcounttree.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/ocfs2/file.c         |  3 ++-
 fs/ocfs2/refcounttree.c | 52 +++++++++++++++++++++++++++++++++++++++++++++++--
 2 files changed, 52 insertions(+), 3 deletions(-)

diff --git a/fs/ocfs2/file.c b/fs/ocfs2/file.c
index 82c88fa8e98f..698aace25987 100644
--- a/fs/ocfs2/file.c
+++ b/fs/ocfs2/file.c
@@ -2792,7 +2792,8 @@ static loff_t ocfs2_remap_file_range(struct file *file_in, loff_t pos_in,
 		up_write(&OCFS2_I(inode_out)->ip_alloc_sem);
 	if (remapped < 0) {
 		ret = remapped;
-		mlog_errno(ret);
+		if (ret != -EOPNOTSUPP)
+			mlog_errno(ret);
 		goto out_unlock;
 	}
 
diff --git a/fs/ocfs2/refcounttree.c b/fs/ocfs2/refcounttree.c
index 4f13b5a6faa7..385b3522f62e 100644
--- a/fs/ocfs2/refcounttree.c
+++ b/fs/ocfs2/refcounttree.c
@@ -4654,6 +4654,54 @@ static loff_t ocfs2_reflink_remap_extent(struct inode *s_inode,
 	return remapped_bytes > 0 ? remapped_bytes : ret;
 }
 
+/* Copy inline data to t_inode, which keeps its own layout. */
+static int ocfs2_remap_inline_data(struct buffer_head *s_bh,
+				   struct inode *t_inode,
+				   struct buffer_head *t_bh,
+				   loff_t len)
+{
+	int ret;
+	handle_t *handle;
+	struct ocfs2_super *osb = OCFS2_SB(t_inode->i_sb);
+	struct ocfs2_inode_info *t_oi = OCFS2_I(t_inode);
+	struct ocfs2_dinode *s_di = (struct ocfs2_dinode *)s_bh->b_data;
+	struct ocfs2_dinode *t_di = (struct ocfs2_dinode *)t_bh->b_data;
+	bool t_inline = t_oi->ip_dyn_features & OCFS2_INLINE_DATA_FL;
+
+	if (t_inline) {
+		if (len > le16_to_cpu(t_di->id2.i_data.id_count))
+			return -EOPNOTSUPP;
+	} else if (t_oi->ip_clusters != 0 ||
+		   len > ocfs2_max_inline_data_with_xattr(t_inode->i_sb, t_di)) {
+		return -EOPNOTSUPP;
+	}
+
+	handle = ocfs2_start_trans(osb, OCFS2_INODE_UPDATE_CREDITS);
+	if (IS_ERR(handle)) {
+		ret = PTR_ERR(handle);
+		mlog_errno(ret);
+		goto out;
+	}
+
+	ret = ocfs2_journal_access_di(handle, INODE_CACHE(t_inode), t_bh,
+				      OCFS2_JOURNAL_ACCESS_WRITE);
+	if (ret) {
+		mlog_errno(ret);
+		goto out_commit;
+	}
+
+	if (!t_inline)
+		ocfs2_set_inode_data_inline(t_inode, t_di);
+	memcpy(t_di->id2.i_data.id_data, s_di->id2.i_data.id_data, len);
+
+	ocfs2_journal_dirty(handle, t_bh);
+
+out_commit:
+	ocfs2_commit_trans(osb, handle);
+out:
+	return ret;
+}
+
 /* Set up refcount tree and remap s_inode to t_inode. */
 loff_t ocfs2_reflink_remap_blocks(struct inode *s_inode,
 				  struct buffer_head *s_bh,
@@ -4681,8 +4729,8 @@ loff_t ocfs2_reflink_remap_blocks(struct inode *s_inode,
 	if (pos_in == pos_out && pos_in == 0 && len == i_size_read(s_inode) &&
 	    i_size_read(t_inode) <= len &&
 	    (OCFS2_I(s_inode)->ip_dyn_features & OCFS2_INLINE_DATA_FL)) {
-		ret = ocfs2_duplicate_inline_data(s_inode, s_bh, t_inode, t_bh);
-		if (ret)
+		ret = ocfs2_remap_inline_data(s_bh, t_inode, t_bh, len);
+		if (ret && ret != -EOPNOTSUPP)
 			mlog_errno(ret);
 		goto out;
 	}

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261206-kbug-l1981-acc5820384f1

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

