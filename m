From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 18:11:43 +0100
Subject: [PATCH v9 11/16] ntfs: refuse a store through a mapping of a
 compressed file
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-ntfs-compress-fix-v9-11-42fb848c3f49@proton.me>
References: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
In-Reply-To: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1653;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=cK0h0mjILPdINHPlQeVtPv9ILA7qjvXt+BfVrWEngTg=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyznuN3b3KxnV/Syh/3VGVHu/vubyXLtTbsu7Rzp3PO8
 egjco8COkpZGMS4GGTFFFk6/t8I8Qn59mlZnFYfzBxWJpAhDFycAjCRm0oM//PDHWYomgRd3u6a
 6daW9jio97PR0YtHtne/fv6xx/Zz/yeGf7q/nG2jpiSVR32Tk/CcsZnz5uTwL97vXIO2+plr/2/
 n4wAA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs does not support mmap() of compressed files. However, an empty file
can be mapped first and marked compressed with the system.ntfs_attrib
xattr afterwards. A store through that mapping then dirties a page
of a compressed file. Writeback writes the page as it is over
the compressed data, and the block cannot be read any more.

Refuse the write fault. The file is empty when it becomes compressed,
so no page can be mapped writable before that. A write that raises
the size takes the invalidate lock, so a fault that finds the new size
under that lock also finds the flag.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/file.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)

diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index c3640e7e465..7ffbff08292 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -1255,7 +1255,15 @@ static vm_fault_t ntfs_filemap_page_mkwrite(struct vm_fault *vmf)
 	 * exclusively while invalidating pagecache and changing extents.
 	 */
 	filemap_invalidate_lock_shared(mapping);
-	ret = iomap_page_mkwrite(vmf, ntfs_page_mkwrite_iomap_next, NULL);
+	/*
+	 * An empty file can become compressed after it was mapped.  Look under
+	 * the lock, which a write takes to raise the size of the file.
+	 */
+	if (NInoCompressed(NTFS_I(inode)))
+		ret = VM_FAULT_SIGBUS;
+	else
+		ret = iomap_page_mkwrite(vmf, ntfs_page_mkwrite_iomap_next,
+					 NULL);
 	filemap_invalidate_unlock_shared(mapping);
 	sb_end_pagefault(inode->i_sb);
 	return ret;

-- 
2.98.0

