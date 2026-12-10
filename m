From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 10 Dec 2026 21:23:52 +0100
Subject: [PATCH v2 2/2] ntfs: zero the old EOF folio in truncate, fallocate
 and stream writes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-ntfs-write-pagecache-extend-v2-2-3d196ecae3a0@proton.me>
References: <20261210-ntfs-write-pagecache-extend-v2-0-3d196ecae3a0@proton.me>
In-Reply-To: <20261210-ntfs-write-pagecache-extend-v2-0-3d196ecae3a0@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5339;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=JUYKHmlFhk2VobyJXdTkCRbgcxQbNSmKGbsnevM/JjM=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmxprnClqhX/jz7UsxH5Ojdsd8XvRxM051pdu5rnFTNB4
 YdIyu6HHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZiIiSLDX3m18nYdCb/a5Ze3
 fHaZGbjovMdCp6+75HdaplVd1oxjEGNkWJPZeerML8+UnJ2r4uWyK+IXLrx549vcaa2OAVPP7nB
 pZAYA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_setattr_size() and ntfs_fallocate() raise i_size before they
write-protect the old end-of-file folio in ntfs_pagecache_extend().
A store through a shared mapping that already has a writable PTE can
land once the new size is visible and still be zeroed afterwards,
by pagecache_isize_extended() in ntfs_pagecache_extend()
or by the truncate_pagecache() that ntfs_fallocate() runs after the size
change. A test maps a 1000-byte file, stores past its end to get
a writable PTE, extends the file and stores again once the new size
is visible. The second store is lost in 97% of rounds when a truncate
extends the file past the 512-byte block that holds the old end of file,
and in 98% to 99% of rounds for fallocate. The stream write ioctl raises
the size of a named stream, which can be mapped too, and then zeroes
the gap up to the write without write-protecting the old end-of-file
folio first. The same test loses about 99% of the stores there.

Call ntfs_pagecache_zero_eof() in all three before the size goes up and
remove ntfs_pagecache_extend(). All three hold the invalidate lock
across the size change and any zeroing after it, so a store after
the write-protect waits in ->page_mkwrite() and lands after the zeroing.

Fixes: 9c87959601e8 ("ntfs: update file operations")
Fixes: 48996054b706 ("ntfs: add named stream ioctls support")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/file.c         | 26 +++++---------------------
 fs/ntfs/named_stream.c |  3 +++
 fs/ntfs/stream.h       |  1 +
 3 files changed, 9 insertions(+), 21 deletions(-)

diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index 45ed6f94205..5a041108cec 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -446,7 +446,7 @@ int ntfs_file_fsync(struct file *filp, loff_t start, loff_t end,
  * the initialized size too, so a store after this call goes through
  * ->page_mkwrite() and waits.
  */
-static void ntfs_pagecache_zero_eof(struct inode *vi, loff_t to)
+void ntfs_pagecache_zero_eof(struct inode *vi, loff_t to)
 {
 	loff_t size = i_size_read(vi);
 	struct folio *folio;
@@ -472,22 +472,6 @@ static void ntfs_pagecache_zero_eof(struct inode *vi, loff_t to)
 	folio_put(folio);
 }
 
-static void ntfs_pagecache_extend(struct inode *vi, loff_t from, loff_t to)
-{
-	pagecache_isize_extended(vi, from, to);
-
-	/*
-	 * NTFS initialized_size is byte-granular, so a partial old-EOF page
-	 * must stay write-protected until page_mkwrite() updates it. The
-	 * generic helper skips this when the block size is at least a page,
-	 * the extension ends before the rounded block boundary, or that
-	 * boundary is page-aligned.
-	 */
-	if (from < to && from & (PAGE_SIZE - 1))
-		unmap_mapping_range(vi->i_mapping, round_down(from, PAGE_SIZE),
-				    PAGE_SIZE, 0);
-}
-
 int ntfs_setattr_size(struct inode *vi, struct iattr *attr)
 {
 	struct ntfs_inode *ni = NTFS_I(vi);
@@ -535,8 +519,8 @@ int ntfs_setattr_size(struct inode *vi, struct iattr *attr)
 
 	if (attr->ia_size > old_size) {
 		truncate_pagecache(vi, old_size);
+		ntfs_pagecache_zero_eof(vi, attr->ia_size);
 		i_size_write(vi, attr->ia_size);
-		ntfs_pagecache_extend(vi, old_size, attr->ia_size);
 	} else {
 		truncate_setsize(vi, attr->ia_size);
 	}
@@ -1504,6 +1488,8 @@ static int ntfs_allocate_range(struct ntfs_inode *ni, int mode, loff_t offset,
 		goto out;
 	}
 
+	if (!(mode & FALLOC_FL_KEEP_SIZE) && new_size > old_size)
+		ntfs_pagecache_zero_eof(vi, new_size);
 	err = ntfs_attr_fallocate(ni, offset, len,
 			mode & FALLOC_FL_KEEP_SIZE ? true : false);
 
@@ -1772,10 +1758,8 @@ long ntfs_fallocate(struct file *file, int mode, loff_t offset, loff_t len)
 out:
 	if (!err && mode == 0 && NInoNonResident(ni)) {
 		new_size = i_size_read(vi);
-		if (new_size > old_size) {
+		if (new_size > old_size)
 			truncate_pagecache(vi, old_size);
-			ntfs_pagecache_extend(vi, old_size, new_size);
-		}
 	}
 
 	filemap_invalidate_unlock(vi->i_mapping);
diff --git a/fs/ntfs/named_stream.c b/fs/ntfs/named_stream.c
index 8d5c8a32741..b866f8c5470 100644
--- a/fs/ntfs/named_stream.c
+++ b/fs/ntfs/named_stream.c
@@ -1537,6 +1537,9 @@ static long ntfs_ioctl_stream(struct file *filp, unsigned long arg,
 		filemap_invalidate_lock(stream_vi->i_mapping);
 		err = inode_newsize_ok(stream_vi, pos + data_size);
 		if (!err) {
+			if (pos + data_size > i_size_read(stream_vi))
+				ntfs_pagecache_zero_eof(stream_vi,
+							pos + data_size);
 			ret = ntfs_inode_attr_pwrite(stream_vi, pos, data_size,
 					req->buffer + req->name_len, false);
 			if (ret < 0)
diff --git a/fs/ntfs/stream.h b/fs/ntfs/stream.h
index 18b20e7d7ff..6d741102b52 100644
--- a/fs/ntfs/stream.h
+++ b/fs/ntfs/stream.h
@@ -67,6 +67,7 @@ int ntfs_file_release(struct inode *inode, struct file *file);
 int ntfs_file_fsync(struct file *file, loff_t start, loff_t end,
 		int datasync);
 int ntfs_setattr_size(struct inode *inode, struct iattr *attr);
+void ntfs_pagecache_zero_eof(struct inode *vi, loff_t to);
 loff_t ntfs_file_llseek(struct file *file, loff_t offset, int whence);
 ssize_t ntfs_file_read_iter(struct kiocb *iocb, struct iov_iter *to);
 ssize_t ntfs_file_write_iter(struct kiocb *iocb, struct iov_iter *from);

-- 
2.56.1

