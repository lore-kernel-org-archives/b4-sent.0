From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 08:05:06 +0100
Subject: [PATCH v3 5/5] ntfs: do not hold mrec_lock while readdir copies
 names to user space
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ntfs-metadata-folio-nofs-v3-5-4ba8d08cc8ed@proton.me>
References: <20261221-ntfs-metadata-folio-nofs-v3-0-4ba8d08cc8ed@proton.me>
In-Reply-To: <20261221-ntfs-metadata-folio-nofs-v3-0-4ba8d08cc8ed@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=16440;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=E3NrTnaKJOHRysmcC4oB5RUTli+M5eJxoAonagF3Ji4=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN8/NkeEyk/0revu74Qf20mLJMZe4S8Qf2d9fPWL9j/
 +NJf3kZOkpZGMS4GGTFFFk6/t8I8Qn59mlZnFYfzBxWJpAhDFycAjAR7nsMf8UT8zh33znWbJ4T
 UyKxk3H63VX66n9sPdkvsWpP25K8ToWRYe317rltD/bwhNkY7O3XVFOcqTRPeLnC1Gdhgf656RZ
 MPAA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_readdir() calls dir_emit() with the directory's mrec_lock held.
dir_emit() writes to the user buffer, which can fault. When the buffer
is a mapping of a file in the same directory, the fault takes
the mrec_lock of that file, while fsync() of the file holds that lock
and takes the directory's mrec_lock to update the index entry:

  getdents64()                       fsync()
  mutex_lock(directory mrec_lock)
                                     mutex_lock(file mrec_lock)
  dir_emit() -> page fault
    mutex_lock(file mrec_lock)
                                     mutex_lock(directory mrec_lock)

Both tasks then hang. The fault also takes the mmap_lock, which other
tasks hold while they allocate memory, and reclaim can take
the mrec_lock of a directory when it evicts a dirty inode.

Copy the index entries to a buffer of up to 32 KiB under the mrec_lock,
and convert and emit the names after dropping it. The d_type
of a reparse point needs the inode of the file, which must not be looked
up after the lock is dropped, when the file can be deleted. So find
it under the lock and keep it in the copy. One call returns at most
the names of one such buffer. When the user buffer or the copy is full,
save the key of the first entry left, so that the next call finds
it by an index lookup.

tests/ntfs_readdir_user_buffer.sh in linux-ntfs [1] hangs without this
change and passes with it.

The copy has a cost. Reading 20000 cached names takes 1.7 ms instead
of 1.1 ms with a 32 KiB user buffer, and 2.9 ms instead of 2.6 ms with
4 KiB.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c | 315 +++++++++++++++++++++++++++++++++++++---------------------
 1 file changed, 203 insertions(+), 112 deletions(-)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index 76a3d40bb8f..732cf2b5099 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -595,12 +595,37 @@ u64 ntfs_lookup_inode_by_name(struct ntfs_inode *dir_ni, const __le16 *uname,
 	goto err_out;
 }
 
