From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 18:11:45 +0100
Subject: [PATCH v9 13/16] ntfs: return a short count when a compressed
 write fails midway
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-ntfs-compress-fix-v9-13-42fb848c3f49@proton.me>
References: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
In-Reply-To: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3005;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=bF5xw+HdDyhzCi+DXPla5UHjXgexKrJna3CgLUfblPw=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyznuOWLFeaVRfPM9DJjO3mzJAtPKtmGqFleN1/Wo3JW
 r158z50lLIwiHExyIopsnT8vxHiE/Lt07I4rT6YOaxMIEMYuDgFYCLNdYwMX89N0HjKXMLbZKvB
 6vzVi5vN86dNSEvxptbwt5PmJy28y8hw60SqdgOjYFHNafVt+3ZdY/0+JyCc16KY+dJec9H3q7g
 YAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When ntfs_compress_write() runs out of space or fails in another way
after it wrote some compression blocks, it returns only the error.
For a write that extends the file, the rollback then takes the written
blocks away again. On a nearly full volume, a 1 MiB write fails with
-ENOSPC although most of it would fit.

Return the number of bytes written before the error, as buffered writes
do, and move the iterator back to there. A caller that writes the rest
then gets the error, if it lasts.

tests/compressed_short_copy.sh in linux-ntfs [1] fails without this
change.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/compress.c | 20 ++++++++++++--------
 1 file changed, 12 insertions(+), 8 deletions(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 129a1377764..0f12beffcef 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1650,7 +1650,7 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 
 	while (count) {
 		pgoff_t index;
-		size_t copied, bytes;
+		size_t copied, bytes, done = 0;
 		unsigned int page_offset;
 		bool full_cb;
 		int off;
@@ -1724,19 +1724,25 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 		 */
 		short_copy = !copied || (full_cb && bytes);
 		if (short_copy) {
-			iov_iter_revert(from, copied);
 			err = -EINTR;
 			goto release_pages;
 		}
 
 		err = ntfs_write_cb(ni, pos, pages, pages_per_cb, page_offset, ctx, &ws);
+		if (!err)
+			done = copied;
 		if (!err && pos + copied > ni->initialized_size) {
 			mutex_lock(&ntfs_base_inode(ni)->mrec_lock);
 			err = ntfs_attr_set_initialized_size(ni, pos + copied);
 			mutex_unlock(&ntfs_base_inode(ni)->mrec_lock);
+			/* The block is in place, but shows only up to there. */
+			if (err)
+				done = clamp_t(loff_t, ni->initialized_size - pos,
+					       0, copied);
 		}
 
 release_pages:
+		iov_iter_revert(from, copied - done);
 		for (i = 0; i < pages_per_cb; i++) {
 			folio = page_folio(pages[i]);
 			if (!err) {
@@ -1753,11 +1759,11 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 		/* Start over, and read the pages of a whole block this time. */
 		if (short_copy && !fatal_signal_pending(current))
 			continue;
+		written += done;
 		if (err)
 			goto out;
 
-		pos += copied;
-		written += copied;
+		pos += done;
 		count = iov_iter_count(from);
 	}
 
@@ -1765,10 +1771,8 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 	ntfs_compress_workspace_free(&ws);
 	kvfree(ctx);
 	kfree(pages);
-	if (err < 0)
-		written = err;
-
-	return written;
+	/* The caller gets the error when it retries the rest, if it lasts. */
+	return written ? written : err;
 }
 
 const struct ntfs_codec_ops ntfs_lznt1_codec_ops = {

-- 
2.98.0

