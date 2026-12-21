From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 08:02:38 +0100
Subject: [PATCH v5 6/9] ntfs: hold mrec_lock while a compressed write
 updates the mapping pairs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-ntfs-compress-fix-v5-6-517df975741c@proton.me>
References: <20261221-b4-ntfs-compress-fix-v5-0-517df975741c@proton.me>
In-Reply-To: <20261221-b4-ntfs-compress-fix-v5-0-517df975741c@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3973;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=PwaK87PSp+MqyRsFXys8Xxazt34rzz0UgP/BJEHAUQ4=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN81xL5XQnSclfXLXPuzM3MkF7Gv+aI7pmrKeO2mku2
 utbMn9ZRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACaSw8XI8PDgItn5T0uOl364
 /vPVxYWznnaeLfX7MoW1zPPqdIO1jS8ZGd7H7WF+vXhzUWfFvd0/8qfnGH3oXvky8U3TpJ1rXQs
 strAAAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_write_cb() punches the old compression block, merges the new runs
and writes the mapping pairs with only the runlist lock held. These
steps change the MFT record and, when the mapping pairs need another
extent record, replace the in-memory attribute list. mrec_lock protects
both, and every other path that writes mapping pairs takes it before
the runlist lock. ntfs_compress_write() takes it only later, to set
the initialized size, and for a named stream it locks the mrec_lock
of the stream's own inode instead of the base inode's, which protects
nothing.

A lookup that holds mrec_lock can therefore run at the same time.
ntfs_getxattr() walks base_ni->attr_list while ntfs_attrlist_entry_add()
frees it, which KASAN reports as a use-after-free in ntfs_attr_lookup().
Three processes calling getxattr() while a fourth rewrites a 4 MiB
compressed file on a volume with 512-byte clusters and fragmented free
space trigger it within 30 seconds.

Take the base inode's mrec_lock around these updates, and use
it in ntfs_compress_write() as well. The folios of the compression block
are already locked there, and mrec_lock nests inside the folio lock
as it does on the iomap paths.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
---
 fs/ntfs/compress.c | 14 +++++++++++---
 1 file changed, 11 insertions(+), 3 deletions(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 76ff1ec7e4f..f7a9fd8633e 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1476,6 +1476,7 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 		int pages_per_cb, unsigned int page_offset,
 		struct compress_context *ctx, struct ntfs_compress_workspace *ws)
 {
+	struct ntfs_inode *base_ni = ntfs_base_inode(ni);
 	struct ntfs_volume *vol = ni->vol;
 	char *outbuf = ws->outbuf, *pbuf;
 	u32 compsz, p, insz = ni->itype.compressed.block_size;
@@ -1553,7 +1554,9 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 		memset(&outbuf[compsz], 0, rounded - compsz);
 		bio_size = rounded;
 	} else if (allzeroes) {
+		mutex_lock(&base_ni->mrec_lock);
 		err = ntfs_non_resident_attr_punch_hole(ni, new_vcn, cb_clusters);
+		mutex_unlock(&base_ni->mrec_lock);
 		goto out;
 	} else {
 		ntfs_copy_cb(pages, pages_per_cb, page_offset, ws, insz);
@@ -1573,14 +1576,18 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 		goto free_rlc;
 
 	/* Do not discard the old compression block until the new one is safe. */
+	mutex_lock(&base_ni->mrec_lock);
 	err = ntfs_non_resident_attr_punch_hole(ni, new_vcn, cb_clusters);
-	if (err)
+	if (err) {
+		mutex_unlock(&base_ni->mrec_lock);
 		goto free_rlc;
+	}
 
 	down_write(&ni->runlist.lock);
 	rl = ntfs_runlists_merge(&ni->runlist, rlc, 0, &new_rl_count);
 	if (IS_ERR(rl)) {
 		up_write(&ni->runlist.lock);
+		mutex_unlock(&base_ni->mrec_lock);
 		ntfs_error(vol->sb, "Failed to merge runlists");
 		err = PTR_ERR(rl);
 		goto free_rlc;
@@ -1592,6 +1599,7 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 
 	err = ntfs_attr_update_mapping_pairs_locked(ni, 0, ni);
 	up_write(&ni->runlist.lock);
+	mutex_unlock(&base_ni->mrec_lock);
 	if (err)
 		err = -EIO;
 	goto out;
@@ -1715,9 +1723,9 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 
 		err = ntfs_write_cb(ni, pos, pages, pages_per_cb, page_offset, ctx, &ws);
 		if (!err && pos + copied > ni->initialized_size) {
-			mutex_lock(&ni->mrec_lock);
+			mutex_lock(&ntfs_base_inode(ni)->mrec_lock);
 			err = ntfs_attr_set_initialized_size(ni, pos + copied);
-			mutex_unlock(&ni->mrec_lock);
+			mutex_unlock(&ntfs_base_inode(ni)->mrec_lock);
 		}
 
 release_pages:

-- 
2.56.1

