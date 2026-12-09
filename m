From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Wed, 09 Dec 2026 19:39:43 +0100
Subject: [PATCH] ntfs: write-protect the end-of-file page when a write
 extends the file
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-ntfs-write-pagecache-extend-v1-1-d637b8a31106@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNwQ7CIAzG8VdZeraRcWCbr2I8ACujHuoCqEuWv
 bswj/8vza87ZEpMGW7dDok+nPklNfpLBz5aWQh5rg1aadNrNaKUkPGbuBCudiFvfSSkrZDMOOj
 RTGoyQx8CVGFNFHg79fvj3/ntnuRLI9uFs5nQJSs+tqnh1/ODVBKO4we9mig0oAAAAA==
X-Change-ID: 20261208-ntfs-write-pagecache-extend-7286909671ff
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2172;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=VKtqvWl/hdeEWKJAat0PhjMjzf+34gNZiloulgISsVE=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzJBXmf9HWYlJZtP7REp35ix7f5XXVVGeEzHAUn7fz38
 doS0WnpHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZiIoxsjw3On1b9zWUyatCY9
 t8wVebHRJ81/S76d2n6r/lImtQr5lQx/hRo+vVkVtVT9KvcTyUCr2827DkQs6TtUGXW0LEt1gns
 tCwA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_expand_for_write() raises i_size through ntfs_attr_expand() before
the write copies its data, but does not call ntfs_pagecache_extend()
as an extending truncate and fallocate do. The page that held the old
end of file can then keep a writable PTE, so a store through a shared
mapping into that page past the old end of file does not go through
->page_mkwrite(). With 512-byte clusters the stored byte reads back
as zero after a remount.

Call ntfs_pagecache_extend() once the size is raised.

Fixes: fbd74e665e18 ("ntfs: file extension before write submission")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
The reproducer is tests/mmap_store_after_extend.py
in https://github.com/xerrni/linux-ntfs

On ntfs-next it loses the store in six cases at 512-byte clusters, and
with this patch all 95 checks pass. The patch also applies on top
of v7 of the delalloc fixes, with the same results.
---
 fs/ntfs/file.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index 31ff35176e0..d52ad509e99 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -827,6 +827,7 @@ static int ntfs_expand_for_write(struct ntfs_inode *ni, loff_t end)
 {
 	struct ntfs_volume *vol = ni->vol;
 	struct ntfs_inode *mrec_ni = ntfs_base_inode(ni);
+	loff_t old_size = i_size_read(VFS_I(ni));
 	loff_t prealloc_size = 0;
 	int err;
 
@@ -845,6 +846,14 @@ static int ntfs_expand_for_write(struct ntfs_inode *ni, loff_t end)
 	mutex_lock(&mrec_ni->mrec_lock);
 	err = ntfs_attr_expand(ni, end, prealloc_size);
 	mutex_unlock(&mrec_ni->mrec_lock);
+	/*
+	 * Write-protect the page that held the old end of file, so that the
+	 * next store to it through a shared mapping goes through
+	 * ->page_mkwrite(), as after truncate up and fallocate.
+	 */
+	if (!err)
+		ntfs_pagecache_extend(VFS_I(ni), old_size,
+				      i_size_read(VFS_I(ni)));
 
 	return err;
 }

---
base-commit: dfefdcb22d581ba4606caf43720efbca72d6dd59
change-id: 20261208-ntfs-write-pagecache-extend-7286909671ff

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

