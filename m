From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 13:59:28 +0100
Subject: [PATCH v7 11/14] ntfs: do not write uninitialized pages after a
 short copy
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v7-11-f530d07951cd@proton.me>
References: <20261222-b4-ntfs-compress-fix-v7-0-f530d07951cd@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v7-0-f530d07951cd@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2751;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=MPRMjgeJtCqWwOE0vfvOteO/WeQgxMkY+Q7maHewiZk=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmytEo13arUrjDa5W2+TWJ/34EC8Y55Ju6J/yA2O8kvH5
 Fa+k97SUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgInk72Rk+KNoKFn75H/R5XMR
 Dn/3mCTJzaoM/sJ21/pU4qMFB1aeimX4Z1G3WYBN+cVqx7oVF9I3CRsXKXYlm18PVhaft0Rwz40
 OVgA=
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
is valid.

tests/compressed_short_copy.sh in linux-ntfs [1] fails without this
change.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 5b676a77f3e4 ("ntfs: skip reads for full compression unit overwrites")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/compress.c | 17 ++++++++++++++---
 1 file changed, 14 insertions(+), 3 deletions(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 41de7f5b7a5..581d4536a5b 100644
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
@@ -1716,7 +1717,14 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 			}
 		}
 
-		if (!copied) {
+		/*
+		 * The source can be paged out again after it was faulted in.
+		 * The pages of a whole block were not read, so do not write
+		 * what the copy missed.
+		 */
+		short_copy = !copied || (full_cb && bytes);
+		if (short_copy) {
+			iov_iter_revert(from, copied);
 			err = -EFAULT;
 			goto release_pages;
 		}
@@ -1741,10 +1749,13 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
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

