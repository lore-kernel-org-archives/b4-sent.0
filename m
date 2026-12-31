From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 18:11:42 +0100
Subject: [PATCH v9 10/16] ntfs: restore the runlist when a hole punch
 cannot be written
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-ntfs-compress-fix-v9-10-42fb848c3f49@proton.me>
References: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
In-Reply-To: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3959;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=50+hfFoVK0KcHJbNdwzHvlAi2JkauhUpyHm/oTAQNFw=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyznuOFizg+phVF/35sdjX3CSfPhT6Ra+cOsrWKn7t5T
 p7x7GPVjlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAEwku4HhrwAbj7B/VLvHgXvx
 OavkIybbHElc+yPtzpIc7v1m+rXTJjP8d9FTyk3XZv09xzfyfeO1b2zd/h/yhGQ/fdFZKCWTku3
 IDwA=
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

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
---
 fs/ntfs/attrib.c | 44 ++++----------------------------------------
 1 file changed, 4 insertions(+), 40 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 2ffb3c73e28..baaa5fcc7d3 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -6147,11 +6147,8 @@ int ntfs_non_resident_attr_punch_hole(struct ntfs_inode *ni, s64 start_vcn, s64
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
@@ -6160,46 +6157,13 @@ int ntfs_non_resident_attr_punch_hole(struct ntfs_inode *ni, s64 start_vcn, s64
 	if (start_vcn >= end_vcn)
 		return -EINVAL;
 
-	down_write(&ni->runlist.lock);
-	ret = ntfs_attr_map_whole_runlist(ni);
-	if (ret) {
-		up_write(&ni->runlist.lock);
-		return ret;
-	}
-
-	len = min(len, end_vcn - start_vcn + 1);
-	for (rl = ni->runlist.rl, dst_cnt = 0; rl && rl->length; rl++)
-		dst_cnt++;
-	rl = ntfs_rl_find_vcn_nolock(ni->runlist.rl, start_vcn);
-	if (!rl) {
-		up_write(&ni->runlist.lock);
-		return -EIO;
-	}
-
-	rl = ntfs_rl_punch_hole_keep_dst(ni->runlist.rl, dst_cnt + 1, start_vcn,
-					 len, &punch_rl, &new_rl_count);
-	if (IS_ERR(rl)) {
-		up_write(&ni->runlist.lock);
-		return PTR_ERR(rl);
-	}
-	kvfree(ni->runlist.rl);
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
+	len = min(len, end_vcn - start_vcn);
+	ret = ntfs_attr_replace_clusters(ni, start_vcn, len, NULL);
 	if (ret)
-		ntfs_error(vol->sb, "Freeing of clusters failed");
+		return ret;
 
-	kvfree(punch_rl);
 	mark_mft_record_dirty(base_ni);
-	return ret;
+	return 0;
 }
 
 int ntfs_attr_fallocate(struct ntfs_inode *ni, loff_t start, loff_t byte_len, bool keep_size)

-- 
2.98.0

