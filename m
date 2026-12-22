From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:37:40 +0100
Subject: [PATCH v8 14/16] ntfs: zero what a compressed write leaves before
 it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v8-14-5d8186590318@proton.me>
References: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3772;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=wNxt3b5ScYqBEVB+R598TBtrT8q3SNaTwGyZem9X9lo=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5Z4R5sVlV/8e6i3b2NT8eLa+25m1tYq9D8o8hG2/P
 nqR9HxqRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACaSqMnwP6jy2s/IF4LnDL6u
 OlMa9dWVNc1IyOLZ2sR3jraZ/4/4LGJkaFotun67h7F4wuTzk3hbjq/m+aVVt8fW/suXj7YpT/K
 6uAA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A compressed write past the initialized size raises that size to its own
end. For other files, the range in between is zeroed first, but
not for compressed ones. If blocks there have clusters, reads then
return what the clusters hold, for example data that was in the file
before it was truncated and extended again, which Windows does without
writing the block.

Write the block that has the old initialized size again, with zeroes
past it, and punch out the whole blocks between it and the write.

tests/ntfs_compressed_gap.sh in linux-ntfs [1] fails without this
change.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/compress.c | 66 ++++++++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 66 insertions(+)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 0f12beffcef..d3fa1eb4e99 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1615,6 +1615,66 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 	return err;
 }
 
+/* Return 1 if [@start, @end) has clusters, 0 if not, or an error. */
+static int ntfs_range_has_clusters(struct ntfs_inode *ni, loff_t start,
+				   loff_t end)
+{
+	s64 vcn = ntfs_bytes_to_cluster(ni->vol, start);
+	s64 end_vcn = ntfs_bytes_to_cluster(ni->vol, end);
+	const struct runlist_element *rl;
+	int ret;
+
+	mutex_lock(&ntfs_base_inode(ni)->mrec_lock);
+	down_write(&ni->runlist.lock);
+	ret = ntfs_attr_map_whole_runlist(ni);
+	for (rl = ni->runlist.rl; !ret && rl && rl->length && rl->vcn < end_vcn;
+	     rl++)
+		ret = rl->lcn >= 0 && rl->vcn + rl->length > vcn;
+	up_write(&ni->runlist.lock);
+	mutex_unlock(&ntfs_base_inode(ni)->mrec_lock);
+	return ret;
+}
+
+/*
+ * A write at @pos raises the initialized size over the range before it.  What
+ * clusters have there past the old size is not data of the file.  Write the
+ * block that the old size is in again: its pages are read with zeroes past
+ * that size.  Punch out the blocks after it.  The block of @pos is written
+ * whole anyway.
+ */
+static int ntfs_compress_zero_gap(struct ntfs_inode *ni, loff_t pos)
+{
+	loff_t cb_size = ni->itype.compressed.block_size;
+	loff_t init_size = ni->initialized_size;
+	loff_t start = round_up(init_size, cb_size);
+	loff_t end = round_down(pos, cb_size);
+	struct kvec zero = { page_address(ZERO_PAGE(0)), 1 };
+	struct iov_iter iter;
+	int err;
+
+	if (init_size < start && start <= end) {
+		err = ntfs_range_has_clusters(ni, start - cb_size, start);
+		if (err > 0) {
+			iov_iter_kvec(&iter, ITER_SOURCE, &zero, 1, 1);
+			err = ntfs_compress_write(ni, init_size, 1, &iter);
+		}
+		if (err < 0)
+			return err;
+	}
+	if (start >= end)
+		return 0;
+	err = ntfs_range_has_clusters(ni, start, end);
+	if (err <= 0)
+		return err;
+
+	mutex_lock(&ntfs_base_inode(ni)->mrec_lock);
+	err = ntfs_non_resident_attr_punch_hole(ni,
+			ntfs_bytes_to_cluster(ni->vol, start),
+			ntfs_bytes_to_cluster(ni->vol, end - start));
+	mutex_unlock(&ntfs_base_inode(ni)->mrec_lock);
+	return err;
+}
+
 int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 		struct iov_iter *from)
 {
@@ -1630,6 +1690,12 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 	bool short_copy = false;
 	struct address_space *mapping = VFS_I(ni)->i_mapping;
 
+	if (pos > ni->initialized_size) {
+		err = ntfs_compress_zero_gap(ni, pos);
+		if (err)
+			return err;
+	}
+
 	pages_per_cb = DIV_ROUND_UP(offset_in_page(pos & ~(cb_size - 1)) +
 			cb_size, PAGE_SIZE);
 

-- 
2.56.1

