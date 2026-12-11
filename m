From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Fri, 11 Dec 2026 01:49:27 +0100
Subject: [PATCH] ntfs: rename the extent inode slab cache
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-ntfs-slab-name-v1-1-046cfbb13253@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QrCMAyF4VcZuTa4VtHhq8gukjZzFY3SVBmMv
 bvrvPxDzjeDSU5icGlmyPJNll66hts1EEbSm2CKa4Nv/ck575CPqGUwtAcxKj0Fo+PQxfOhpc7
 DuntnGdK0mdf+3/bhu4RSofrBZIKcScNYT9Xbb6jKVGBZft4KbByWAAAA
X-Change-ID: 20261121-b4-ntfs-slab-name-d1bc8d730a82
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2622;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=DRLFqTRkijs6SjIPBNL1jFo/ZF3AsHozaEB2BBcxxAk=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmxpj+n82uEPciO1xTL5nTP3RzS/VTzJb+hQfrD0L/P9m
 zI8GnYdpSwMYlwMsmKKLB3/b4T4hHz7tCxOqw9mDisTyBAGLk4BmEjlDkaGD2dlF/f62Hs9uuhg
 sf9D0BTXymyfjgl7d8UWKkWaT70Yx8jQXljw4ESAuPWS3ZNnXtl/1rOs1eZBZ3zzb3M197V9mx9
 yAAA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs3 has created a slab cache named "ntfs_inode_cache" since
it was merged in v5.15. This driver creates a cache with the same name
for its extent inodes. Kconfig allows both drivers at the same time
(ntfs built in or as a module, ntfs3 as a module). When both are loaded
on a kernel with CONFIG_DEBUG_VM, the one that creates its cache second
triggers this warning, added by commit 4c39529663b9 ("slab: Warn
on duplicate cache names when DEBUG_VM=y"):

  kmem_cache of name 'ntfs_inode_cache' already exists
  WARNING: mm/slab_common.c:111 at __kmem_cache_create_args+0xb0/0x410

The cache is still created, but /proc/slabinfo and slabtop then show two
caches with the same name, even without CONFIG_DEBUG_VM. The classic
driver used this name too, but the warning came in v6.12, after
the driver was removed in v6.9, so it only appears now that the driver
is back.

Rename the cache to "ntfs_extent_inode_cache", after what it holds. Only
ntfs_alloc_extent_inode() allocates from it, and inodes for the VFS come
from ntfs_big_inode_cache. ntfs3's name is left alone because it has
been visible to users for years.

Fixes: 1e9ea7e04472 ("Revert "fs: Remove NTFS classic"")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
Tested on ntfs-next 4c99144c5e44, debug build with ntfs built in and ntfs3 as a module. On ntfs-next the slab_cache_names reproducer [1] sees the duplicate name in /proc/slabinfo and the warning in dmesg. With this patch it passes, and the other fs/ntfs reproducers in the same repository show no regressions.

[1] https://github.com/xerrni/linux-ntfs/blob/03b1e1d92c03/tests/slab_cache_names.sh
---
 fs/ntfs/super.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/fs/ntfs/super.c b/fs/ntfs/super.c
index 39ff56cecf6..c091825e2c7 100644
--- a/fs/ntfs/super.c
+++ b/fs/ntfs/super.c
@@ -3045,7 +3045,7 @@ static void ntfs_workqueue_destroy(void)
 static const char ntfs_index_ctx_cache_name[] = "ntfs_index_ctx_cache";
 static const char ntfs_attr_ctx_cache_name[] = "ntfs_attr_ctx_cache";
 static const char ntfs_name_cache_name[] = "ntfs_name_cache";
-static const char ntfs_inode_cache_name[] = "ntfs_inode_cache";
+static const char ntfs_inode_cache_name[] = "ntfs_extent_inode_cache";
 static const char ntfs_big_inode_cache_name[] = "ntfs_big_inode_cache";
 
 static int __init init_ntfs_fs(void)

---
base-commit: 4c99144c5e44ef57c3f620b0e0451f6e61780800
change-id: 20261121-b4-ntfs-slab-name-d1bc8d730a82

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

