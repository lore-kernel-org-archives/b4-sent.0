From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:25:38 +0100
Subject: [PATCH v6 09/11] ntfs: restore the runlist when a hole punch
 cannot be written
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v6-9-3390e58438d8@proton.me>
References: <20261222-b4-ntfs-compress-fix-v6-0-3390e58438d8@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v6-0-3390e58438d8@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=6664;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=kDvyKfYeHCCTkDnkQLfVnGeEhSM5+W3mKk8KoqWflPI=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNw9XT8/rmOF3P/SKis/a/84PjvA8vHQp23drllx+bs
 VNJcebWjlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAEykehIjw7Jr/mnnS5ck5orO
 cWo9vF/l8IJ5H1+FKJxt2d3xdd8u+SsM/0P0zSQFdCRSp33Q1J+3VG4H2+Gz3dnzP7QWfWU9FzI
 1jgUA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_non_resident_attr_punch_hole() punches the range in the in-memory
runlist, frees the old runlist and only then writes the mapping pairs.
When writing the mapping pairs fails, the runlist keeps the hole while
the MFT record still describes the old runs. The caller gets the error,
but until the inode is read from disk again the range reads as zeroes.
After that, it returns the old data. The same happens when
ntfs_write_cb() writes a compression block of zeroes, which it does
by punching the block.

Reproducer (fault injection): punch 256 KiB out of a 1 MiB file with
fallocate(FALLOC_FL_PUNCH_HOLE | FALLOC_FL_KEEP_SIZE), or overwrite
64 KiB of a compressed file with zeroes, with /proc/thread-self/fail-nth
set to 1, 2, 3, ... and the file kept open. Then read it with the page
cache dropped and again after a remount. On ntfs-next, the punch has one
fault site at each cluster size tested (512 bytes, 4 KiB, 16 KiB and
64 KiB) where the first read gives zeroes and the second the old data.
The compressed write has one such site with 4 KiB clusters. With
512-byte clusters, where it covers eight compression blocks,
8 of its 41 fault sites leave the file different in memory and on disk.

