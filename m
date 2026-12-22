From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:37:21 +0100
Subject: [PATCH v7 5/9] ntfs: do not hold mrec_lock while readdir copies
 names to user space
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-ntfs-metadata-folio-nofs-v7-5-7b0302ea8641@proton.me>
References: <20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me>
In-Reply-To: <20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=17421;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=S1FExJmc2BQXasX/pCgwIoUzOJE7c/9LfdM9OK/Sr0c=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5XaM2xMOM/67sfDk3upLuhzvBLqjLBU3rVjh7xDTc
 nDqxPctHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZjIv3pGhg7hlC2txomruXLW
 1E19WNW8/+xaxSDbfO9ptn4+fALR3Az/66XL/BVUrj9qOBYq/SSyT+eJm0SdNVdmStC9+ltLTSt
 5AQ==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_readdir() calls dir_emit() with the directory's mrec_lock held.
When the user buffer is a mapping of a file in the same directory,
a fault on it can deadlock with fsync() of that file:

  getdents64()                       fsync()
  mutex_lock(directory mrec_lock)
                                     mutex_lock(file mrec_lock)
  dir_emit() -> page fault
    mutex_lock(file mrec_lock)
                                     mutex_lock(directory mrec_lock)

Copy the index entries to a buffer under the lock, and emit them after
dropping it. Repeat until dir_emit() stops or the directory ends,
because callers such as ksmbd's caseless lookup call iterate_dir() only
once. The buffer has 8 KiB at first, and up to 32 KiB if the caller has
room for the names. Entries that readdir does not show, such as DOS
names, do not take space in it.

Looking up the d_type of a reparse point moves out of the lock as well.
It needs the inode, whose eviction can take the directory's mrec_lock.
The directory's i_rwsem keeps the file from being deleted in between.

Continue after the entry that was returned last, instead of from
the next one, which may not be in the buffer. In a damaged index, that
lookup can lead to an earlier place, so check that every entry sorts
after it. The memory for its name is allocated up front, so that running
out of it cannot lose names.

Reading 20000 cached names takes 2.0 ms instead of 1.3 ms with a 32 KiB
user buffer, and 4.6 ms instead of 3.7 ms with 4 KiB. A small directory
takes less than 1 us more.

tests/ntfs_readdir_user_buffer.sh in linux-ntfs [1] hangs without this
change and passes with it.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c | 351 +++++++++++++++++++++++++++++++++++-----------------------
 1 file changed, 215 insertions(+), 136 deletions(-)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index c0853ae2136..de734a3d003 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -596,6 +596,31 @@ u64 ntfs_lookup_inode_by_name(struct ntfs_inode *dir_ni, const __le16 *uname,
 	goto err_out;
 }
 
