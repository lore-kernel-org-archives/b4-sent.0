From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 10 Dec 2026 21:58:43 +0100
Subject: [PATCH 5/5] ntfs: keep the old compression block until the new one
 is in place
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ntfs-compress-fix-v1-5-e47c6b90a93d@proton.me>
References: <20261210-b4-ntfs-compress-fix-v1-0-e47c6b90a93d@proton.me>
In-Reply-To: <20261210-b4-ntfs-compress-fix-v1-0-e47c6b90a93d@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=7109;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=F9ZbVBSc5bmFiBBheET61OVfppNaa4Z9YehVsqF7SRE=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmxpoYZEl4b/3QohbumFe+eHKDDwyzD3n10ulnBGTCbj4
 u5bz3U6SlkYxLgYZMUUWTr+3wjxCfn2aVmcVh/MHFYmkCEMXJwCMJGCNYwMa4Stbx813N23s9Ps
 /oT3m155ckVbc7OfmMl+9K/llzVL3jIy/OfLiuH5c2uO9XmDNWu4rv29f6fnn5D2p3W7b7OsfKH
 Mzg0A
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit eb67671cd814 ("ntfs: write compressed data before replacing old
clusters") moved the write of a compression block to new clusters ahead
of the replacement of the old ones, but ntfs_write_cb() still calls
ntfs_non_resident_attr_punch_hole(), which frees the clusters of the old
block and writes the mapping pairs with a hole there, and only
afterwards merges the new runs into the runlist and writes the mapping
pairs again. When the merge fails (-ENOMEM), the new clusters are freed
as well and the compression block reads back as zeroes: the write fails
and the data that was there before is lost. When the second mapping
pairs update fails, the mapping pairs on disk keep the hole,
so the block is lost once the inode is read again. Between punching
the hole and merging the new runs the runlist lock is not held,
so a concurrent read can also see the hole.

Reproducer (fault injection): overwrite 64 KiB of a compressed file with
/proc/thread-self/fail-nth set to 1, 2, 3, ... and read it back after
dropping the page cache. With 4 KiB clusters one of the 30 fault sites
leaves the compression block reading as zeroes. With 512-byte clusters
(8 KiB blocks) 8 of 69 do, one per block, and ntfsck then reports
an inconsistent bitmap.

Replace the runs under one hold of the runlist lock: punch the block
in the in-memory runlist without freeing anything, merge the new runs,
write the mapping pairs, and free the clusters of the old block only
after that succeeds. On failure, restore the saved runlist, rewrite
its mapping pairs if writing the new ones failed, and let the caller
free the new clusters. If even the old mapping pairs cannot be written
back, the MFT records may still point to the new clusters, so mark
the volume with errors and leave the new clusters allocated.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/compress.c | 122 +++++++++++++++++++++++++++++++++++++++++++----------
 1 file changed, 100 insertions(+), 22 deletions(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index e8000b4f2c4..0effaf9e984 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1396,6 +1396,102 @@ static struct runlist_element *ntfs_cb_cluster_alloc(struct ntfs_volume *vol,
 	return rlc;
 }
 
+/*
+ * ntfs_cb_replace - put a newly written compression block in place
+ * @ni:		ntfs inode of the compressed attribute
+ * @vcn:	first vcn of the compression block
+ * @len:	number of clusters of the compression block
+ * @rlc:	runlist of the clusters holding the new block
+ * @keep_new:	set on error when the clusters of @rlc must stay allocated
+ *
+ * Replace the runs of the compression block at @vcn by @rlc in the runlist
+ * and in the mapping pairs, and only then free the clusters of the old block.
+ * On error the runlist and the mapping pairs describe the old block again,
+ * its clusters are untouched, and the clusters of @rlc are the caller's to
+ * free, unless *@keep_new is set: the old mapping pairs could not be written
+ * back, so the MFT records may still point to @rlc, and its clusters must
+ * stay allocated.  @rlc is neither modified nor freed.
+ */
+static int ntfs_cb_replace(struct ntfs_inode *ni, s64 vcn, s64 len,
+			   struct runlist_element *rlc, bool *keep_new)
+{
+	struct ntfs_volume *vol = ni->vol;
+	struct runlist_element *old_rl, *punch_rl = NULL, *rl;
+	size_t old_count, new_count;
+	bool mp_changed = false;
+	int err, cnt;
+
+	*keep_new = false;
+	down_write(&ni->runlist.lock);
+	err = ntfs_attr_map_whole_runlist(ni);
+	if (err)
+		goto unlock;
+	if (!ni->runlist.rl) {
+		err = -EIO;
+		goto unlock;
+	}
+
+	old_count = ni->runlist.count;
+	old_rl = kvmemdup(ni->runlist.rl, old_count * sizeof(*old_rl),
+			  GFP_NOFS);
+	if (!old_rl) {
+		err = -ENOMEM;
+		goto unlock;
+	}
+
+	for (cnt = 0; ni->runlist.rl[cnt].length; cnt++)
+		;
+	rl = ntfs_rl_punch_hole(ni->runlist.rl, cnt + 1, vcn, len, &punch_rl,
+				&new_count);
+	if (IS_ERR(rl)) {
+		err = PTR_ERR(rl);
+		kvfree(old_rl);
+		goto unlock;
+	}
+	ni->runlist.rl = rl;
+	ni->runlist.count = new_count;
+
+	rl = ntfs_runlists_merge_keep_src(&ni->runlist, rlc, 0, &new_count);
+	if (IS_ERR(rl)) {
+		ntfs_error(vol->sb, "Failed to merge runlists");
+		err = PTR_ERR(rl);
+		goto restore;
+	}
+	ni->runlist.rl = rl;
+	ni->runlist.count = new_count;
+
+	mp_changed = true;
+	err = ntfs_attr_update_mapping_pairs_locked(ni, 0, ni);
+	if (err)
+		goto restore;
+	up_write(&ni->runlist.lock);
+	kvfree(old_rl);
+
+	if (ntfs_cluster_free_from_rl(vol, punch_rl)) {
+		ntfs_error(vol->sb,
+			   "Failed to free the clusters of the old compression block");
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
+		ntfs_error(vol->sb,
+			   "Failed to restore the mapping pairs of a compression block");
+		NVolSetErrors(vol);
+		*keep_new = true;
+	}
+	kvfree(punch_rl);
+unlock:
+	up_write(&ni->runlist.lock);
+	return err;
+}
+
 static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 		int pages_per_cb, unsigned int page_offset,
 		struct compress_context *ctx, struct ntfs_compress_workspace *ws)
@@ -1406,7 +1502,7 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 	u32 rounded, bio_size;
 	int sz;
 	unsigned int bsz;
-	bool fail = false, allzeroes;
+	bool fail = false, allzeroes, keep_new;
 	/* a single compressed zero */
 	static char onezero[] = {0x01, 0xb0, 0x00, 0x00};
 	/* a couple of compressed zeroes */
@@ -1418,7 +1514,6 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 	u32 done;
 	int err;
 	u32 cb_clusters = ni->itype.compressed.block_clusters;
-	size_t new_rl_count;
 	struct bio *bio = NULL;
 	loff_t cb_pos, new_length;
 	s64 new_vcn;
@@ -1531,27 +1626,10 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 	}
 
 	/* Do not discard the old compression block until the new one is safe. */
-	err = ntfs_non_resident_attr_punch_hole(ni, new_vcn, cb_clusters);
-	if (err)
+	err = ntfs_cb_replace(ni, new_vcn, cb_clusters, rlc, &keep_new);
+	if (err && !keep_new)
 		goto free_rlc;
-
-	down_write(&ni->runlist.lock);
-	rl = ntfs_runlists_merge(&ni->runlist, rlc, 0, &new_rl_count);
-	if (IS_ERR(rl)) {
-		up_write(&ni->runlist.lock);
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
-	if (err)
-		err = -EIO;
+	kvfree(rlc);
 	goto out;
 
 free_rlc:

-- 
2.56.1

