From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 08:03:29 +0100
Subject: [PATCH v11 12/20] ntfs: do not subtract allocated delalloc
 clusters twice
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-ntfs-delalloc-fixes-v11-12-b474fb252ff4@proton.me>
References: <20261221-b4-ntfs-delalloc-fixes-v11-0-b474fb252ff4@proton.me>
In-Reply-To: <20261221-b4-ntfs-delalloc-fixes-v11-0-b474fb252ff4@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3800;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=gGt2R+0uI9o/oc+X5nQs4lewmL6eVs0NUdik1Qx7LaQ=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN8+ZqrycseTxz0ZJTyfun/Ehe1y5UxLbWY97Or1OPr
 lixJbxEt6OUhUGMi0FWTJGl4/+NEJ+Qb5+WxWn1wcxhZQIZwsDFKQATMb3LyLDefOGCWNPZtzfb
 ffYQXLPp6U8Gc0v1rS1f7be5flry8M1hRobf/xnvu7tLX1kY8/Dr1hvn/bnPhTgLRVocnrHUJu0
 GpxcLAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

i_dealloc_clusters counts the delalloc clusters of an inode, and getattr
adds it to st_blocks. When writeback allocates a delalloc run,
ntfs_write_da_iomap_begin_non_resident() calls ntfs_attr_map_cluster()
and then subtracts the allocated clusters from i_dealloc_clusters. But
when ntfs_attr_map_cluster() rewrites the mapping pairs right away,
__ntfs_attr_update_mapping_pairs() has already recounted
i_dealloc_clusters from the runlist. That happens for named streams,
system files, and any file once the volume has 5% or less free space
(update_mp). The run is then subtracted a second time, and st_blocks
drops by the size of the run while the rest of the delayed data is still
not allocated. Also, when the allocation fails,
ntfs_write_da_iomap_begin_non_resident() sets i_dealloc_clusters to 0,
although every delalloc run of the inode is still there.

Reproducer: on a volume with 3% free space, write 1 MiB at offset 0 and
1 MiB at offset 2 MiB of a new file, then call sync_file_range()
on the first MiB. st_blocks drops from 4096 to 2048. It is 4096 again
once the second run is written, and stays 4096 after a remount.

Move the subtraction into ntfs_attr_map_cluster(), on the path that does
not recount, and leave i_dealloc_clusters unchanged when the allocation
fails.

Fixes: b041ca562526 ("ntfs: update iomap and address space operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c | 18 ++++++++++++++++--
 fs/ntfs/iomap.c  |  9 +--------
 2 files changed, 17 insertions(+), 10 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 539f9ead1b4..06e5c79de57 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -5788,9 +5788,16 @@ int ntfs_attr_map_cluster(struct ntfs_inode *ni, s64 vcn_start, s64 *lcn_start,
 				ntfs_error(vol->sb,
 					   "Failed to free cluster allocation. Leaving inconsistent metadata.\n");
 				NVolSetErrors(vol);
-				/* The run keeps its clusters: drop the hold again. */
-				if (was_delalloc)
+				/*
+				 * The run keeps its clusters: drop the hold again,
+				 * and they are no longer delalloc.
+				 */
+				if (was_delalloc) {
 					ntfs_release_dirty_clusters(vol, clu_count);
+					ni->i_dealloc_clusters -=
+						min_t(s64, clu_count,
+						      ni->i_dealloc_clusters);
+				}
 				goto out;
 			}
 
@@ -5812,6 +5819,13 @@ int ntfs_attr_map_cluster(struct ntfs_inode *ni, s64 vcn_start, s64 *lcn_start,
 		}
 	} else {
 		VFS_I(ni)->i_blocks += clu_count << (vol->cluster_size_bits - 9);
+		/*
+		 * Rewriting the mapping pairs above recounts
+		 * i_dealloc_clusters, so only this path takes the run out.
+		 */
+		if (was_delalloc)
+			ni->i_dealloc_clusters -= min_t(s64, clu_count,
+							ni->i_dealloc_clusters);
 		NInoSetRunlistDirty(ni);
 		mark_mft_record_dirty(base_ni);
 	}
diff --git a/fs/ntfs/iomap.c b/fs/ntfs/iomap.c
index f376af343f7..693c275f6d3 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -655,10 +655,8 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 			ntfs_iomap_flags & NTFS_IOMAP_FLAGS_WRITEBACK);
 	up_write(&ni->runlist.lock);
 	mutex_unlock(&mrec_ni->mrec_lock);
-	if (err) {
-		ni->i_dealloc_clusters = 0;
+	if (err)
 		return err;
-	}
 
 	iomap->bdev = inode->i_sb->s_bdev;
 	iomap->offset = offset;
@@ -696,11 +694,6 @@ static int ntfs_write_da_iomap_begin_non_resident(struct inode *inode,
 							  (start_lcn + lcn_count - 1) <<
 							  vol->cluster_size_bits,
 							  vol->cluster_size);
-		} else {
-			if (lcn_count > ni->i_dealloc_clusters)
-				ni->i_dealloc_clusters = 0;
-			else
-				ni->i_dealloc_clusters -= lcn_count;
 		}
 		if (err < 0)
 			return err;

-- 
2.56.1