Use ntfs_attr_replace_clusters() from the previous patch. It keeps
the old runlist while writing the new mapping pairs, and frees
the clusters of the range only after that succeeds. If writing the new
mapping pairs fails, it puts the old runlist back and rewrites
its mapping pairs. If freeing the clusters fails after that point,
the error is logged and the volume is marked with errors, but the error
is no longer returned, since the hole is already in place.
ntfs_rl_punch_hole() has no users left, so remove it.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
---
 fs/ntfs/attrib.c  | 41 +++--------------------------------------
 fs/ntfs/runlist.c | 26 ++++----------------------
 fs/ntfs/runlist.h |  3 ---
 3 files changed, 7 insertions(+), 63 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 573a15520ad..c7c23bbe531 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -6138,11 +6138,8 @@ int ntfs_non_resident_attr_punch_hole(struct ntfs_inode *ni, s64 start_vcn, s64
 {
 	struct ntfs_inode *base_ni = ntfs_base_inode(ni);
 	struct ntfs_volume *vol = ni->vol;
-	struct runlist_element *punch_rl, *rl;
 	s64 end_vcn;
-	int dst_cnt;
 	int ret;
-	size_t new_rl_count;
 
 	if (ni->type != AT_DATA)
 		return -EOPNOTSUPP;
@@ -6151,45 +6148,13 @@ int ntfs_non_resident_attr_punch_hole(struct ntfs_inode *ni, s64 start_vcn, s64
 	if (start_vcn >= end_vcn)
 		return -EINVAL;
 
-	down_write(&ni->runlist.lock);
-	ret = ntfs_attr_map_whole_runlist(ni);
-	if (ret) {
-		up_write(&ni->runlist.lock);
-		return ret;
-	}
-
 	len = min(len, end_vcn - start_vcn + 1);
-	for (rl = ni->runlist.rl, dst_cnt = 0; rl && rl->length; rl++)
-		dst_cnt++;
-	rl = ntfs_rl_find_vcn_nolock(ni->runlist.rl, start_vcn);
-	if (!rl) {
-		up_write(&ni->runlist.lock);
-		return -EIO;
-	}
-
-	rl = ntfs_rl_punch_hole(ni->runlist.rl, dst_cnt + 1,
-				start_vcn, len, &punch_rl, &new_rl_count);
-	if (IS_ERR(rl)) {
-		up_write(&ni->runlist.lock);
-		return PTR_ERR(rl);
-	}
-	ni->runlist.rl = rl;
-	ni->runlist.count = new_rl_count;
-
-	ret = ntfs_attr_update_mapping_pairs_locked(ni, 0, ni);
-	up_write(&ni->runlist.lock);
-	if (ret) {
-		kvfree(punch_rl);
-		return ret;
-	}
-
-	ret = ntfs_cluster_free_from_rl(vol, punch_rl);
+	ret = ntfs_attr_replace_clusters(ni, start_vcn, len, NULL, NULL);
 	if (ret)
-		ntfs_error(vol->sb, "Freeing of clusters failed");
+		return ret;
 
-	kvfree(punch_rl);
 	mark_mft_record_dirty(base_ni);
-	return ret;
+	return 0;
 }
 
 int ntfs_attr_fallocate(struct ntfs_inode *ni, loff_t start, loff_t byte_len, bool keep_size)
diff --git a/fs/ntfs/runlist.c b/fs/ntfs/runlist.c
index 9bf3d8fd50e..2815989a7cf 100644
--- a/fs/ntfs/runlist.c
+++ b/fs/ntfs/runlist.c
@@ -1867,9 +1867,10 @@ int ntfs_rl_insert_hole(struct runlist *runlist, s64 vcn, s64 len)
  * @punch_rl: on success, set to a new runlist of the runs the hole replaced
  * @new_rl_cnt: on success, set to the number of elements of the new runlist
  *
- * Like ntfs_rl_punch_hole(), but @dst_rl is neither modified nor deallocated,
- * on success or on error, and remains the caller's to kvfree(), e.g. to
- * restore it if a later step fails.
+ * Return a new runlist in which the hole replaces the runs of @start_vcn to
+ * @start_vcn + @len - 1, or an ERR_PTR.  @dst_rl is neither modified nor
+ * deallocated, on success or on error, and remains the caller's to kvfree(),
+ * e.g. to restore it if a later step fails.
  */
 struct runlist_element *ntfs_rl_punch_hole_keep_dst(struct runlist_element *dst_rl,
 		int dst_cnt, s64 start_vcn, s64 len,
@@ -2020,25 +2021,6 @@ struct runlist_element *ntfs_rl_punch_hole_keep_dst(struct runlist_element *dst_
 	return new_rl;
 }
 
-/*
- * ntfs_rl_punch_hole - punch a hole into a runlist
- *
- * See ntfs_rl_punch_hole_keep_dst().  On success, @dst_rl is deallocated.
- */
-struct runlist_element *ntfs_rl_punch_hole(struct runlist_element *dst_rl, int dst_cnt,
-				    s64 start_vcn, s64 len,
-				    struct runlist_element **punch_rl,
-				    size_t *new_rl_cnt)
-{
-	struct runlist_element *new_rl;
-
-	new_rl = ntfs_rl_punch_hole_keep_dst(dst_rl, dst_cnt, start_vcn, len,
-					     punch_rl, new_rl_cnt);
-	if (!IS_ERR(new_rl))
-		kvfree(dst_rl);
-	return new_rl;
-}
-
 struct runlist_element *ntfs_rl_collapse_range(struct runlist_element *dst_rl, int dst_cnt,
 					s64 start_vcn, s64 len,
 					struct runlist_element **punch_rl,
diff --git a/fs/ntfs/runlist.h b/fs/ntfs/runlist.h
index ece661f03d7..5cae67b1088 100644
--- a/fs/ntfs/runlist.h
+++ b/fs/ntfs/runlist.h
@@ -91,9 +91,6 @@ int ntfs_rl_insert_hole(struct runlist *runlist, s64 vcn, s64 len);
 struct runlist_element *ntfs_rl_punch_hole_keep_dst(struct runlist_element *dst_rl,
 		int dst_cnt, s64 start_vcn, s64 len,
 		struct runlist_element **punch_rl, size_t *new_rl_cnt);
-struct runlist_element *ntfs_rl_punch_hole(struct runlist_element *dst_rl, int dst_cnt,
-		s64 start_vcn, s64 len, struct runlist_element **punch_rl,
-		size_t *new_rl_cnt);
 struct runlist_element *ntfs_rl_collapse_range(struct runlist_element *dst_rl, int dst_cnt,
 		s64 start_vcn, s64 len, struct runlist_element **punch_rl,
 		size_t *new_rl_cnt);

-- 
2.56.1

