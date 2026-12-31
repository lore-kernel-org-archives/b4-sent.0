From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 18:11:39 +0100
Subject: [PATCH v9 07/16] ntfs: fix compressed writes past 2 GiB
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-ntfs-compress-fix-v9-7-42fb848c3f49@proton.me>
References: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
In-Reply-To: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1669;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=zjsSX5shwYu3AuHCCaHdGd0fl2fROXQwG/UZxU02ZVk=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyznmMvg9YFf1bhf3o1fuYuNbHdzqIn+WZmrvV/8qHh9
 HyPr+eedZSyMIhxMciKKbJ0/L8R4hPy7dOyOK0+mDmsTCBDGLg4BWAiEpcYGTbp3xL2kHzWWK3C
 t0B91vf6Lb+anr18eErmRPBioWN/49sZGa5+/b7CxOhzkLiNueTs7QlXVSIZbjht7ePIPy4V/vz
 sTw4A
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_compress_write() keeps the start of the compression block
in cb_off, which is an int. A position of 2 GiB or more does not fit
in it, so the page index computed from it is wrong. A write that covers
only part of a block then reads other pages instead of the pages
of the block. These lie past the end of the file or belong to another
part of it. ntfs_compress_write() copies the new data into them and
writes the result as the whole block, so the rest of the block is lost.

Reproducer: write 64 KiB of text at 2 GiB into a compressed file,
fsync, then overwrite 100 bytes inside it. With 4 KiB clusters the other
65436 bytes read back as zeroes, and with 512-byte clusters the other
8092 bytes of the 8 KiB block do.

Make cb_off a loff_t.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
Tested-by: Baolin Liu <liubaolin@kylinos.cn>
---
 fs/ntfs/compress.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index bd8dba3f615..94c91dae88a 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1634,8 +1634,9 @@ int ntfs_compress_write(struct ntfs_inode *ni, loff_t pos, size_t count,
 	struct folio *folio;
 	struct page **pages = NULL, *page;
 	int pages_per_cb;
-	int cb_size = ni->itype.compressed.block_size, cb_off, err = 0;
+	int cb_size = ni->itype.compressed.block_size, err = 0;
 	int i, ip;
+	loff_t cb_off;
 	size_t written = 0;
 	struct address_space *mapping = VFS_I(ni)->i_mapping;
 

-- 
2.98.0