+/* Is @ie an entry that readdir does not show? */
+static bool ntfs_ie_is_skipped(struct ntfs_volume *vol,
+			       const struct index_entry *ie)
+{
+	if (ie->key.file_name.file_name_type == FILE_NAME_DOS) {
+		ntfs_debug("Skipping DOS name space entry.");
+		return true;
+	}
+	if (MREF_LE(ie->data.dir.indexed_file) == FILE_root) {
+		ntfs_debug("Skipping root directory self reference entry.");
+		return true;
+	}
+	if (MREF_LE(ie->data.dir.indexed_file) < FILE_first_user &&
+			!NVolShowSystemFiles(vol)) {
+		ntfs_debug("Skipping system file.");
+		return true;
+	}
+	if (!NVolShowHiddenFiles(vol) &&
+	    (ie->key.file_name.file_attributes & FILE_ATTR_HIDDEN)) {
+		ntfs_debug("Skipping hidden file.");
+		return true;
+	}
+	return false;
+}
+
 /*
  * ntfs_filldir - ntfs specific filldir method
  * @vol:	current ntfs volume
  * @ndir:	ntfs inode of current directory
  * @ia_page:	page in which the index allocation buffer @ie is in resides
- * @ie:		current index entry
+ * @ie:		copy of the index entry, made by ntfs_readdir_fill()
  * @name:	buffer to use for the converted name
  * @actor:	what to feed the entries to
  *
@@ -615,6 +640,8 @@ u64 ntfs_lookup_inode_by_name(struct ntfs_inode *dir_ni, const __le16 *uname,
  * since ntfs_lookup() will lock the same page.  As an optimization, we do not
  * retake the lock if we are returning a non-zero value as ntfs_readdir()
  * would need to drop the lock immediately anyway.
+ *
+ * Return: 0 if the entry was skipped, 1 if @actor took it, -ENOSPC if not.
  */
 static inline int ntfs_filldir(struct ntfs_volume *vol,
 		struct ntfs_inode *ndir, struct page *ia_page, struct index_entry *ie,
@@ -623,27 +650,9 @@ static inline int ntfs_filldir(struct ntfs_volume *vol,
 	unsigned long mref;
 	int name_len;
 	unsigned int dt_type;
-	u8 name_type;
 
-	name_type = ie->key.file_name.file_name_type;
-	if (name_type == FILE_NAME_DOS) {
-		ntfs_debug("Skipping DOS name space entry.");
+	if (ntfs_ie_is_skipped(vol, ie))
 		return 0;
-	}
-	if (MREF_LE(ie->data.dir.indexed_file) == FILE_root) {
-		ntfs_debug("Skipping root directory self reference entry.");
-		return 0;
-	}
-	if (MREF_LE(ie->data.dir.indexed_file) < FILE_first_user &&
-			!NVolShowSystemFiles(vol)) {
-		ntfs_debug("Skipping system file.");
-		return 0;
-	}
-	if (!NVolShowHiddenFiles(vol) &&
-	    (ie->key.file_name.file_attributes & FILE_ATTR_HIDDEN)) {
-		ntfs_debug("Skipping hidden file.");
-		return 0;
-	}
 	name_len = ntfs_ucstonls(vol, (__le16 *)&ie->key.file_name.file_name,
 			ie->key.file_name.file_name_length, &name,
 			NTFS_MAX_NAME_LEN * NLS_MAX_CHARSET_SIZE + 1);
@@ -657,13 +666,7 @@ static inline int ntfs_filldir(struct ntfs_volume *vol,
 		return 0;
 	}
 	mref = MREF_LE(ie->data.dir.indexed_file);
-	if (ie->key.file_name.file_attributes & FILE_ATTR_REPARSE_POINT)
-		dt_type = ntfs_reparse_tag_dt_types(vol, mref);
-	else if (ie->key.file_name.file_attributes &
-			FILE_ATTR_DUP_FILE_NAME_INDEX_PRESENT)
-		dt_type = DT_DIR;
-	else
-		dt_type = DT_REG;
+	dt_type = le16_to_cpu(ie->reserved);
 
 	/*
 	 * Drop the page lock otherwise we deadlock with NFS when it calls
@@ -674,11 +677,26 @@ static inline int ntfs_filldir(struct ntfs_volume *vol,
 	ntfs_debug("Calling filldir for %s with len %i, fpos 0x%llx, inode 0x%lx, DT_%s.",
 		name, name_len, actor->pos, mref, dt_type == DT_DIR ? "DIR" : "REG");
 	if (!dir_emit(actor, name, name_len, mref, dt_type))
-		return 1;
+		return -ENOSPC;
 	/* Relock the page but not if we are aborting ->readdir. */
 	if (ia_page)
 		lock_page(ia_page);
-	return 0;
+	return 1;
+}
+
+static unsigned int ntfs_ie_dt_type(struct ntfs_volume *vol,
+				    const struct index_entry *ie)
+{
+	const struct file_name_attr *fn = &ie->key.file_name;
+
+	if (ntfs_ie_is_skipped(vol, ie))
+		return DT_UNKNOWN;
+	if (fn->file_attributes & FILE_ATTR_REPARSE_POINT)
+		return ntfs_reparse_tag_dt_types(vol,
+				MREF_LE(ie->data.dir.indexed_file));
+	if (fn->file_attributes & FILE_ATTR_DUP_FILE_NAME_INDEX_PRESENT)
+		return DT_DIR;
+	return DT_REG;
 }
 
 struct ntfs_file_private {
@@ -717,6 +735,16 @@ static void ntfs_insert_rb(struct ntfs_index_ra *nir, struct rb_root *root)
 	rb_insert_color(&nir->rb_node, root);
 }
 
+/* Remember @ie as the entry that the next readdir starts from. */
+static void ntfs_readdir_save_key(struct ntfs_file_private *private,
+				  const struct index_entry *ie)
+{
+	kfree(private->key);
+	private->key = kmemdup(&ie->key.file_name, le16_to_cpu(ie->key_length),
+			       GFP_KERNEL);
+	private->key_length = ie->key_length;
+}
+
 static int ntfs_ia_blocks_readahead(struct ntfs_inode *ia_ni, loff_t pos)
 {
 	unsigned long dir_start_index, dir_end_index;
@@ -744,7 +772,27 @@ static int ntfs_ia_blocks_readahead(struct ntfs_inode *ia_ni, loff_t pos)
 	return 0;
 }
 
-static int ntfs_readdir(struct file *file, struct dir_context *actor)
+#define NTFS_READDIR_MIN_BUF	SZ_4K
+#define NTFS_READDIR_MAX_BUF	SZ_32K
+
+/*
+ * ntfs_readdir_fill - copy index entries of a directory to a buffer
+ * @file:	open directory
+ * @ppos:	where to start, set to the position of the first entry copied
+ * @buf:	buffer to copy to
+ * @size:	size of @buf in bytes
+ *
+ * dir_emit() can fault on the user buffer. A fault takes the mmap_lock and,
+ * when the buffer maps a file, the mrec_lock of that file, and both are taken
+ * before the mrec_lock of a directory elsewhere. So only copy the entries under
+ * the mrec_lock, and let ntfs_readdir() emit them without it.
+ *
+ * The copies hold the d_type in their reserved field.
+ *
+ * Return: the number of bytes copied, or -ENOMEM. The private data of @file says
+ * where to continue after them, and whether that is the end of the directory.
+ */
+static int ntfs_readdir_fill(struct file *file, loff_t *ppos, u8 *buf, u32 size)
 {
 	struct inode *vdir = file_inode(file);
 	struct super_block *sb = vdir->i_sb;
@@ -752,64 +800,29 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	struct ntfs_volume *vol = NTFS_SB(sb);
 	struct ntfs_attr_search_ctx *ctx = NULL;
 	struct ntfs_index_context *ictx = NULL;
-	u8 *name;
 	struct index_root *ir;
 	struct index_entry *next = NULL;
-	struct ntfs_file_private *private = NULL;
-	int err = 0;
+	struct ntfs_file_private *private = file->private_data;
+	int err = 0, used = 0;
 	loff_t ie_pos = 2; /* initialize it with dot and dotdot size */
 	struct ntfs_index_ra *nir = NULL;
 	unsigned long index;
 	struct rb_root ra_root = RB_ROOT;
 	struct file_ra_state *ra;
 	unsigned int nofs_flags;
-
-	ntfs_debug("Entering for inode 0x%llx, fpos 0x%llx.",
-			ndir->mft_no, actor->pos);
-
-	if (file->private_data) {
-		private = file->private_data;
-
-		if (actor->pos != private->curr_pos) {
-			/*
-			 * If actor->pos is different from the previous passed
-			 * one, Discard the private->key and fill dirent buffer
-			 * with linear lookup.
-			 */
-			kfree(private->key);
-			private->key = NULL;
-			private->end_in_iterate = false;
-		} else if (private->end_in_iterate) {
-			kfree(private->key);
-			kfree(file->private_data);
-			file->private_data = NULL;
-			return 0;
-		}
-	}
-
-	/* Emulate . and .. for all directories. */
-	if (!dir_emit_dots(file, actor))
-		return 0;
-
-	/*
-	 * Allocate a buffer to store the current name being processed
-	 * converted to format determined by current NLS.
-	 */
-	name = kmalloc(NTFS_MAX_NAME_LEN * NLS_MAX_CHARSET_SIZE + 1, GFP_NOFS);
-	if (unlikely(!name))
-		return -ENOMEM;
+	struct index_entry *ie;
+	bool full = false;
+	u32 len;
 
 	mutex_lock_nested(&ndir->mrec_lock, NTFS_INODE_MUTEX_PARENT);
 	/*
 	 * Reclaim takes an mrec_lock when it evicts an inode whose mft record
 	 * is still dirty. Keep every allocation made under the lock out of the
-	 * filesystem, including those of the readahead below and of the page
-	 * faults when ntfs_filldir() copies names to the user buffer.
+	 * filesystem, including those of the readahead below.
 	 */
 	nofs_flags = memalloc_nofs_save();
 	ictx = ntfs_index_ctx_get(ndir, I30, 4);
 	if (!ictx) {
-		kfree(name);
 		memalloc_nofs_restore(nofs_flags);
 		mutex_unlock(&ndir->mrec_lock);
 		return -ENOMEM;
@@ -817,7 +830,6 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 
 	ra = kzalloc_obj(struct file_ra_state, GFP_NOFS);
 	if (!ra) {
-		kfree(name);
 		ntfs_index_ctx_put(ictx);
 		memalloc_nofs_restore(nofs_flags);
 		mutex_unlock(&ndir->mrec_lock);
@@ -854,8 +866,8 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 			 */
 			ie_pos = private->curr_pos;
 
-			if (actor->pos > vol->mft_record_size && ictx->ia_ni) {
-				err = ntfs_ia_blocks_readahead(ictx->ia_ni, actor->pos);
+			if (*ppos > vol->mft_record_size && ictx->ia_ni) {
+				err = ntfs_ia_blocks_readahead(ictx->ia_ni, *ppos);
 				if (err)
 					goto out;
 			}
@@ -925,7 +937,7 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 			goto out;
 		}
 
-		err = ntfs_ia_blocks_readahead(ictx->ia_ni, actor->pos);
+		err = ntfs_ia_blocks_readahead(ictx->ia_ni, *ppos);
 		if (err)
 			goto out;
 	}
@@ -950,12 +962,24 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 		if (!next)
 			break;
 nextdir:
-		if (ie_pos < actor->pos) {
-			ie_pos += le16_to_cpu(next->length);
+		len = le16_to_cpu(next->length);
+		if (ie_pos < *ppos) {
+			ie_pos += len;
 			continue;
 		}
 
-		actor->pos = ie_pos;
+		if (used + len > size) {
+			if (!used) {
+				err = -EIO;
+				goto out;
+			}
+			/* Without the key, the next call searches linearly. */
+			ntfs_readdir_save_key(private, next);
+			full = true;
+			break;
+		}
+		if (!used)
+			*ppos = ie_pos;
 
 		index = ntfs_mft_no_to_pidx(vol,
 				MREF_LE(next->data.dir.indexed_file));
@@ -1010,35 +1034,15 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 		}
 
 filldir:
-		/* Submit the name to the filldir callback. */
-		err = ntfs_filldir(vol, ndir, NULL, next, name, actor);
-		if (err) {
-			/*
-			 * Store index key value to file private_data to start
-			 * from current index offset on next round.
-			 */
-			private = file->private_data;
-			kfree(private->key);
-			private->key = kmemdup(&next->key.file_name,
-					le16_to_cpu(next->key_length),
-					GFP_KERNEL);
-			if (!private->key) {
-				err = -ENOMEM;
-				goto out;
-			}
-
-			private->key_length = next->key_length;
-			break;
-		}
-		ie_pos += le16_to_cpu(next->length);
+		ie = (struct index_entry *)(buf + used);
+		memcpy(ie, next, len);
+		ie->reserved = cpu_to_le16(ntfs_ie_dt_type(vol, next));
+		used += len;
+		ie_pos += len;
 	}
 
-	if (!err)
-		private->end_in_iterate = true;
-	else
-		err = 0;
-
-	private->curr_pos = actor->pos = ie_pos;
+	private->end_in_iterate = !full;
+	private->curr_pos = ie_pos;
 out:
 	while (!RB_EMPTY_ROOT(&ra_root)) {
 		struct ntfs_index_ra *cnir;
@@ -1053,19 +1057,106 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 		kfree(cnir);
 	}
 
-	if (err) {
-		if (private) {
-			private->curr_pos = actor->pos;
-			private->end_in_iterate = true;
-		}
-		err = 0;
+	if (err && private) {
+		private->curr_pos = used ? ie_pos : *ppos;
+		private->end_in_iterate = true;
 	}
 	ntfs_index_ctx_put(ictx);
-	kfree(name);
 	kfree(nir);
 	kfree(ra);
 	memalloc_nofs_restore(nofs_flags);
 	mutex_unlock(&ndir->mrec_lock);
+	return private ? used : -ENOMEM;
+}
+
+static int ntfs_readdir(struct file *file, struct dir_context *actor)
+{
+	struct ntfs_inode *ndir = NTFS_I(file_inode(file));
+	struct ntfs_file_private *private;
+	u32 size = NTFS_READDIR_MAX_BUF;
+	int err = 0, ret, used, i;
+	bool emitted = false;
+	u8 *name, *buf;
+
+	ntfs_debug("Entering for inode 0x%llx, fpos 0x%llx.",
+			ndir->mft_no, actor->pos);
+
+	if (file->private_data) {
+		private = file->private_data;
+
+		if (actor->pos != private->curr_pos) {
+			/*
+			 * If actor->pos is different from the previous passed
+			 * one, Discard the private->key and fill dirent buffer
+			 * with linear lookup.
+			 */
+			kfree(private->key);
+			private->key = NULL;
+			private->end_in_iterate = false;
+		} else if (private->end_in_iterate) {
+			kfree(private->key);
+			kfree(file->private_data);
+			file->private_data = NULL;
+			return 0;
+		}
+	}
+
+	/* Emulate . and .. for all directories. */
+	if (!dir_emit_dots(file, actor))
+		return 0;
+
+	/*
+	 * Allocate a buffer to store the current name being processed
+	 * converted to format determined by current NLS.
+	 */
+	name = kmalloc(NTFS_MAX_NAME_LEN * NLS_MAX_CHARSET_SIZE + 1, GFP_KERNEL);
+	/* An index entry is about three times as large as its struct dirent. */
+	if (actor->count > 0)
+		size = clamp(3ULL * actor->count, NTFS_READDIR_MIN_BUF,
+			     NTFS_READDIR_MAX_BUF);
+	buf = kvmalloc(size, GFP_KERNEL);
+	if (!name || !buf) {
+		err = -ENOMEM;
+		goto out;
+	}
+
+	do {
+		loff_t pos = actor->pos;
+
+		used = ntfs_readdir_fill(file, &pos, buf, size);
+		if (used < 0) {
+			err = used;
+			break;
+		}
+		private = file->private_data;
+
+		for (i = 0; i < used; ) {
+			struct index_entry *ie = (struct index_entry *)(buf + i);
+
+			actor->pos = pos;
+			ret = ntfs_filldir(ndir->vol, ndir, NULL, ie, name, actor);
+			if (ret < 0) {
+				/* The next call starts from this entry. */
+				ntfs_readdir_save_key(private, ie);
+				private->curr_pos = pos;
+				private->end_in_iterate = false;
+				goto out;
+			}
+			if (ret)
+				emitted = true;
+			pos += le16_to_cpu(ie->length);
+			i += le16_to_cpu(ie->length);
+		}
+		actor->pos = private->curr_pos;
+		/*
+		 * Return what fits in one buffer. Filling it again for a user
+		 * buffer that is nearly full costs more than the next call. But
+		 * go on if all entries were skipped: that is not the end.
+		 */
+	} while (!emitted && !private->end_in_iterate);
+out:
+	kvfree(buf);
+	kfree(name);
 	return err;
 }
 

-- 
2.56.1

