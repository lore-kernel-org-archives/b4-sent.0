From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 13:59:13 +0100
Subject: [PATCH v6 2/9] ntfs: keep attribute writes out of filesystem
 reclaim
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-ntfs-metadata-folio-nofs-v6-2-47e4585bdaf1@proton.me>
References: <20261222-ntfs-metadata-folio-nofs-v6-0-47e4585bdaf1@proton.me>
In-Reply-To: <20261222-ntfs-metadata-folio-nofs-v6-0-47e4585bdaf1@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Baolin Liu <liubaolin@kylinos.cn>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2779;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=VRCe0ENJL+He0LHCJkhgShbQOF7OmOjjAi4Mz/Fz5Ts=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmytEoUVe1+svyh+xNrp3beGTYKvFl597B556XlIlGB6Q
 O3/Fy9fdZSyMIhxMciKKbJ0/L8R4hPy7dOyOK0+mDmsTCBDGLg4BWAiFo8Z/lf9FavcqSOn+nz/
 Ym3B6PQs0bszVdi2XA1/eEsmXP6TOC/Df7/2DWkMl7+tmPv5mm37/GiR+Mn7WzOvRfwtre5oCtF
 W4AEA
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
Reported-by: Baolin Liu <liubaolin12138@163.com>
Link: https://lore.kernel.org/all/377e2874-b139-4bb4-8b2b-fbaf2b4b3843@163.com/
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/inode.c | 32 +++++++++++++++++++++++++++++++-
 1 file changed, 31 insertions(+), 1 deletion(-)

diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index e2618ef8426..40327e18c01 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -9,6 +9,7 @@
 #include <linux/writeback.h>
 #include <linux/seq_file.h>
 #include <linux/mm.h>
+#include <linux/sched/mm.h>
 
 #include "lcnalloc.h"
 #include "time.h"
@@ -4117,7 +4118,8 @@ static s64 __ntfs_inode_non_resident_attr_pwrite(struct inode *vi,
 	return ret ? ret : written;
 }
 
-s64 ntfs_inode_attr_pwrite(struct inode *vi, s64 pos, s64 count, u8 *buf, bool sync)
+static s64 __ntfs_inode_attr_pwrite(struct inode *vi, s64 pos, s64 count,
+				    u8 *buf, bool sync)
 {
 	struct ntfs_inode *ni = NTFS_I(vi);
 	struct ntfs_inode *base_ni = ni->ext.base_ntfs_ino;
@@ -4221,6 +4223,34 @@ s64 ntfs_inode_attr_pwrite(struct inode *vi, s64 pos, s64 count, u8 *buf, bool s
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
2.56.1

