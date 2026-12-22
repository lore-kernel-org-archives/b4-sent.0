From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:37:38 +0100
Subject: [PATCH v8 12/16] ntfs: do not write uninitialized pages after a
 short copy
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v8-12-5d8186590318@proton.me>
References: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4230;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=V+xAM0YRLECI6/+C66o6mxSLTUTbUIogE8vQ37wPeAs=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5Z4BLdu3KskVSW+U0/IRqdvSL3dOrF1xf+PGm49VI
 pfP9NPrKGVhEONikBVTZOn4fyPEJ+Tbp2VxWn0wc1iZQIYwcHEKwESehTAyTE8s6X3vxfVQ0ijk
 jbTLxHMaJe2mVwQ0r59e6OXTvPhJPMM/LYdvHw81cczI6Kn4GOR46r1u2IfXEh4Z9tprWp3fT+F
 lBgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_compress_write() does not read the pages of a compression block
that a write covers completely. If the source is paged out or unmapped
again after fault_in_iov_iter_readable(), the copy stops early.
The block is then written to disk with whatever the rest of its pages
held. The next round usually repairs this, but when it fails with
-EFAULT, the file has lost its old data and can show memory
of the kernel.

Start over after such a copy, and read the pages first. Also start over
when nothing was copied, instead of failing a write whose source
is valid. Leave the pages alone if nothing was copied.

When a write makes a resident file non-resident, its data is only
in its first page, which is dirty. Marking that page as not uptodate
would lose the data, and when raising the initialized size fails after
the block was written, writeback would put the plain page over
the compressed data. For a compressed file, write the data to the new
clusters before the record changes, as is already done
for the attributes of a deleted file. If that fails, the file stays
as it was.

tests/compressed_short_copy.sh in linux-ntfs [1] fails without this
change.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 5b676a77f3e4 ("ntfs: skip reads for full compression unit overwrites")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c   |  6 ++++--
 fs/ntfs/compress.c | 21 ++++++++++++++++-----
 2 files changed, 20 insertions(+), 7 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index d8c42a26f53..d29bef47862 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -2064,8 +2064,10 @@ static int __ntfs_attr_make_non_resident(struct ntfs_inode *ni, const u32 data_s
 		base_ni = ni;
 	else
 		base_ni = ni->ext.base_ntfs_ino;
-	sync = NInoAttr(ni) && (!vi->i_nlink || !VFS_I(base_ni)->i_nlink) &&
-		!ntfs_inode_is_named_stream(ni);
+	/* ntfs_compress_write() writes its pages itself: leave none dirty. */
+	sync = NInoCompressed(ni) ||
+		(NInoAttr(ni) && (!vi->i_nlink || !VFS_I(base_ni)->i_nlink) &&
+		 !ntfs_inode_is_named_stream(ni));
 	m = map_mft_record(base_ni);
 	if (IS_ERR(m)) {
 		err = PTR_ERR(m);
diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 41de7f5b7a5..129a1377764 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1627,6 +1627,7 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 	int i, ip;
 	loff_t cb_off;
 	size_t written = 0;
+	bool short_copy = false;
 	struct address_space *mapping = VFS_I(ni)->i_mapping;
 
 	pages_per_cb = DIV_ROUND_UP(offset_in_page(pos & ~(cb_size - 1)) +
@@ -1664,7 +1665,7 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 		pages_per_cb = DIV_ROUND_UP(page_offset + cb_size, PAGE_SIZE);
 		index = cb_off >> PAGE_SHIFT;
 		full_cb = !off && bytes == cb_size && !page_offset &&
-				!(cb_size & (PAGE_SIZE - 1));
+				!(cb_size & (PAGE_SIZE - 1)) && !short_copy;
 
 		if (unlikely(fault_in_iov_iter_readable(from, bytes))) {
 			err = -EFAULT;
@@ -1716,8 +1717,15 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 			}
 		}
 
-		if (!copied) {
-			err = -EFAULT;
+		/*
+		 * The source can be paged out again after it was faulted in.
+		 * The pages of a whole block were not read, so do not write
+		 * what the copy missed.
+		 */
+		short_copy = !copied || (full_cb && bytes);
+		if (short_copy) {
+			iov_iter_revert(from, copied);
+			err = -EINTR;
 			goto release_pages;
 		}
 
@@ -1734,17 +1742,20 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 			if (!err) {
 				folio_clear_dirty(folio);
 				folio_mark_uptodate(folio);
-			} else {
+			} else if (copied) {
 				folio_clear_uptodate(folio);
 			}
 			folio_unlock(folio);
 			folio_put(folio);
 		}
 
+		cond_resched();
+		/* Start over, and read the pages of a whole block this time. */
+		if (short_copy && !fatal_signal_pending(current))
+			continue;
 		if (err)
 			goto out;
 
-		cond_resched();
 		pos += copied;
 		written += copied;
 		count = iov_iter_count(from);

-- 
2.56.1

