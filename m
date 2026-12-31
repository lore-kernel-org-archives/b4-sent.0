From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 18:11:46 +0100
Subject: [PATCH v9 14/16] ntfs: zero what a compressed write leaves before
 it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-ntfs-compress-fix-v9-14-42fb848c3f49@proton.me>
References: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
In-Reply-To: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=6956;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=ns0H13NT+iQkjBZ4yFLIMR97uYJb3NHjvlVEwU3z0/c=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyznuOVZZcSAtheWZ5WevDdIl2g467bfrMVaxYWdOy8/
 7Q58djzjlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAExEX4fhn1LelTl3elZpLH2W
 XJQ2U7o1qFv3W6uOQZpqCPcsV/WEU4wMH26zLj7yUr5r9c2cfka29x9ZhQw9Js88U7znqrHUi/p
 sdgA=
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
The block that the previous write ended in has the zeroes already,
so remember that one and leave it alone.

That needs zeroes in the cached pages, too.
handle_bounds_compressed_page() left the old data past the end
of the file in the last page when i_size and the initialized size were
equal, and the next append wrote it back. Zero the page past the smaller
of the two sizes.

tests/ntfs_compressed_gap.sh and tests/compressed_old_eof_data.sh
in linux-ntfs [1] fail without this change.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/compress.c | 90 ++++++++++++++++++++++++++++++++++++++++++++++++------
 fs/ntfs/inode.c    |  1 +
 fs/ntfs/inode.h    |  3 ++
 3 files changed, 84 insertions(+), 10 deletions(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 0f12beffcef..41ba4927995 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -108,17 +108,16 @@ static inline void handle_bounds_compressed_page(struct page *page,
 		const loff_t i_size, const s64 initialized_size)
 {
 	loff_t pos = page_offset(page);
+	loff_t end = min_t(loff_t, i_size, initialized_size);
 
-	if ((pos + PAGE_SIZE > initialized_size) &&
-			(initialized_size < i_size)) {
-		size_t offset;
-
-		ntfs_debug("Zeroing page region outside initialized size.");
-		if (pos >= initialized_size)
-			offset = 0;
-		else
-			offset = offset_in_page(initialized_size);
-		zero_user_segment(page, offset, PAGE_SIZE);
+	/*
+	 * Also zero a page past i_size, the compression block can hold old
+	 * data there, and a later write can make it part of the file.
+	 */
+	if (pos + PAGE_SIZE > end) {
+		ntfs_debug("Zeroing page region past the end of the data.");
+		zero_user_segment(page, pos >= end ? 0 : offset_in_page(end),
+				  PAGE_SIZE);
 	} else {
 		flush_dcache_page(page);
 	}
@@ -1615,6 +1614,70 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 	return err;
 }
 
+/* Return 1 if [@start, @end) has clusters, 0 if not, or an error. */
+static int ntfs_range_has_clusters(struct ntfs_inode *ni, loff_t start,
+				   loff_t end)
+{
+	s64 vcn = ntfs_bytes_to_cluster(ni->vol, start);
+	s64 end_vcn = ntfs_bytes_to_cluster(ni->vol, end);
+	const struct runlist_element *rl;
+	int ret = 0;
+
+	if (!NInoFullyMapped(ni) || !ni->runlist.rl) {
+		mutex_lock(&ntfs_base_inode(ni)->mrec_lock);
+		down_write(&ni->runlist.lock);
+		ret = ntfs_attr_map_whole_runlist(ni);
+		up_write(&ni->runlist.lock);
+		mutex_unlock(&ntfs_base_inode(ni)->mrec_lock);
+	}
+	down_read(&ni->runlist.lock);
+	for (rl = ni->runlist.rl; !ret && rl && rl->length && rl->vcn < end_vcn;
+	     rl++)
+		ret = rl->lcn >= 0 && rl->vcn + rl->length > vcn;
+	up_read(&ni->runlist.lock);
+	return ret;
+}
+
+/*
+ * A write at @pos raises the initialized size over the range before it.  What
+ * clusters have there past the old size is not data of the file.  Write the
+ * block that the old size is in again: its pages are read with zeroes past
+ * that size.  Not so if the write that set the old size did this already.  Punch
+ * out the blocks after it.  The block of @pos is written whole anyway.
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
+	if (init_size < start && start <= end && init_size != ni->cb_zeroed_from) {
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
@@ -1630,6 +1693,12 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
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
 
@@ -1736,6 +1805,7 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 			err = ntfs_attr_set_initialized_size(ni, pos + copied);
 			mutex_unlock(&ntfs_base_inode(ni)->mrec_lock);
 			/* The block is in place, but shows only up to there. */
+			ni->cb_zeroed_from = err ? 0 : pos + copied;
 			if (err)
 				done = clamp_t(loff_t, ni->initialized_size - pos,
 					       0, copied);
diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index 412dee10a59..f7ded77fab1 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -559,6 +559,7 @@ void __ntfs_init_inode(struct super_block *sb, struct ntfs_inode *ni)
 	ni->target = NULL;
 	ni->linuxflags = 0;
 	ni->i_dealloc_clusters = 0;
+	ni->cb_zeroed_from = 0;
 }
 
 /*
diff --git a/fs/ntfs/inode.h b/fs/ntfs/inode.h
index f8bb9037684..58083ddf3ea 100644
--- a/fs/ntfs/inode.h
+++ b/fs/ntfs/inode.h
@@ -94,6 +94,8 @@ enum ntfs_inode_mutex_lock_class {
  *   record. For fake inodes, the real (base) inode to which the attribute
  *   belongs.
  * @i_dealloc_clusters: delayed allocated clusters.
+ * @cb_zeroed_from: while this is the initialized size, the rest of its
+ *   compression block is zero on disk.
  * @target: symlink buffer.
  * @linuxflags: Linux-specific file attributes loaded from the $LINUXFLAGS EA.
  */
@@ -146,6 +148,7 @@ struct ntfs_inode {
 	unsigned int i_dealloc_clusters;
 	__le32 reparse_tag;
 	__le32 reparse_flags;
+	loff_t cb_zeroed_from;
 	char *target;
 	u32 linuxflags;
 };

-- 
2.98.0

