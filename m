From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 08 Dec 2026 12:55:20 +0100
Subject: [PATCH v2] ntfs: write new sizes before freeing clusters when
 shrinking
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-ntfs-shrink-size-order-v2-1-ab7afffc5b10@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOQQ6CMBBFr2K6drSFCOrKexgWlE5tNbZkphKUc
 HcpHsBkNm/y/8ufBCN5ZHHeTIJw8OxjWKDYbkTn2nBD8GZhUciiUoU8QkiWgR358AD2H4RIBgl
 OZWfLajlptVjKPaH14yq+Nj/ml75jl7ItJ3TLCJra0Ln8yt79Kg84phxwnlOk9zptUFn0d8WgQ
 EFZG3tQRsqqrS89xRTD7omimef5C7ZotpHvAAAA
X-Change-ID: 20261208-ntfs-shrink-size-order-93cf36f360fb
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=9191;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=DHWw1GgywfpgcNhVcTb1fnocq4fZThB4YaMtaesyvuE=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzxDxq5e1fFeSU3764qOir+01lkjkN7KZ/prjP2+zavZ
 1v3+YdURykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACaS8IyRYaU7E1fOdnPJFFPf
 tPDK4pjVj3hMQ2Uqu5zMEj0uin6VY2R4bXCk9IDwqywBvpVd3Odn91R9d1z86cfRQ46feJ/GX0r
 lAwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_non_resident_attr_shrink() first frees the clusters past the new
size and writes the smaller allocated size to the attribute record.
After that, it allocates a new search context and looks up the attribute
record to write the data and initialized sizes. If that allocation or
lookup fails, the record is left with the old data size larger than the
new allocated size. After a remount, the inode is rejected as corrupt
with -EIO, and ntfsck reports the corruption. A truncate reaches this
path through ntfs_setattr_size(), and a failed buffered write through
ntfs_write_rollback().

Write the new data and initialized sizes to the attribute record before
freeing the clusters, and only lower them. The rollback of a failed write
can pass a size larger than the data size to keep the clusters allocated
before the write, so these sizes must not be raised. If freeing the
clusters fails afterwards, the attribute is left with more clusters than
its data size needs, which is valid.

Truncate the page cache past the new size after updating the sizes in
the attribute record and before freeing the clusters. Because a shrink
can now fail after the data size is updated, make ntfs_setattr_size()
and ntfs_attr_truncate_i_locked() set the inode size on error to the
data size in the record, as ntfs_write_rollback() already does. If
looking up the attribute again before making it resident fails, log the
error and leave the attribute non-resident.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
Tested with tests/truncate_shrink_failure.sh from
https://github.com/xerrni/linux-ntfs on a debug kernel (KASAN, lockdep).
It injects a failure at each allocation of a shrinking ftruncate(),
remounts and runs ntfsck. On ntfs-next the file then fails to open with
EIO; with this patch it opens with the old or the new size, and ntfsck
is clean at 512 to 65536 byte clusters.
---
Changes in v2:
- Only lower the data and initialized sizes in the shrink. A rollback
  can pass a size above the data size, and a later failure left the
  file longer than before.
- Set the attribute inode size from the data size on error in
  ntfs_attr_truncate_i_locked() too.
