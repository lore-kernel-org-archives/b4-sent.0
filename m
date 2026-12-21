From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 08:05:05 +0100
Subject: [PATCH v3 4/5] ntfs: do not end readdir early when the next entry
 was deleted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ntfs-metadata-folio-nofs-v3-4-4ba8d08cc8ed@proton.me>
References: <20261221-ntfs-metadata-folio-nofs-v3-0-4ba8d08cc8ed@proton.me>
In-Reply-To: <20261221-ntfs-metadata-folio-nofs-v3-0-4ba8d08cc8ed@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1770;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=D+dbh7jWpkbVraqD0560mmMeyr/1yqC5ND0YV7ceXGE=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN8/NCy+fpbl2eb3V5qQNDePTTCw7zI3WPFPrujol/c
 vmvdhRDRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACZSNY+R4fLsGMNKo4fTndfp
 sVtl/0/e5jCVjckz5XHbnyD/yV/3NTEyrC9Ntk+xjlII9smbkqh8e5mnru8sB9mvXEr1MbXXsk9
 wAAA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the user buffer is full, ntfs_readdir() saves the key of the next
entry, and the next call looks it up in the index. If another process
has deleted that name in between, the lookup returns -ENOENT and
ntfs_readdir() treats it as the end of the directory, so all the names
after it are missing. In a test that reads a directory of 3002 names
with a 1000-byte buffer, and deletes the next name after the first read,
getdents64() returned 17 names and then the end of the directory.

On -ENOENT, ntfs_index_lookup() leaves the context at the entry that
follows the missing key, or at the end of an index block, from where
ntfs_index_next() walks up. Continue from there.

Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c | 15 ++++++++++++++-
 1 file changed, 14 insertions(+), 1 deletion(-)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index 50e0c670039..76a3d40bb8f 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -833,8 +833,21 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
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

-- 
2.56.1

