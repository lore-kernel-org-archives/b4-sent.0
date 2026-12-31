From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 20:21:38 +0100
Subject: [PATCH v8 9/9] ntfs: stop readdir in an index that is not a tree
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ntfs-metadata-folio-nofs-v8-9-03cc4734122a@proton.me>
References: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
In-Reply-To: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4253;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=5+ZRRNsT6gfBILFmuNO+u5TScNyWRXzrTAoNX7F1tts=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyz1daPdxu9rDL++eDtl8tx2ku8FkvO/TXjyyoX9VcNu
 l2bT02R6ChlYRDjYpAVU2Tp+H8jxCfk26dlcVp9MHNYmUCGMHBxCsBEunwZ/kefaZ9Z/dDp9aSH
 PPNOtNwuezrvR1mX4N5Pi084Gff7aExkZHh+4uz8zpdMtaHlyVqKxwVW/FrE633o/zZr+6/l4tP
 2zGcGAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In a damaged index, the entries of a block can all point to the same
child block. ntfs_readdir() then walks through that block once for each
of them. With 30 blocks that each point to the next one twice, that
is a billion times, with the mrec_lock of the directory held. The check
for unsorted names does not end this when none of the names is shown,
for example because all are DOS names.

Count the entries, and return -EIO when there are more than the index
has room for. If names were returned before that, go on after them, and
return the error at the end. The size of the index comes from the volume
too, so do not take it for larger than the volume or the device, and let
a fatal signal end the walk.

tests/ntfs_readdir_error.sh in linux-ntfs [1] takes seconds instead
of milliseconds without this change.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c | 40 ++++++++++++++++++++++++++++++++++++++++
 1 file changed, 40 insertions(+)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index f397f8b485b..2fab858aaa5 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -9,6 +9,7 @@
 
 #include <linux/blkdev.h>
 #include <linux/sched/mm.h>
+#include <linux/sched/signal.h>
 #include <linux/string.h>
 
 #include "collate.h"
@@ -689,6 +690,7 @@ static inline int ntfs_filldir(struct ntfs_volume *vol,
 
 struct ntfs_file_private {
 	bool end_in_iterate;
+	bool not_a_tree;
 	loff_t curr_pos;
 	u32 key_length;
 	struct file_name_attr key;
@@ -756,6 +758,25 @@ static int ntfs_ia_blocks_readahead(struct ntfs_inode *ia_ni, loff_t pos)
 	return 0;
 }
 
+/*
+ * Are there bytes for @nr entries in the index?  In a damaged one, several
+ * entries can point to the same block, and those in it as well.  The walk down
+ * all these ways takes hours, although the index is small.
+ */
+static bool ntfs_readdir_fits(struct ntfs_index_context *ictx, u64 nr)
+{
+	struct ntfs_inode *ndir = ictx->idx_ni;
+	struct ntfs_volume *vol = ndir->vol;
+	u64 size = vol->mft_record_size;
+
+	/* The size of the index can be wrong, too, and that of the volume. */
+	if (ictx->ia_ni)
+		size += min3((u64)i_size_read(VFS_I(ictx->ia_ni)),
+			     (u64)ntfs_cluster_to_bytes(vol, vol->nr_clusters),
+			     (u64)bdev_nr_bytes(vol->sb->s_bdev));
+	return nr * offsetof(struct index_entry, key.file_name.file_name) <= size;
+}
+
 /*
  * ntfs_readdir_fill - copy index entries of a directory to a buffer
  * @file:	open directory
@@ -789,6 +810,7 @@ static int ntfs_readdir_fill(struct file *file, const struct dir_context *actor,
 	struct rb_root ra_root = RB_ROOT;
 	struct file_ra_state *ra;
 	unsigned int nofs_flags;
+	u64 nr = 0;
 
 	*used = 0;
 	mutex_lock_nested(&ndir->mrec_lock, NTFS_INODE_MUTEX_PARENT);
@@ -934,6 +956,19 @@ static int ntfs_readdir_fill(struct file *file, const struct dir_context *actor,
 		if (!next)
 			break;
 nextdir:
+		if (!ntfs_readdir_fits(ictx, ++nr)) {
+			if (!private->not_a_tree)
+				ntfs_error(sb, "Index of directory inode %llu is not a tree.",
+					   ndir->mft_no);
+			private->not_a_tree = true;
+			err = -EIO;
+			goto out;
+		}
+		cond_resched();
+		if (fatal_signal_pending(current)) {
+			err = -EINTR;
+			goto out;
+		}
 		if (ie_pos < actor->pos) {
 			ie_pos += le16_to_cpu(next->length);
 			continue;
@@ -1075,7 +1110,10 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 			 */
 			private->key_length = 0;
 			private->end_in_iterate = false;
+			private->not_a_tree = false;
 		} else if (private->end_in_iterate) {
+			if (private->not_a_tree)
+				return -EIO;
 			kfree(file->private_data);
 			file->private_data = NULL;
 			return 0;
@@ -1154,6 +1192,8 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 		/* The error is about an entry that was not reached yet. */
 		if (stop)
 			err = 0;
+		else if (private->end_in_iterate && private->not_a_tree)
+			err = -EIO;
 		/*
 		 * getdents() drops an error if it returned names. The next call
 		 * then starts after them and meets it again.

-- 
2.98.0

