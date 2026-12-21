From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 09:14:00 +0100
Subject: [PATCH v4 4/5] ntfs: do not end readdir early when the next entry
 was deleted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ntfs-metadata-folio-nofs-v4-4-39397c0bd435@proton.me>
References: <20261221-ntfs-metadata-folio-nofs-v4-0-39397c0bd435@proton.me>
In-Reply-To: <20261221-ntfs-metadata-folio-nofs-v4-0-39397c0bd435@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2042;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=2ikcxmE75MVQ094aJUfRo4JnF5ZG47tTetzrlbuxrew=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyN+0e7L968YKi3Zy/XxuJX3ywfvt23U2jJ3tK4b48FO
 D30HeT8OkpZGMS4GGTFFFk6/t8I8Qn59mlZnFYfzBxWJpAhDFycAjCRj1WMDBMZZ+3YMOGHCbuV
 q1TGSjt53TnTriyx9StTDHxl2/+uiIfhr6wMs9mdc+/zFyhV/l15TSpGRXrqDQ2lJnUjFpVvB00
 qeAE=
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

Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c   | 15 ++++++++++++++-
 fs/ntfs/index.c |  1 +
 2 files changed, 15 insertions(+), 1 deletion(-)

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

