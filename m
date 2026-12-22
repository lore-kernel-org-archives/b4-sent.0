From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:37:41 +0100
Subject: [PATCH v8 15/16] ntfs: do not give a small compressed file 4 GiB
 of allocated size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v8-15-5d8186590318@proton.me>
References: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1561;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=gSSCuD8hDXZPgu6G112eWSUtJ4G/HgP0tdBRYgEahj0=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5Z43z79YcoV/qf4q5zXZj1m5lrYc9pTIVp61h/+7+
 47p6wo1OkpZGMS4GGTFFFk6/t8I8Qn59mlZnFYfzBxWJpAhDFycAjCRiWcYGf4+3v3M0eWAXlHp
 LvHWvxX6CZu6JLe/3vO9YOJcN9G8sIkMf6V6BYS6Pk/Y+1rnxCzvB+x1OzMr492+bN5iuPznQY5
 sPRYA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_expand_for_write() rounds the new size of a compressed file up
to its compression block. A resident file has no compression unit yet,
so the block size is zero and round_up() returns 4 GiB. When a write
makes such a file non-resident, it gets an allocated size of 4 GiB. No
clusters are lost, since all but the first block is a hole.

Use the unit that the conversion sets.

Reproducer: create a 100 byte file in a compressed directory with
ntfs-3g and append 700 bytes to it with this driver.

Fixes: fbd74e665e18 ("ntfs: file extension before write submission")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/file.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index 1d900eeb45a..65bca709ba0 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -858,9 +858,13 @@ static int ntfs_expand_for_write(struct ntfs_inode *ni, loff_t end)
 		return 0;
 
 	if (NInoCompressed(ni)) {
+		u32 cb_size = ni->itype.compressed.block_size;
+
+		/* Not set for a resident file, which has no unit yet. */
+		if (!cb_size)
+			cb_size = vol->cluster_size << STANDARD_COMPRESSION_UNIT;
 		if (end > ni->allocated_size)
-			prealloc_size = round_up(end,
-						 ni->itype.compressed.block_size);
+			prealloc_size = round_up(end, cb_size);
 	} else if (end > ni->allocated_size &&
 		   end < ni->allocated_size + vol->preallocated_size) {
 		prealloc_size = ni->allocated_size + vol->preallocated_size;

-- 
2.56.1

