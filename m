From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 20:21:33 +0100
Subject: [PATCH v8 4/9] ntfs: do not end readdir early when the next entry
 was deleted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ntfs-metadata-folio-nofs-v8-4-03cc4734122a@proton.me>
References: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
In-Reply-To: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3597;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=dEb2WiqTDgg16I2nEFgPiDabKVPgdrV2V2P0nZaC9Jc=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyz1Va/zS6fFOCSNH2qtsDiiMXkDy/q7M/GOrclyPnJs
 L3SeubYUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgIlcF2dkOHrBwkd5SrDxl86Z
 Z+yXz/n1eYv+Y6XEC1E3GFcYhlnrODL8TzV1LJCvVrokFXZsD6PTk+JDRz7PlTohnhymmWlusfM
 KCwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the user buffer is full, ntfs_readdir() saves the key of the next
entry for the next call. If that entry is deleted in between, the lookup
returns -ENOENT, which ntfs_readdir() takes for the end
of the directory. In a test with 3002 names, getdents64() returned only
17 of them.

On -ENOENT, ntfs_index_lookup() leaves the context at the entry after
the missing key, or at the end of an index block. Continue from there.
ntfs_index_next() needs the position of that entry in parent_pos,
so record it in ntfs_ie_lookup().

In a damaged index, that entry can be one that was already returned, and
the listing would never end. So log an error and end it when the key
to save does not sort after the key that the call started from.

Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c   | 38 ++++++++++++++++++++++++++++++++++++--
 fs/ntfs/index.c |  1 +
 2 files changed, 37 insertions(+), 2 deletions(-)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index 35dd60b26af..6106ca72721 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -11,6 +11,7 @@
 #include <linux/sched/mm.h>
 #include <linux/string.h>
 
+#include "collate.h"
 #include "dir.h"
 #include "mft.h"
 #include "ntfs.h"
@@ -832,8 +833,21 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 		err = ntfs_index_lookup(private->key,
 					le16_to_cpu(private->key_length),
 					ictx);
-		if (!err) {
+		if (!err || err == -ENOENT) {
 			next = ictx->entry;
+			/*
+			 * If the entry was deleted after the previous call,
+			 * this is the one that followed it, or the end of
+			 * an index block.
+			 */
+			if (next->flags & INDEX_ENTRY_END) {
+				next = ntfs_index_next(next, ictx);
+				if (IS_ERR_OR_NULL(next)) {
+					err = next ? PTR_ERR(next) : -ENOENT;
+					goto out;
+				}
+			}
+			err = 0;
 			/*
 			 * Update ie_pos with private->curr_pos
 			 * to make next d_off of dirent correct.
@@ -999,11 +1013,31 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 		/* Submit the name to the filldir callback. */
 		err = ntfs_filldir(vol, ndir, NULL, next, name, actor);
 		if (err) {
+			private = file->private_data;
+			/*
+			 * In a damaged index this key may not sort after the
+			 * one that this call started from. Looking it up would
+			 * then return the same names again, forever.
+			 */
+			if (private->key) {
+				int rc = ntfs_collate(vol, COLLATION_FILE_NAME,
+						      private->key,
+						      le16_to_cpu(private->key_length),
+						      &next->key,
+						      le16_to_cpu(next->key_length));
+
+				if (rc > 0 || (!rc && ie_pos > private->curr_pos)) {
+					ntfs_error(sb,
+						   "Index of directory inode %llu is not sorted.",
+						   ndir->mft_no);
+					err = 0;
+					break;
+				}
+			}
 			/*
 			 * Store index key value to file private_data to start
 			 * from current index offset on next round.
 			 */
-			private = file->private_data;
 			kfree(private->key);
 			private->key = kmemdup(&next->key.file_name,
 					le16_to_cpu(next->key_length),
diff --git a/fs/ntfs/index.c b/fs/ntfs/index.c
index 4edfa02fbfd..a294fb3491b 100644
--- a/fs/ntfs/index.c
+++ b/fs/ntfs/index.c
@@ -800,6 +800,7 @@ static int ntfs_ie_lookup(const void *key, const u32 key_len,
 	if (!(ie->flags & INDEX_ENTRY_NODE)) {
 		ntfs_debug("Index entry wasn't found.\n");
 		*ie_out = ie;
+		icx->parent_pos[icx->pindex] = item;
 		return -ENOENT;
 	}
 

-- 
2.98.0

