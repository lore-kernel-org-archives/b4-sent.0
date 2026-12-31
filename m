From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 20:21:31 +0100
Subject: [PATCH v8 2/9] ntfs: keep attribute writes out of filesystem
 reclaim
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ntfs-metadata-folio-nofs-v8-2-03cc4734122a@proton.me>
References: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
In-Reply-To: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Baolin Liu <liubaolin@kylinos.cn>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2807;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=3L/IfXdpqC5bzVwzzGrhzsqEXt/EL4tHiQE6NlR140U=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyz1Vb9Wr2r3sn9y9hw97HBng9LPNrS50g+OiPSL6sjW
 K9T//d/RykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACbSNZ/hn+bnxZOXuM8yiGxp
 +WOUt23uBZZtMl7rX3+08GjMmf9pZxjDX9maxS3lzrsqF+if2tYTyLlUZ4rFdrbwArHQ7Z9an3b
 eZQIA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_inode_attr_pwrite() allocates page cache folios with __GFP_FS, and
most callers hold an mrec_lock. __ntfs_create() and __ntfs_link(),
for example, hold the directory's mrec_lock while ntfs_ie_add() writes
an index block. Reclaim can then take the mrec_lock of an inode that
it evicts.

Run the write in a memalloc_nofs_save() scope.

Fixes: af0db57d4293 ("ntfs: update inode operations")
Cc: stable@vger.kernel.org
Reported-by: Baolin Liu <liubaolin12138@163.com>
Link: https://lore.kernel.org/all/377e2874-b139-4bb4-8b2b-fbaf2b4b3843@163.com/
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/inode.c | 32 +++++++++++++++++++++++++++++++-
 1 file changed, 31 insertions(+), 1 deletion(-)

diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index 33b23d66a99..44e4357a78b 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -9,6 +9,7 @@
 #include <linux/writeback.h>
 #include <linux/seq_file.h>
 #include <linux/mm.h>
+#include <linux/sched/mm.h>
 
 #include "lcnalloc.h"
 #include "time.h"
@@ -4166,7 +4167,8 @@ static s64 __ntfs_inode_non_resident_attr_pwrite(struct inode *vi,
 	return ret ? ret : written;
 }
 
-s64 ntfs_inode_attr_pwrite(struct inode *vi, s64 pos, s64 count, u8 *buf, bool sync)
+static s64 __ntfs_inode_attr_pwrite(struct inode *vi, s64 pos, s64 count,
+				    u8 *buf, bool sync)
 {
 	struct ntfs_inode *ni = NTFS_I(vi);
 	struct ntfs_inode *base_ni = ni->ext.base_ntfs_ino;
@@ -4270,6 +4272,34 @@ s64 ntfs_inode_attr_pwrite(struct inode *vi, s64 pos, s64 count, u8 *buf, bool s
 	return ret;
 }
 
+/**
+ * ntfs_inode_attr_pwrite - write to an attribute through its page cache
+ * @vi:		attribute inode to write to
+ * @pos:	byte offset in the attribute
+ * @count:	number of bytes to write
+ * @buf:	data to write
+ * @sync:	write the data of a non-resident attribute back before returning
+ *
+ * Return: the number of bytes written, or a negative error code.
+ */
+s64 ntfs_inode_attr_pwrite(struct inode *vi, s64 pos, s64 count, u8 *buf, bool sync)
+{
+	unsigned int nofs_flags;
+	s64 ret;
+
+	/*
+	 * Callers can hold the mrec_lock of the inode the attribute belongs
+	 * to, for example of a directory while ntfs_ie_add() writes an index
+	 * block. Reclaim takes an mrec_lock when it evicts an inode whose mft
+	 * record is still dirty, so keep the page cache allocations of the
+	 * write out of the filesystem.
+	 */
+	nofs_flags = memalloc_nofs_save();
+	ret = __ntfs_inode_attr_pwrite(vi, pos, count, buf, sync);
+	memalloc_nofs_restore(nofs_flags);
+	return ret;
+}
+
 struct folio *ntfs_get_locked_folio(struct address_space *mapping,
 		pgoff_t index, pgoff_t end_index, struct file_ra_state *ra)
 {

-- 
2.98.0

