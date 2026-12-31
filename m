From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 20:21:32 +0100
Subject: [PATCH v8 3/9] ntfs: keep readdir out of filesystem reclaim
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ntfs-metadata-folio-nofs-v8-3-03cc4734122a@proton.me>
References: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
In-Reply-To: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Baolin Liu <liubaolin@kylinos.cn>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2470;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=EQvCe/5klAXAhCYbk4QU2PNFt9FMYSLDVnRm8ZtOPBo=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyz1Vb/3u8w8f0yj09DSpCd5ZhxuZjjO9Ul2aejz8wQU
 5kRFXuvo5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABOxXMbw37ml0pC7c6nR/eC0
 6TdCLj3+fNHkVfeZp3euda2KnXZtcyMjQwt/AfehqbrGF0qlXXI59jMJhVnsquQ6EfJ8d8Xu3st
 rmAE=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_readdir() holds the directory's mrec_lock while it allocates with
GFP_KERNEL. Up to v7.4 it also copies names to the user buffer under
the lock, where a page fault can allocate with __GFP_FS. Reclaim from
either can evict an inode whose mft record is still dirty and take
its mrec_lock.

Run the locked part in a memalloc_nofs_save() scope, which also covers
the page faults.

Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Cc: stable@vger.kernel.org
Reported-by: Baolin Liu <liubaolin12138@163.com>
Closes: https://lore.kernel.org/all/377e2874-b139-4bb4-8b2b-fbaf2b4b3843@163.com/
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index 3cf5274ed34..35dd60b26af 100644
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
@@ -798,9 +800,16 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 		return -ENOMEM;
 
 	mutex_lock_nested(&ndir->mrec_lock, NTFS_INODE_MUTEX_PARENT);
+	/*
+	 * Reclaim takes an mrec_lock when it evicts an inode whose mft record
+	 * is still dirty. Keep every allocation made under the lock out of the
+	 * filesystem, including those of the readahead below.
+	 */
+	nofs_flags = memalloc_nofs_save();
 	ictx = ntfs_index_ctx_get(ndir, I30, 4);
 	if (!ictx) {
 		kfree(name);
+		memalloc_nofs_restore(nofs_flags);
 		mutex_unlock(&ndir->mrec_lock);
 		return -ENOMEM;
 	}
@@ -809,6 +818,7 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	if (!ra) {
 		kfree(name);
 		ntfs_index_ctx_put(ictx);
+		memalloc_nofs_restore(nofs_flags);
 		mutex_unlock(&ndir->mrec_lock);
 		return -ENOMEM;
 	}
@@ -1040,6 +1050,7 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 	kfree(name);
 	kfree(nir);
 	kfree(ra);
+	memalloc_nofs_restore(nofs_flags);
 	mutex_unlock(&ndir->mrec_lock);
 	return err;
 }

-- 
2.98.0

