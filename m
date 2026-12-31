From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 20:21:36 +0100
Subject: [PATCH v8 7/9] ntfs: keep the error when an index block cannot be
 read
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ntfs-metadata-folio-nofs-v8-7-03cc4734122a@proton.me>
References: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
In-Reply-To: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=11599;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=cyVCulHAtexMo1QTup+ric+woHMCh/uFRkqdTVeBUaI=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyz1dbdc7pv3Q7xZ3ojsd3XXurCzaufzTbphQR36fw4Y
 2KdPu10RykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACZynoPhn1WTlt+1pcIVju2z
 ZblW5t28rtX3/+KcjxoXji9US/mUc4Phf3bWeea7q964uQh84Kg4elZr80Of1l+3FZ/+PNJ+bME
 LYz4A
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The index code turns some errors into others. When readdir runs out
of memory while it reads a block, looks up $INDEX_ROOT or opens
$INDEX_ALLOCATION, it gets -EIO or -EINVAL, and an index that is too
deep gives -EOPNOTSUPP. Since the previous patch, readdir returns them
to user space. Without commit befa16242b8f ("ntfs: validate index entry
node flags and VCN bounds"), a child pointer in a leaf also gives
-EAGAIN, which means "descend" between two functions there.

For these cases, return -ENOMEM when there is no memory, and -EIO
for a damaged index.

Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c   |   6 +--
 fs/ntfs/index.c | 125 ++++++++++++++++++++++++++++++--------------------------
 fs/ntfs/index.h |   2 +-
 3 files changed, 69 insertions(+), 64 deletions(-)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index 10e9d7aa846..f397f8b485b 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -905,11 +905,9 @@ static int ntfs_readdir_fill(struct file *file, const struct dir_context *actor,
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
index 394e5c31609..9cdb262a6aa 100644
--- a/fs/ntfs/index.c
+++ b/fs/ntfs/index.c
@@ -109,9 +109,10 @@ static s64 ntfs_ib_pos_to_vcn(struct ntfs_index_context *icx, s64 pos)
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
@@ -658,39 +659,43 @@ int ntfs_index_root_inconsistent(struct ntfs_volume *vol,
 					      inum);
 }
 
+/* Return the index root, ERR_PTR(-ENOMEM), or ERR_PTR(-EIO). */
 static struct index_root *ntfs_ir_lookup(struct ntfs_inode *ni, __le16 *name,
 		u32 name_len, struct ntfs_attr_search_ctx **ctx)
 {
 	struct attr_record *a;
-	struct index_root *ir = NULL;
+	int err;
 
 	ntfs_debug("Entering\n");
 	*ctx = ntfs_attr_get_search_ctx(ni, NULL);
 	if (IS_ERR(*ctx)) {
 		ntfs_error(ni->vol->sb, "%s, Failed to get search context", __func__);
+		err = PTR_ERR(*ctx) == -ENOMEM ? -ENOMEM : -EIO;
 		*ctx = NULL;
-		return NULL;
+		return ERR_PTR(err);
 	}
 
-	if (ntfs_attr_lookup(AT_INDEX_ROOT, name, name_len, CASE_SENSITIVE,
-				0, NULL, 0, *ctx)) {
+	err = ntfs_attr_lookup(AT_INDEX_ROOT, name, name_len, CASE_SENSITIVE,
+			       0, NULL, 0, *ctx);
+	if (err) {
 		ntfs_error(ni->vol->sb, "Failed to lookup $INDEX_ROOT");
+		if (err != -ENOMEM)
+			err = -EIO;
 		goto err_out;
 	}
 
 	a = (*ctx)->attr;
 	if (a->non_resident) {
 		ntfs_error(ni->vol->sb, "Non-resident $INDEX_ROOT detected");
+		err = -EIO;
 		goto err_out;
 	}
 
-	ir = (struct index_root *)((char *)a + le16_to_cpu(a->data.resident.value_offset));
+	return (struct index_root *)((char *)a + le16_to_cpu(a->data.resident.value_offset));
 err_out:
-	if (!ir) {
-		ntfs_attr_put_search_ctx(*ctx);
-		*ctx = NULL;
-	}
-	return ir;
+	ntfs_attr_put_search_ctx(*ctx);
+	*ctx = NULL;
+	return ERR_PTR(err);
 }
 
 static struct index_root *ntfs_ir_lookup2(struct ntfs_inode *ni, __le16 *name, u32 len)
@@ -699,8 +704,9 @@ static struct index_root *ntfs_ir_lookup2(struct ntfs_inode *ni, __le16 *name, u
 	struct index_root *ir;
 
 	ir = ntfs_ir_lookup(ni, name, len, &ctx);
-	if (ir)
-		ntfs_attr_put_search_ctx(ctx);
+	if (IS_ERR(ir))
+		return NULL;
+	ntfs_attr_put_search_ctx(ctx);
 	return ir;
 }
 
@@ -712,8 +718,8 @@ static int ntfs_ir_move_to_base(struct ntfs_index_context *icx)
 	int ret = 0;
 
 	ir = ntfs_ir_lookup(icx->idx_ni, icx->name, icx->name_len, &ctx);
-	if (!ir)
-		return -ENOENT;
+	if (IS_ERR(ir))
+		return PTR_ERR(ir);
 
 	if (ctx->ntfs_ino->mft_no != icx->idx_ni->mft_no) {
 		ret = ntfs_attr_record_move_to(ctx, icx->idx_ni);
@@ -818,19 +824,21 @@ static int ntfs_ie_lookup(const void *key, const u32 key_len,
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
@@ -847,12 +855,12 @@ static int ntfs_ib_read(struct ntfs_index_context *icx, s64 vcn, struct index_bl
 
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
@@ -867,7 +875,7 @@ static int ntfs_icx_parent_inc(struct ntfs_index_context *icx)
 {
 	if (icx->pindex >= MAX_PARENT_VCN - 1) {
 		ntfs_error(icx->idx_ni->vol->sb, "Index is over %d level deep", MAX_PARENT_VCN);
-		return -EOPNOTSUPP;
+		return -EIO;
 	}
 	icx->pindex++;
 	return 0;
@@ -934,8 +942,8 @@ int ntfs_index_lookup(const void *key, const u32 key_len, struct ntfs_index_cont
 	}
 
 	ir = ntfs_ir_lookup(ni, icx->name, icx->name_len, &icx->actx);
-	if (!ir)
-		return -EIO;
+	if (IS_ERR(ir))
+		return PTR_ERR(ir);
 
 	a = icx->actx->attr;
 	if (ntfs_index_root_inconsistent(ni->vol, a, ir, ni->mft_no)) {
@@ -1017,11 +1025,9 @@ int ntfs_index_lookup(const void *key, const u32 key_len, struct ntfs_index_cont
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
@@ -1039,10 +1045,9 @@ int ntfs_index_lookup(const void *key, const u32 key_len, struct ntfs_index_cont
 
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
@@ -1058,6 +1063,7 @@ int ntfs_index_lookup(const void *key, const u32 key_len, struct ntfs_index_cont
 		ntfs_error(icx->idx_ni->vol->sb,
 			"Index entry with child node found in a leaf node in inode 0x%llx.\n",
 			(unsigned long long)ni->mft_no);
+		err = -EIO;
 		goto err_out;
 	}
 
@@ -1417,11 +1423,7 @@ static int ntfs_ia_add(struct ntfs_index_context *icx)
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
@@ -1475,8 +1477,8 @@ static int ntfs_ir_reparent(struct ntfs_index_context *icx)
 
 retry:
 	ir = ntfs_ir_lookup(icx->idx_ni, icx->name, icx->name_len, &ctx);
-	if (!ir) {
-		ret = -ENOENT;
+	if (IS_ERR(ir)) {
+		ret = PTR_ERR(ir);
 		goto clear_bmp;
 	}
 
@@ -2095,9 +2097,9 @@ static int ntfs_index_rm_node(struct ntfs_index_context *icx)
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
@@ -2311,12 +2313,12 @@ struct index_entry *ntfs_index_walk_down(struct index_entry *ie, struct ntfs_ind
 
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
@@ -2333,6 +2335,7 @@ static struct index_entry *ntfs_index_walk_up(struct index_entry *ie,
 {
 	struct index_entry *entry = ie;
 	s64 vcn;
+	int err;
 
 	if (ictx->pindex <= 0)
 		return NULL;
@@ -2349,21 +2352,24 @@ static struct index_entry *ntfs_index_walk_up(struct index_entry *ie,
 				ntfs_attr_put_search_ctx(ictx->actx);
 			ictx->ir = ntfs_ir_lookup(ictx->idx_ni, ictx->name,
 						  ictx->name_len, &ictx->actx);
-			if (ictx->ir)
+			if (!IS_ERR(ictx->ir)) {
 				entry = ntfs_ie_get_by_pos(
 					&ictx->ir->index,
 					ictx->parent_pos[ictx->pindex]);
-			else
-				entry = ERR_PTR(-EIO);
+			} else {
+				entry = ERR_CAST(ictx->ir);
+				ictx->ir = NULL;
+			}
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
@@ -2422,9 +2428,10 @@ struct index_entry *ntfs_index_next(struct index_entry *ie, struct ntfs_index_co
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
2.98.0