- Log a failed lookup before making the attribute resident (Baolin).
- Link to v1: https://patch.msgid.link/20261208-ntfs-shrink-size-order-v1-1-37df51d006a7@proton.me
---
 fs/ntfs/attrib.c | 132 ++++++++++++++++++++++++++++++++++---------------------
 fs/ntfs/file.c   |   7 ++-
 2 files changed, 87 insertions(+), 52 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 54335472048..550e2a3db38 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -4480,6 +4480,59 @@ static int ntfs_non_resident_attr_shrink(struct ntfs_inode *ni,
 
 	if (first_free_vcn < 0)
 		return -EINVAL;
+
+	/*
+	 * Write the new sizes before freeing the clusters past them.  A
+	 * failure after that leaves the attribute with more clusters than its
+	 * size needs, which is valid.  Freeing first left the old data size
+	 * above the new allocated size when the size update failed, and the
+	 * inode then failed to load as corrupt.
+	 */
+	ctx = ntfs_attr_get_search_ctx(base_ni, NULL);
+	if (IS_ERR(ctx)) {
+		ntfs_error(vol->sb, "%s: Failed to get search context", __func__);
+		return PTR_ERR(ctx);
+	}
+
+	err = ntfs_attr_lookup(ni->type, ni->name, ni->name_len,
+			       CASE_SENSITIVE, 0, NULL, 0, ctx);
+	if (err) {
+		if (err == -ENOENT)
+			err = -EIO;
+		ntfs_debug("Eeek! Lookup of first attribute extent failed.\n");
+		goto put_err_out;
+	}
+
+	/*
+	 * Update data and initialized size.  A rollback can pass a size
+	 * above the data size to keep preallocated clusters, so never raise
+	 * them.
+	 */
+	if (newsize < ni->data_size) {
+		ni->data_size = newsize;
+		ctx->attr->data.non_resident.data_size = cpu_to_le64(newsize);
+	}
+	if (newsize < ni->initialized_size) {
+		ni->initialized_size = newsize;
+		ctx->attr->data.non_resident.initialized_size = cpu_to_le64(newsize);
+	}
+	mark_mft_record_dirty(ctx->ntfs_ino);
+	ntfs_attr_put_search_ctx(ctx);
+
+	/* Update data size in the index. */
+	if (ni->type == AT_DATA && ni->name == AT_UNNAMED)
+		NInoSetFileNameDirty(ni);
+
+	/*
+	 * Drop any page-cache folios that now lie beyond the shrunk
+	 * attribute. The clusters backing them are freed below and the
+	 * runlist truncated, so leaving stale dirty folios around makes a
+	 * later writeback map a vcn past the new allocation, which fails with
+	 * -ENOENT and loses the write.
+	 */
+	if (!pagecache_truncated)
+		truncate_inode_pages(VFS_I(ni)->i_mapping, newsize);
+
 	/*
 	 * Compare the new allocation with the old one and only deallocate
 	 * clusters if there is a change.
@@ -4551,63 +4604,36 @@ static int ntfs_non_resident_attr_shrink(struct ntfs_inode *ni,
 			up_write(&ni->runlist.lock);
 	}
 
-	/* Get the first attribute record. */
-	ctx = ntfs_attr_get_search_ctx(base_ni, NULL);
-	if (IS_ERR(ctx)) {
-		ntfs_error(vol->sb, "%s: Failed to get search context", __func__);
-		return PTR_ERR(ctx);
-	}
-
-	err = ntfs_attr_lookup(ni->type, ni->name, ni->name_len,
-				CASE_SENSITIVE, 0, NULL, 0, ctx);
-	if (err) {
-		if (err == -ENOENT)
-			err = -EIO;
-		ntfs_debug("Eeek! Lookup of first attribute extent failed. Leaving inconstant metadata.\n");
-		goto put_err_out;
-	}
-
-	/* Update data and initialized size. */
-	ni->data_size = newsize;
-	ctx->attr->data.non_resident.data_size = cpu_to_le64(newsize);
-	if (newsize < ni->initialized_size) {
-		ni->initialized_size = newsize;
-		ctx->attr->data.non_resident.initialized_size = cpu_to_le64(newsize);
-	}
-
 	/*
-	 * Drop any page-cache folios that now lie beyond the shrunk
-	 * attribute. The clusters backing them have just been freed and the
-	 * runlist truncated, so leaving stale dirty folios around makes a
-	 * later writeback map a vcn past the new allocation, which fails with
-	 * -ENOENT and loses the write.
+	 * If the attribute now has zero size, make it resident.  This is
+	 * optional, so a failure leaves it non-resident.
 	 */
-	if (!pagecache_truncated)
-		truncate_inode_pages(VFS_I(ni)->i_mapping, newsize);
-
-	/* Update data size in the index. */
-	if (ni->type == AT_DATA && ni->name == AT_UNNAMED)
-		NInoSetFileNameDirty(ni);
-
-	/* If the attribute now has zero size, make it resident. */
 	if (!newsize && !NInoEncrypted(ni) && !NInoCompressed(ni)) {
-		if (!runlist_locked)
-			down_write(&ni->runlist.lock);
-		err = ntfs_attr_make_resident(ni, ctx);
-		if (!runlist_locked)
-			up_write(&ni->runlist.lock);
+		ctx = ntfs_attr_get_search_ctx(base_ni, NULL);
+		if (IS_ERR(ctx)) {
+			ntfs_error(vol->sb, "%s: Failed to get search context",
+				   __func__);
+			return 0;
+		}
+		err = ntfs_attr_lookup(ni->type, ni->name, ni->name_len,
+				       CASE_SENSITIVE, 0, NULL, 0, ctx);
 		if (err) {
-			/* If couldn't make resident, just continue. */
-			if (err != -EPERM)
+			ntfs_error(vol->sb,
+				   "Lookup of the shrunk attribute failed (%d), leaving it non-resident",
+				   err);
+		} else {
+			if (!runlist_locked)
+				down_write(&ni->runlist.lock);
+			err = ntfs_attr_make_resident(ni, ctx);
+			if (!runlist_locked)
+				up_write(&ni->runlist.lock);
+			if (err && err != -EPERM)
 				ntfs_error(ni->vol->sb,
 					"Failed to make attribute resident. Leaving as is...\n");
+			mark_mft_record_dirty(ctx->ntfs_ino);
 		}
+		ntfs_attr_put_search_ctx(ctx);
 	}
-
-	/* Set the inode dirty so it is written out later. */
-	mark_mft_record_dirty(ctx->ntfs_ino);
-	/* Done! */
-	ntfs_attr_put_search_ctx(ctx);
 	return 0;
 put_err_out:
 	ntfs_attr_put_search_ctx(ctx);
@@ -5410,8 +5436,12 @@ int ntfs_attr_truncate_i_locked(struct ntfs_inode *ni, const s64 newsize,
 					ni, newsize, locked_ni, false);
 	} else
 		err = ntfs_resident_attr_resize(ni, newsize, 0, holes);
-	if (!err && NInoAttr(ni))
-		i_size_write(VFS_I(ni), newsize);
+	/*
+	 * A failed shrink can come after the new size was written, so stay
+	 * on the size in the record.
+	 */
+	if (NInoAttr(ni))
+		i_size_write(VFS_I(ni), err ? ni->data_size : newsize);
 	ntfs_debug("Return status %d\n", err);
 	return err;
 }
diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index 31ff35176e0..de82f9de3f9 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -515,7 +515,12 @@ int ntfs_setattr_size(struct inode *vi, struct iattr *attr)
 		err = ntfs_truncate_vfs(vi, attr->ia_size, old_size);
 	}
 	if (err) {
-		i_size_write(vi, old_size);
+		/*
+		 * A shrink writes the new size before it frees the clusters
+		 * past it, so a failure can come after the size changed.
+		 * Stay on the durable size, as ntfs_write_rollback() does.
+		 */
+		i_size_write(vi, ni->data_size);
 		goto out_unlock_mapping;
 	}
 

---
base-commit: dfefdcb22d581ba4606caf43720efbca72d6dd59
change-id: 20261208-ntfs-shrink-size-order-93cf36f360fb

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

