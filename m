From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:37:19 +0100
Subject: [PATCH v7 3/9] ntfs: keep readdir out of filesystem reclaim
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-ntfs-metadata-folio-nofs-v7-3-7b0302ea8641@proton.me>
References: <20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me>
In-Reply-To: <20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Baolin Liu <liubaolin@kylinos.cn>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2524;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=OAS502RjXiacAKqWEUQKJ4jOVNFfVSuhit1XZKbeyfE=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5baZvGsyHzwSlz6WaD+RReDv3t33J74tn9P75UaK5
 JHttZZTO0pZGMS4GGTFFFk6/t8I8Qn59mlZnFYfzBxWJpAhDFycAjCRG6cY/tcyNR99/9ntgHHY
 vd0bJpeISyn3CdgsbeLl/bbTn/eUSx0jQ3OYrfG1vS+UW3ewikvz5zZu+PXJT0rZYXuK6/ulUf8
 mcgIA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_readdir() holds the directory's mrec_lock while it allocates with
GFP_KERNEL, reads ahead mft records and copies names to the user buffer,
where a page fault can allocate with __GFP_FS. Reclaim from any of these
can evict an inode whose mft record is still dirty and take
its mrec_lock.

Run the locked part in a memalloc_nofs_save() scope, which also covers
the page faults.

Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Reported-by: Baolin Liu <liubaolin12138@163.com>
Closes: https://lore.kernel.org/all/377e2874-b139-4bb4-8b2b-fbaf2b4b3843@163.com/
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c | 12 ++++++++++++
 1 file changed, 12 insertions(+)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index 2ff90852bcc..50e0c670039 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -8,6 +8,7 @@
  */
 
 #include <linux/blkdev.h>
+#include <linux/sched/mm.h>
 #include <linux/string.h>
 
 #include "dir.h"
@@ -761,6 +762,7 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	unsigned long index;
 	struct rb_root ra_root = RB_ROOT;
 	struct file_ra_state *ra;
+	unsigned int nofs_flags;
 
 	ntfs_debug("Entering for inode 0x%llx, fpos 0x%llx.",
 			ndir->mft_no, actor->pos);
@@ -798,9 +800,17 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 		return -ENOMEM;
 
 	mutex_lock_nested(&ndir->mrec_lock, NTFS_INODE_MUTEX_PARENT);
+	/*
+	 * Reclaim takes an mrec_lock when it evicts an inode whose mft record
+	 * is still dirty. Keep every allocation made under the lock out of the
+	 * filesystem, including those of the readahead below and of the page
+	 * faults when ntfs_filldir() copies names to the user buffer.
+	 */
+	nofs_flags = memalloc_nofs_save();
 	ictx = ntfs_index_ctx_get(ndir, I30, 4);
 	if (!ictx) {
 		kfree(name);
+		memalloc_nofs_restore(nofs_flags);
 		mutex_unlock(&ndir->mrec_lock);
 		return -ENOMEM;
 	}
@@ -809,6 +819,7 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	if (!ra) {
 		kfree(name);
 		ntfs_index_ctx_put(ictx);
+		memalloc_nofs_restore(nofs_flags);
 		mutex_unlock(&ndir->mrec_lock);
 		return -ENOMEM;
 	}
@@ -1040,6 +1051,7 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	kfree(name);
 	kfree(nir);
 	kfree(ra);
+	memalloc_nofs_restore(nofs_flags);
 	mutex_unlock(&ndir->mrec_lock);
 	return err;
 }

-- 
2.56.1

