From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 15 Dec 2026 02:12:41 +0100
Subject: [PATCH v4 7/8] ntfs: keep the old compression block until the new
 one is in place
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-ntfs-compress-fix-v4-7-e1a889d07151@proton.me>
References: <20261215-b4-ntfs-compress-fix-v4-0-e1a889d07151@proton.me>
In-Reply-To: <20261215-b4-ntfs-compress-fix-v4-0-e1a889d07151@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=12006;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=7aFa3CzIjEECRg49GNUlyRP2WsXPtXmOno/gVqds4VY=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyFKSyzwxeuMtnkY6Ldcs9dVqgz73h6c71mdJ3+ar1fj
 A+Y6/U6SlkYxLgYZMUUWTr+3wjxCfn2aVmcVh/MHFYmkCEMXJwCMJF9Cxj+8J9Y7nZde5uJ3C+H
 O9d6ns9w79wc9rfSLkFw/ZHu5f3aMxgZJvpeSjrtXxDZdqG191FcueOpjuPSrjtlrm8VsAwyLYh
 kBwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit eb67671cd814 ("ntfs: write compressed data before replacing old
clusters") moved the write of a compression block to new clusters ahead
of replacing the old ones. However, ntfs_write_cb() still calls
ntfs_non_resident_attr_punch_hole(), which writes the mapping pairs with
a hole there and frees the clusters of the old block. Only afterwards
does it merge the new runs into the runlist and write the mapping pairs
again. When the merge fails (-ENOMEM), the new clusters are freed
as well and the compression block reads back as zeroes. The write fails
and the data that was there before is lost. When the second mapping
pairs update fails, the mapping pairs on disk keep the hole,
so the block is lost once the inode is read from disk again. Between
punching the hole and merging the new runs the runlist lock is not held,
so a concurrent read can also see the hole.

Reproducer (fault injection): overwrite 64 KiB of a compressed file with
/proc/thread-self/fail-nth set to 1, 2, 3, ... and read it back after
dropping the page cache. With 4 KiB clusters one of the 30 fault sites
leaves the compression block reading as zeroes. With 512-byte clusters
(8 KiB blocks) 8 of 69 do, one per block, and ntfsck then reports
an inconsistent bitmap.

Do the replacement in a new helper, ntfs_attr_replace_clusters(), which
is called with mrec_lock held and does everything under one hold
of the runlist lock. It punches the block in the in-memory runlist with
ntfs_rl_punch_hole_keep_dst(), a variant of ntfs_rl_punch_hole() that
keeps the old runlist intact for the caller. It then merges the new
runs, writes the mapping pairs, and frees the clusters of the old block
only after that succeeds. On failure, it puts the old runlist back,
rewrites its mapping pairs if writing the new ones failed, and lets
the caller free the new clusters. If even the old mapping pairs cannot
be written back, the MFT records may still point to the new clusters,
so it marks the volume with errors and tells the caller not to free
them.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c   | 98 ++++++++++++++++++++++++++++++++++++++++++++++++++++++
 fs/ntfs/attrib.h   |  2 ++
 fs/ntfs/compress.c | 34 ++++---------------
 fs/ntfs/runlist.c  | 40 +++++++++++++++++++---
 fs/ntfs/runlist.h  |  3 ++
 5 files changed, 145 insertions(+), 32 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 607caca193a..0e2290efd69 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -6064,6 +6064,104 @@ int ntfs_non_resident_attr_collapse_range(struct ntfs_inode *ni, s64 start_vcn,
 	return ret;
 }
 
+/*
+ * ntfs_attr_replace_clusters - replace the clusters of a range of an attribute
+ * @ni:		ntfs inode of the non-resident attribute
+ * @vcn:	first vcn of the range
+ * @len:	number of clusters of the range
+ * @new_rl:	runlist of the clusters to put in the range, or NULL for a hole
+ * @keep_new:	set on error when the clusters of @new_rl must stay allocated;
+ *		may be NULL when @new_rl is NULL
+ *
+ * Replace the runs of the range by @new_rl, or by a hole, in the runlist and
+ * in the mapping pairs under one hold of the runlist lock, and only then free
+ * the clusters the range had.  On error the runlist and the mapping pairs
+ * describe the old range again, its clusters are untouched, and the clusters
+ * of @new_rl are the caller's to free.  If the old mapping pairs cannot be
+ * written back either, the volume is marked with errors and *@keep_new, if
+ * given, is set, because the MFT records may still point to @new_rl and its
+ * clusters must stay allocated.  @new_rl is neither modified nor freed.
+ *
+ * The caller holds the mrec_lock of the base inode.
+ *
+ * Return 0 on success or a negative error code.
+ */
+int ntfs_attr_replace_clusters(struct ntfs_inode *ni, s64 vcn, s64 len,
+			       struct runlist_element *new_rl, bool *keep_new)
+{
+	struct ntfs_volume *vol = ni->vol;
+	struct runlist_element *old_rl, *punch_rl = NULL, *rl;
+	size_t old_count, new_count;
+	bool mp_changed = false;
+	int err;
+
+	lockdep_assert_held(&ntfs_base_inode(ni)->mrec_lock);
+
+	if (keep_new)
+		*keep_new = false;
+	down_write(&ni->runlist.lock);
+	err = ntfs_attr_map_whole_runlist(ni);
+	if (err)
+		goto unlock;
+	old_rl = ni->runlist.rl;
+	old_count = ni->runlist.count;
+	if (!old_rl || !ntfs_rl_find_vcn_nolock(old_rl, vcn)) {
+		err = -EIO;
+		goto unlock;
+	}
+
+	rl = ntfs_rl_punch_hole_keep_dst(old_rl, (int)old_count, vcn, len,
+					 &punch_rl, &new_count);
+	if (IS_ERR(rl)) {
+		err = PTR_ERR(rl);
+		goto unlock;
+	}
+	ni->runlist.rl = rl;
+	ni->runlist.count = new_count;
+
+	if (new_rl) {
+		rl = ntfs_runlists_merge_keep_src(&ni->runlist, new_rl, 0,
+						  &new_count);
+		if (IS_ERR(rl)) {
+			ntfs_error(vol->sb, "Failed to merge runlists");
+			err = PTR_ERR(rl);
+			goto restore;
+		}
+		ni->runlist.rl = rl;
+		ni->runlist.count = new_count;
+	}
+
+	mp_changed = true;
+	err = ntfs_attr_update_mapping_pairs_locked(ni, 0, ni);
+	if (err)
+		goto restore;
+	up_write(&ni->runlist.lock);
+	kvfree(old_rl);
+
+	if (ntfs_cluster_free_from_rl(vol, punch_rl)) {
+		ntfs_error(vol->sb, "Failed to free the clusters of a replaced range");
+		NVolSetErrors(vol);
+	}
+	kvfree(punch_rl);
+	return 0;
+
+restore:
+	kvfree(ni->runlist.rl);
+	ni->runlist.rl = old_rl;
+	ni->runlist.count = old_count;
+	/* The mapping pairs may be half written: write the old ones again. */
+	if (mp_changed && ntfs_attr_update_mapping_pairs_locked(ni, 0, ni)) {
+		ntfs_error(vol->sb, "Failed to restore the mapping pairs of a replaced range");
+		NVolSetErrors(vol);
+		if (keep_new)
+			*keep_new = true;
+	}
+	kvfree(punch_rl);
+unlock:
+	up_write(&ni->runlist.lock);
+	return err;
+}
+
 int ntfs_non_resident_attr_punch_hole(struct ntfs_inode *ni, s64 start_vcn, s64 len)
 {
 	struct ntfs_inode *base_ni = ntfs_base_inode(ni);
diff --git a/fs/ntfs/attrib.h b/fs/ntfs/attrib.h
index 0415f817dcf..33e237c4fe5 100644
--- a/fs/ntfs/attrib.h
+++ b/fs/ntfs/attrib.h
@@ -109,6 +109,8 @@ void ntfs_attr_close(struct ntfs_inode *n);
 int ntfs_attr_fallocate(struct ntfs_inode *ni, loff_t start, loff_t byte_len, bool keep_size);
 int ntfs_non_resident_attr_insert_range(struct ntfs_inode *ni, s64 start_vcn, s64 len);
 int ntfs_non_resident_attr_collapse_range(struct ntfs_inode *ni, s64 start_vcn, s64 len);
+int ntfs_attr_replace_clusters(struct ntfs_inode *ni, s64 vcn, s64 len,
+			       struct runlist_element *new_rl, bool *keep_new);
 int ntfs_non_resident_attr_punch_hole(struct ntfs_inode *ni, s64 start_vcn, s64 len);
 int __ntfs_attr_truncate_vfs(struct ntfs_inode *ni, const s64 newsize,
 		const s64 i_size);
diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index f7a9fd8633e..95f65810a6d 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1483,17 +1483,16 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 	u32 rounded, bio_size;
 	int sz;
 	unsigned int bsz;
-	bool fail = false, allzeroes;
+	bool fail = false, allzeroes, keep_new;
 	/* a single compressed zero */
 	static char onezero[] = {0x01, 0xb0, 0x00, 0x00};
 	/* a couple of compressed zeroes */
 	static char twozeroes[] = {0x02, 0xb0, 0x00, 0x00, 0x00};
 	/* more compressed zeroes, to be followed by some count */
 	static char morezeroes[] = {0x03, 0xb0, 0x02, 0x00};
-	struct runlist_element *rlc, *rl;
+	struct runlist_element *rlc;
 	int err;
 	u32 cb_clusters = ni->itype.compressed.block_clusters;
-	size_t new_rl_count;
 	loff_t cb_pos, new_length;
 	s64 new_vcn;
 
@@ -1577,31 +1576,12 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 
 	/* Do not discard the old compression block until the new one is safe. */
 	mutex_lock(&base_ni->mrec_lock);
-	err = ntfs_non_resident_attr_punch_hole(ni, new_vcn, cb_clusters);
-	if (err) {
-		mutex_unlock(&base_ni->mrec_lock);
-		goto free_rlc;
-	}
-
-	down_write(&ni->runlist.lock);
-	rl = ntfs_runlists_merge(&ni->runlist, rlc, 0, &new_rl_count);
-	if (IS_ERR(rl)) {
-		up_write(&ni->runlist.lock);
-		mutex_unlock(&base_ni->mrec_lock);
-		ntfs_error(vol->sb, "Failed to merge runlists");
-		err = PTR_ERR(rl);
-		goto free_rlc;
-	}
-
-	ni->runlist.count = new_rl_count;
-	ni->runlist.rl = rl;
-	rlc = NULL;
-
-	err = ntfs_attr_update_mapping_pairs_locked(ni, 0, ni);
-	up_write(&ni->runlist.lock);
+	err = ntfs_attr_replace_clusters(ni, new_vcn, cb_clusters, rlc,
+					 &keep_new);
 	mutex_unlock(&base_ni->mrec_lock);
-	if (err)
-		err = -EIO;
+	if (err && !keep_new)
+		goto free_rlc;
+	kvfree(rlc);
 	goto out;
 
 free_rlc:
diff --git a/fs/ntfs/runlist.c b/fs/ntfs/runlist.c
index 76ba6ab72b8..0f107d75c19 100644
--- a/fs/ntfs/runlist.c
+++ b/fs/ntfs/runlist.c
@@ -1908,10 +1908,22 @@ struct runlist_element *ntfs_rl_insert_range(struct runlist_element *dst_rl, int
 	return new_rl;
 }
 
-struct runlist_element *ntfs_rl_punch_hole(struct runlist_element *dst_rl, int dst_cnt,
-				    s64 start_vcn, s64 len,
-				    struct runlist_element **punch_rl,
-				    size_t *new_rl_cnt)
+/*
+ * ntfs_rl_punch_hole_keep_dst - punch a hole into a runlist, keeping the input
+ * @dst_rl: runlist to punch the hole into
+ * @dst_cnt: number of elements of @dst_rl, its terminator included
+ * @start_vcn: first vcn of the hole
+ * @len: number of clusters of the hole
+ * @punch_rl: on success, set to a new runlist of the runs the hole replaced
+ * @new_rl_cnt: on success, set to the number of elements of the new runlist
+ *
+ * Like ntfs_rl_punch_hole(), but @dst_rl is neither modified nor deallocated,
+ * on success or on error, and remains the caller's to kvfree(), e.g. to
+ * restore it if a later step fails.
+ */
+struct runlist_element *ntfs_rl_punch_hole_keep_dst(struct runlist_element *dst_rl,
+		int dst_cnt, s64 start_vcn, s64 len,
+		struct runlist_element **punch_rl, size_t *new_rl_cnt)
 {
 	struct runlist_element *s_rl, *e_rl, *new_rl, *dst_3rd_rl, hole_rl[1];
 	s64 end_vcn;
@@ -2055,7 +2067,25 @@ struct runlist_element *ntfs_rl_punch_hole(struct runlist_element *dst_rl, int d
 	/* punch_cnt elements of dst are replaced with one hole */
 	*new_rl_cnt = dst_cnt - (punch_cnt - (int)begin_split - (int)end_split) +
 		1 - merge_cnt;
-	kvfree(dst_rl);
+	return new_rl;
+}
+
+/*
+ * ntfs_rl_punch_hole - punch a hole into a runlist
+ *
+ * See ntfs_rl_punch_hole_keep_dst().  On success, @dst_rl is deallocated.
+ */
+struct runlist_element *ntfs_rl_punch_hole(struct runlist_element *dst_rl, int dst_cnt,
+				    s64 start_vcn, s64 len,
+				    struct runlist_element **punch_rl,
+				    size_t *new_rl_cnt)
+{
+	struct runlist_element *new_rl;
+
+	new_rl = ntfs_rl_punch_hole_keep_dst(dst_rl, dst_cnt, start_vcn, len,
+					     punch_rl, new_rl_cnt);
+	if (!IS_ERR(new_rl))
+		kvfree(dst_rl);
 	return new_rl;
 }
 
diff --git a/fs/ntfs/runlist.h b/fs/ntfs/runlist.h
index 0d4c32b1a33..c9ff6a7a1fc 100644
--- a/fs/ntfs/runlist.h
+++ b/fs/ntfs/runlist.h
@@ -89,6 +89,9 @@ int ntfs_rl_sparse(struct runlist_element *rl);
 s64 ntfs_rl_get_compressed_size(struct ntfs_volume *vol, struct runlist_element *rl);
 struct runlist_element *ntfs_rl_insert_range(struct runlist_element *dst_rl, int dst_cnt,
 		struct runlist_element *src_rl, int src_cnt, size_t *new_cnt);
+struct runlist_element *ntfs_rl_punch_hole_keep_dst(struct runlist_element *dst_rl,
+		int dst_cnt, s64 start_vcn, s64 len,
+		struct runlist_element **punch_rl, size_t *new_rl_cnt);
 struct runlist_element *ntfs_rl_punch_hole(struct runlist_element *dst_rl, int dst_cnt,
 		s64 start_vcn, s64 len, struct runlist_element **punch_rl,
 		size_t *new_rl_cnt);

-- 
2.56.1