+/* Does readdir leave out @ie, whatever its name is? */
+static bool ntfs_readdir_skips(struct ntfs_volume *vol,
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
@@ -624,27 +649,7 @@ static inline int ntfs_filldir(struct ntfs_volume *vol,
 	unsigned long mref;
 	int name_len;
 	unsigned int dt_type;
-	u8 name_type;
 
-	name_type = ie->key.file_name.file_name_type;
-	if (name_type == FILE_NAME_DOS) {
-		ntfs_debug("Skipping DOS name space entry.");
-		return 0;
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
@@ -683,10 +688,16 @@ static inline int ntfs_filldir(struct ntfs_volume *vol,
 }
 
 struct ntfs_file_private {
-	void *key;
-	__le16 key_length;
 	bool end_in_iterate;
 	loff_t curr_pos;
+	u32 key_length;
+	struct file_name_attr key;
+};
+
+/* An index entry in the buffer of ntfs_readdir(), and its position. */
+struct ntfs_readdir_entry {
+	loff_t pos;
+	struct index_entry ie;
 };
 
 struct ntfs_index_ra {
@@ -745,7 +756,22 @@ static int ntfs_ia_blocks_readahead(struct ntfs_inode *ia_ni, loff_t pos)
 	return 0;
 }
 
-static int ntfs_readdir(struct file *file, struct dir_context *actor)
+/*
+ * ntfs_readdir_fill - copy index entries of a directory to a buffer
+ * @file:	open directory
+ * @actor:	position to start at
+ * @buf:	buffer for struct ntfs_readdir_entry
+ * @size:	size of @buf
+ * @used:	number of bytes copied
+ * @readahead:	read ahead the rest of the index
+ *
+ * dir_emit() can fault on the user buffer. A fault takes the mmap_lock and,
+ * when the buffer maps a file, the mrec_lock of that file, and both are taken
+ * before the mrec_lock of a directory elsewhere. So only copy the entries under
+ * the mrec_lock, and let ntfs_readdir() emit them without it.
+ */
+static int ntfs_readdir_fill(struct file *file, const struct dir_context *actor,
+			     u8 *buf, int size, int *used, bool readahead)
 {
 	struct inode *vdir = file_inode(file);
 	struct super_block *sb = vdir->i_sb;
@@ -753,11 +779,11 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	struct ntfs_volume *vol = NTFS_SB(sb);
 	struct ntfs_attr_search_ctx *ctx = NULL;
 	struct ntfs_index_context *ictx = NULL;
-	u8 *name;
 	struct index_root *ir;
 	struct index_entry *next = NULL;
-	struct ntfs_file_private *private = NULL;
-	int err = 0;
+	struct ntfs_file_private *private = file->private_data;
+	int err = 0, len;
+	struct ntfs_readdir_entry *re;
 	loff_t ie_pos = 2; /* initialize it with dot and dotdot size */
 	struct ntfs_index_ra *nir = NULL;
 	unsigned long index;
@@ -765,52 +791,16 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	struct file_ra_state *ra;
 	unsigned int nofs_flags;
 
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
-
+	*used = 0;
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
@@ -818,7 +808,6 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 
 	ra = kzalloc_obj(struct file_ra_state, GFP_NOFS);
 	if (!ra) {
-		kfree(name);
 		ntfs_index_ctx_put(ictx);
 		memalloc_nofs_restore(nofs_flags);
 		mutex_unlock(&ndir->mrec_lock);
@@ -826,22 +815,21 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	}
 	file_ra_state_init(ra, vol->mft_ino->i_mapping);
 
-	if (private && private->key) {
+	if (private->key_length) {
 		/*
 		 * Find index witk private->key using ntfs_index_lookup()
 		 * instead of linear index lookup.
 		 */
-		err = ntfs_index_lookup(private->key,
-					le16_to_cpu(private->key_length),
+		err = ntfs_index_lookup(&private->key, private->key_length,
 					ictx);
 		if (!err || err == -ENOENT) {
 			next = ictx->entry;
 			/*
-			 * If the entry was deleted after the previous call,
-			 * this is the one that followed it, or the end of
+			 * Go on after the key. If its entry was deleted, this
+			 * is already the one that followed it, or the end of
 			 * an index block.
 			 */
-			if (next->flags & INDEX_ENTRY_END) {
+			if (!err || (next->flags & INDEX_ENTRY_END)) {
 				next = ntfs_index_next(next, ictx);
 				if (IS_ERR_OR_NULL(next)) {
 					err = next ? PTR_ERR(next) : -ENOENT;
@@ -855,7 +843,8 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 			 */
 			ie_pos = private->curr_pos;
 
-			if (actor->pos > vol->mft_record_size && ictx->ia_ni) {
+			if (readahead && actor->pos > vol->mft_record_size &&
+			    ictx->ia_ni) {
 				err = ntfs_ia_blocks_readahead(ictx->ia_ni, actor->pos);
 				if (err)
 					goto out;
@@ -865,13 +854,6 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 		} else {
 			goto out;
 		}
-	} else if (!private) {
-		private = kzalloc_obj(struct ntfs_file_private);
-		if (!private) {
-			err = -ENOMEM;
-			goto out;
-		}
-		file->private_data = private;
 	}
 
 	ctx = ntfs_attr_get_search_ctx(ndir, NULL);
@@ -955,8 +937,34 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 			ie_pos += le16_to_cpu(next->length);
 			continue;
 		}
+		if (ntfs_readdir_skips(vol, next)) {
+			ie_pos += le16_to_cpu(next->length);
+			continue;
+		}
 
-		actor->pos = ie_pos;
+		/*
+		 * In a damaged index, the lookup of the key can lead to an
+		 * earlier place. Going on from there would return the same
+		 * names again, maybe forever.
+		 */
+		if (private->key_length &&
+		    ntfs_collate(vol, COLLATION_FILE_NAME, &private->key,
+				 private->key_length, &next->key,
+				 le16_to_cpu(next->key_length)) >= 0) {
+			ntfs_error(sb, "Index of directory inode %llu is not sorted.",
+				   ndir->mft_no);
+			err = -EIO;
+			goto out;
+		}
+
+		len = ALIGN(offsetof(struct ntfs_readdir_entry, ie) +
+			    le16_to_cpu(next->length), __alignof__(*re));
+		if (len > size - *used) {
+			/* Not even one entry fits: its length is damaged. */
+			if (!*used)
+				err = -EIO;
+			goto out;
+		}
 
 		index = ntfs_mft_no_to_pidx(vol,
 				MREF_LE(next->data.dir.indexed_file));
@@ -1011,55 +1019,15 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 		}
 
 filldir:
-		/* Submit the name to the filldir callback. */
-		err = ntfs_filldir(vol, ndir, NULL, next, name, actor);
-		if (err) {
-			private = file->private_data;
-			/*
-			 * In a damaged index this key may not sort after the
-			 * one that this call started from. Looking it up would
-			 * then return the same names again, forever.
-			 */
-			if (private->key) {
-				int rc = ntfs_collate(vol, COLLATION_FILE_NAME,
-						      private->key,
-						      le16_to_cpu(private->key_length),
-						      &next->key,
-						      le16_to_cpu(next->key_length));
-
-				if (rc > 0 || (!rc && ie_pos > private->curr_pos)) {
-					ntfs_error(sb,
-						   "Index of directory inode %llu is not sorted.",
-						   ndir->mft_no);
-					err = 0;
-					break;
-				}
-			}
-			/*
-			 * Store index key value to file private_data to start
-			 * from current index offset on next round.
-			 */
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
+		re = (struct ntfs_readdir_entry *)(buf + *used);
+		re->pos = ie_pos;
+		memcpy(buf + *used + offsetof(struct ntfs_readdir_entry, ie),
+		       next, le16_to_cpu(next->length));
+		*used += len;
 		ie_pos += le16_to_cpu(next->length);
 	}
 
-	if (!err)
-		private->end_in_iterate = true;
-	else
-		err = 0;
-
-	private->curr_pos = actor->pos = ie_pos;
+	private->end_in_iterate = true;
 out:
 	while (!RB_EMPTY_ROOT(&ra_root)) {
 		struct ntfs_index_ra *cnir;
@@ -1075,14 +1043,10 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	}
 
 	if (err) {
-		if (private) {
-			private->curr_pos = actor->pos;
-			private->end_in_iterate = true;
-		}
+		private->end_in_iterate = true;
 		err = 0;
 	}
 	ntfs_index_ctx_put(ictx);
-	kfree(name);
 	kfree(nir);
 	kfree(ra);
 	memalloc_nofs_restore(nofs_flags);
@@ -1090,6 +1054,124 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	return err;
 }
 
+static int ntfs_readdir(struct file *file, struct dir_context *actor)
+{
+	struct ntfs_inode *ndir = NTFS_I(file_inode(file));
+	struct ntfs_file_private *private = file->private_data;
+	struct ntfs_readdir_entry *re, *last;
+	struct file_name_attr *fn;
+	int err, size = SZ_8K, limit, used, i;
+	bool stop = false, first = true;
+	u8 *name, *buf, *new_buf;
+
+	ntfs_debug("Entering for inode 0x%llx, fpos 0x%llx.",
+			ndir->mft_no, actor->pos);
+
+	if (private) {
+		if (actor->pos != private->curr_pos) {
+			/*
+			 * If actor->pos is different from the previous passed
+			 * one, Discard the private->key and fill dirent buffer
+			 * with linear lookup.
+			 */
+			private->key_length = 0;
+			private->end_in_iterate = false;
+		} else if (private->end_in_iterate) {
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
+	name = kmalloc(NTFS_MAX_NAME_LEN * NLS_MAX_CHARSET_SIZE + 1, GFP_NOFS);
+	if (unlikely(!name))
+		return -ENOMEM;
+
+	/* This is a large directory if an earlier call did not read all of it. */
+	if (private && private->key_length && actor->count > SZ_8K)
+		size = SZ_32K;
+	buf = kmalloc(size, GFP_KERNEL | __GFP_NORETRY | __GFP_NOWARN);
+	if (!buf) {
+		size = SZ_8K;
+		buf = kmalloc(size, GFP_KERNEL);
+	}
+	if (!buf) {
+		kfree(name);
+		return -ENOMEM;
+	}
+
+	if (!private) {
+		private = kzalloc_flex(*private, key.file_name, NTFS_MAX_NAME_LEN);
+		if (!private) {
+			err = -ENOMEM;
+			goto out;
+		}
+		file->private_data = private;
+	}
+
+	/* Some callers call only once, so go on until @actor stops or the end. */
+	while (1) {
+		/* An entry is up to five times as large as its struct dirent. */
+		limit = size;
+		if (actor->count > 0)
+			limit = min(5LL * actor->count + SZ_1K, size);
+		err = ntfs_readdir_fill(file, actor, buf, limit, &used, first);
+		first = false;
+
+		for (i = 0, last = NULL; i < used; last = re) {
+			re = (struct ntfs_readdir_entry *)(buf + i);
+			stop = ntfs_filldir(ndir->vol, ndir, NULL, &re->ie, name,
+					    actor);
+			if (stop) {
+				private->end_in_iterate = false;
+				break;
+			}
+			/* The end of the entry goes with the key, see below. */
+			actor->pos = re->pos + le16_to_cpu(re->ie.length);
+			i += ALIGN(offsetof(struct ntfs_readdir_entry, ie) +
+				   le16_to_cpu(re->ie.length), __alignof__(*re));
+		}
+
+		/* Go on after the last entry. */
+		if (last) {
+			fn = &last->ie.key.file_name;
+			private->key_length = struct_size(fn, file_name,
+							  fn->file_name_length);
+			private->key.file_name_length = fn->file_name_length;
+			/* A key in this namespace can have any character. */
+			private->key.file_name_type = FILE_NAME_POSIX;
+			memcpy(private->key.file_name, fn->file_name,
+			       fn->file_name_length * sizeof(__le16));
+		}
+		private->curr_pos = actor->pos;
+		if (err || stop || private->end_in_iterate)
+			break;
+
+		if (size < SZ_32K &&
+		    (actor->count <= 0 || 5LL * actor->count + SZ_1K > size)) {
+			new_buf = kmalloc(2 * size, GFP_KERNEL | __GFP_NORETRY |
+					  __GFP_NOWARN);
+			if (new_buf) {
+				kfree(buf);
+				buf = new_buf;
+				size *= 2;
+			}
+		}
+	}
+out:
+	kfree(buf);
+	kfree(name);
+	return err;
+}
+
 int ntfs_check_empty_dir(struct ntfs_inode *ni, struct mft_record *ni_mrec)
 {
 	struct ntfs_attr_search_ctx *ctx;
@@ -1154,11 +1236,8 @@ static int ntfs_dir_open(struct inode *vi, struct file *filp)
 
 static int ntfs_dir_release(struct inode *vi, struct file *filp)
 {
-	if (filp->private_data) {
-		kfree(((struct ntfs_file_private *)filp->private_data)->key);
-		kfree(filp->private_data);
-		filp->private_data = NULL;
-	}
+	kfree(filp->private_data);
+	filp->private_data = NULL;
 	return 0;
 }
 

-- 
2.56.1

