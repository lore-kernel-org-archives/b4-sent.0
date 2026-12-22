From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 13:59:15 +0100
Subject: [PATCH v6 4/9] ntfs: do not end readdir early when the next entry
 was deleted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-ntfs-metadata-folio-nofs-v6-4-47e4585bdaf1@proton.me>
References: <20261222-ntfs-metadata-folio-nofs-v6-0-47e4585bdaf1@proton.me>
In-Reply-To: <20261222-ntfs-metadata-folio-nofs-v6-0-47e4585bdaf1@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3598;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=AQT9KBV9cNSY7Zp+RAQom08LpLU36Rt19GyExO5dOtE=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmytEsWN1hNCJZ4szpA7FXj19u61sas7vJ6WsrzktVlw9
 kxodr9ARykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACZSk8XIsGtph2ObrBVTHuvu
 1PemEjxZz0UuSXovOi+ZmzM3hN34HMN/Z9+GX1/Erq/8+dtm0e8Hq1V/Tt3Cw7JQKc3KYUbAyZa
 ZHAA=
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
index 50e0c670039..c0853ae2136 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -11,6 +11,7 @@
 #include <linux/sched/mm.h>
 #include <linux/string.h>
 
+#include "collate.h"
 #include "dir.h"
 #include "mft.h"
 #include "ntfs.h"
@@ -833,8 +834,21 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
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
@@ -1000,11 +1014,31 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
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
index f80cd42ed0d..b951d8db6d6 100644
--- a/fs/ntfs/index.c
+++ b/fs/ntfs/index.c
@@ -788,6 +788,7 @@ static int ntfs_ie_lookup(const void *key, const u32 key_len,
 	if (!(ie->flags & INDEX_ENTRY_NODE)) {
 		ntfs_debug("Index entry wasn't found.\n");
 		*ie_out = ie;
+		icx->parent_pos[icx->pindex] = item;
 		return -ENOENT;
 	}
 

-- 
2.56.1

