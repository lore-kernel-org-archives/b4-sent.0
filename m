From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:37:23 +0100
Subject: [PATCH v7 7/9] ntfs: keep the error when an index block cannot be
 read
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-ntfs-metadata-folio-nofs-v7-7-7b0302ea8641@proton.me>
References: <20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me>
In-Reply-To: <20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=8169;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=yv67SHGSV/jxNyXeyVyeP1jbBh/ue8yxlkbVfecyADw=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5XaJb4L2zhTPVNkkrrjhU4tudIsvzwrfr8nzwowWM
 FudO2HfUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgIn4SzIyrF8UtFLZMiIjZvf/
 dZ1PRNzLrcKuL1kuJLnoY8eHJzrzOhj+exxQWugynbW551uT1pvtE7h23spqLGj2vbEqs2Itl3c
 oDwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The index code turns some errors into others. An allocation failure
while a block is read or $INDEX_ALLOCATION is opened becomes -EIO,
-EINVAL or -ENOENT, an index that is too deep gives -EOPNOTSUPP,
and a child pointer in a leaf gives -EAGAIN, which means "descend"
between two functions there. Since the previous patch, readdir returns
them to user space.

For these cases, return -ENOMEM when there is no memory, and -EIO
for a damaged index.

Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c   |  6 ++---
 fs/ntfs/index.c | 76 ++++++++++++++++++++++++++++-----------------------------
 fs/ntfs/index.h |  2 +-
 3 files changed, 41 insertions(+), 43 deletions(-)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index 801368e9be6..fb2a7762f22 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -906,11 +906,9 @@ static int ntfs_readdir_fill(struct file *file, const struct dir_context *actor,
 			le32_to_cpu(ir->index.entries_offset));
 
 	if (next->flags & INDEX_ENTRY_NODE) {
-		ictx->ia_ni = ntfs_ia_open(ictx, ictx->idx_ni);
-		if (!ictx->ia_ni) {
-			err = -EINVAL;
+		err = ntfs_ia_open(ictx);
+		if (err)
 			goto out;
-		}
 
 		err = ntfs_ia_blocks_readahead(ictx->ia_ni, actor->pos);
 		if (err)
diff --git a/fs/ntfs/index.c b/fs/ntfs/index.c
index 179097966de..c9343bf113d 100644
--- a/fs/ntfs/index.c
+++ b/fs/ntfs/index.c
@@ -105,9 +105,10 @@ static s64 ntfs_ib_pos_to_vcn(struct ntfs_index_context *icx, s64 pos)
 static int ntfs_icx_ia_ensure(struct ntfs_index_context *icx)
 {
 	if (!icx->ia_ni) {
-		icx->ia_ni = ntfs_ia_open(icx, icx->idx_ni);
-		if (!icx->ia_ni)
-			return -EIO;
+		int err = ntfs_ia_open(icx);
+
+		if (err)
+			return err;
 	}
 	/* Without $INDEX_ALLOCATION the index inode is an empty resident stub. */
 	if (!NInoNonResident(icx->ia_ni))
@@ -806,19 +807,21 @@ static int ntfs_ie_lookup(const void *key, const u32 key_len,
 	return -EAGAIN;
 }
 
-struct ntfs_inode *ntfs_ia_open(struct ntfs_index_context *icx, struct ntfs_inode *ni)
+/* Set icx->ia_ni. Return 0, -ENOMEM, or -EIO. */
+int ntfs_ia_open(struct ntfs_index_context *icx)
 {
 	struct inode *ia_vi;
 
-	ia_vi = ntfs_index_iget(VFS_I(ni), icx->name, icx->name_len);
+	ia_vi = ntfs_index_iget(VFS_I(icx->idx_ni), icx->name, icx->name_len);
 	if (IS_ERR(ia_vi)) {
 		ntfs_error(icx->idx_ni->vol->sb,
 				"Failed to open index allocation of inode %llu",
-				(unsigned long long)ni->mft_no);
-		return NULL;
+				(unsigned long long)icx->idx_ni->mft_no);
+		return PTR_ERR(ia_vi) == -ENOMEM ? -ENOMEM : -EIO;
 	}
 
-	return NTFS_I(ia_vi);
+	icx->ia_ni = NTFS_I(ia_vi);
+	return 0;
 }
 
 static int ntfs_ib_read(struct ntfs_index_context *icx, s64 vcn, struct index_block *dst)
@@ -835,12 +838,12 @@ static int ntfs_ib_read(struct ntfs_index_context *icx, s64 vcn, struct index_bl
 
 	ret = ntfs_inode_attr_pread(VFS_I(icx->ia_ni), pos, icx->block_size, (u8 *)dst);
 	if (ret != icx->block_size) {
-		if (ret == -1)
+		if (ret < 0)
 			ntfs_error(icx->idx_ni->vol->sb, "Failed to read index block");
 		else
 			ntfs_error(icx->idx_ni->vol->sb,
 				"Failed to read full index block at %lld\n", pos);
-		return -EIO;
+		return ret == -ENOMEM ? -ENOMEM : -EIO;
 	}
 
 	post_read_mst_fixup((struct ntfs_record *)((u8 *)dst), icx->block_size);
@@ -855,7 +858,7 @@ static int ntfs_icx_parent_inc(struct ntfs_index_context *icx)
 {
 	if (icx->pindex >= MAX_PARENT_VCN - 1) {
 		ntfs_error(icx->idx_ni->vol->sb, "Index is over %d level deep", MAX_PARENT_VCN);
-		return -EOPNOTSUPP;
+		return -EIO;
 	}
 	icx->pindex++;
 	return 0;
@@ -959,11 +962,9 @@ int ntfs_index_lookup(const void *key, const u32 key_len, struct ntfs_index_cont
 	}
 
 	/* Child node present, descend into it. */
-	icx->ia_ni = ntfs_ia_open(icx, ni);
-	if (!icx->ia_ni) {
-		err = -EIO;
+	err = ntfs_ia_open(icx);
+	if (err)
 		goto err_out;
-	}
 
 	ib = kvzalloc(icx->block_size, GFP_NOFS);
 	if (!ib) {
@@ -981,10 +982,9 @@ int ntfs_index_lookup(const void *key, const u32 key_len, struct ntfs_index_cont
 
 	ntfs_debug("Descend into node with s64 %lld.\n", vcn);
 
-	if (ntfs_ib_read(icx, vcn, ib)) {
-		err = -EIO;
+	err = ntfs_ib_read(icx, vcn, ib);
+	if (err)
 		goto err_out;
-	}
 	err = ntfs_ie_lookup(key, key_len, icx, &ib->index, &vcn, &ie);
 	if (err != -EAGAIN) {
 		if (err == -EINVAL || err == -ERANGE)
@@ -1000,6 +1000,7 @@ int ntfs_index_lookup(const void *key, const u32 key_len, struct ntfs_index_cont
 		ntfs_error(icx->idx_ni->vol->sb,
 			"Index entry with child node found in a leaf node in inode 0x%llx.\n",
 			(unsigned long long)ni->mft_no);
+		err = -EIO;
 		goto err_out;
 	}
 
@@ -1359,11 +1360,7 @@ static int ntfs_ia_add(struct ntfs_index_context *icx)
 		}
 	}
 
-	icx->ia_ni = ntfs_ia_open(icx, icx->idx_ni);
-	if (!icx->ia_ni)
-		return -ENOENT;
-
-	return 0;
+	return ntfs_ia_open(icx);
 }
 
 static int ntfs_ir_reparent(struct ntfs_index_context *icx)
@@ -2037,9 +2034,9 @@ static int ntfs_index_rm_node(struct ntfs_index_context *icx)
 	ntfs_debug("Entering\n");
 
 	if (!icx->ia_ni) {
-		icx->ia_ni = ntfs_ia_open(icx, icx->idx_ni);
-		if (!icx->ia_ni)
-			return -EINVAL;
+		ret = ntfs_ia_open(icx);
+		if (ret)
+			return ret;
 	}
 
 	ib = kvzalloc(icx->block_size, GFP_NOFS);
@@ -2253,12 +2250,12 @@ struct index_entry *ntfs_index_walk_down(struct index_entry *ie, struct ntfs_ind
 
 		ictx->parent_pos[ictx->pindex] = 0;
 		ictx->parent_vcn[ictx->pindex] = vcn;
-		if (!ntfs_ib_read(ictx, vcn, ictx->ib)) {
-			ictx->entry = ntfs_ie_get_first(&ictx->ib->index);
-			entry = ictx->entry;
-		} else
-			entry = ERR_PTR(-EIO);
-	} while (!IS_ERR(entry) && (entry->flags & INDEX_ENTRY_NODE));
+		err = ntfs_ib_read(ictx, vcn, ictx->ib);
+		if (err)
+			return ERR_PTR(err);
+		ictx->entry = ntfs_ie_get_first(&ictx->ib->index);
+		entry = ictx->entry;
+	} while (entry->flags & INDEX_ENTRY_NODE);
 
 	return entry;
 }
@@ -2275,6 +2272,7 @@ static struct index_entry *ntfs_index_walk_up(struct index_entry *ie,
 {
 	struct index_entry *entry = ie;
 	s64 vcn;
+	int err;
 
 	if (ictx->pindex <= 0)
 		return NULL;
@@ -2300,12 +2298,13 @@ static struct index_entry *ntfs_index_walk_up(struct index_entry *ie,
 		} else {
 			/* up into non-root node */
 			vcn = ictx->parent_vcn[ictx->pindex];
-			if (!ntfs_ib_read(ictx, vcn, ictx->ib)) {
+			err = ntfs_ib_read(ictx, vcn, ictx->ib);
+			if (!err)
 				entry = ntfs_ie_get_by_pos(
 					&ictx->ib->index,
 					ictx->parent_pos[ictx->pindex]);
-			} else
-				entry = ERR_PTR(-EIO);
+			else
+				entry = ERR_PTR(err);
 		}
 		ictx->entry = entry;
 	} while (!IS_ERR_OR_NULL(entry) && (ictx->pindex > 0) &&
@@ -2364,9 +2363,10 @@ struct index_entry *ntfs_index_next(struct index_entry *ie, struct ntfs_index_co
 		/* walk down if it has a subnode */
 		if (flags & INDEX_ENTRY_NODE) {
 			if (!ictx->ia_ni) {
-				ictx->ia_ni = ntfs_ia_open(ictx, ictx->idx_ni);
-				if (!ictx->ia_ni)
-					return ERR_PTR(-EIO);
+				int err = ntfs_ia_open(ictx);
+
+				if (err)
+					return ERR_PTR(err);
 			}
 
 			next = ntfs_index_walk_down(next, ictx);
diff --git a/fs/ntfs/index.h b/fs/ntfs/index.h
index bc2f1bbdfba..2911051d0a8 100644
--- a/fs/ntfs/index.h
+++ b/fs/ntfs/index.h
@@ -109,7 +109,7 @@ int ntfs_index_lookup(const void *key, const u32 key_len,
 void ntfs_index_entry_mark_dirty(struct ntfs_index_context *ictx);
 int ntfs_index_add_filename(struct ntfs_inode *ni, struct file_name_attr *fn, u64 mref);
 int ntfs_index_remove(struct ntfs_inode *ni, const void *key, const u32 keylen);
-struct ntfs_inode *ntfs_ia_open(struct ntfs_index_context *icx, struct ntfs_inode *ni);
+int ntfs_ia_open(struct ntfs_index_context *icx);
 struct index_entry *ntfs_index_walk_down(struct index_entry *ie, struct ntfs_index_context *ictx);
 struct index_entry *ntfs_index_next(struct index_entry *ie, struct ntfs_index_context *ictx);
 int ntfs_index_rm(struct ntfs_index_context *icx);

-- 
2.56.1

