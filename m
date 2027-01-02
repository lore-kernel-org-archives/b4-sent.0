From: Artur Serhieiev <as211303@gmail.com>
Date: Sat, 02 Jan 2027 15:27:07 +0000
Subject: [PATCH 7.4.y 09/10] exfat: serialize file expansion with mmap
 write faults
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-exfat-data-loss-7-4-y-v1-9-baf50db3c0d7@gmail.com>
References: <20270102-exfat-data-loss-7-4-y-v1-0-baf50db3c0d7@gmail.com>
In-Reply-To: <20270102-exfat-data-loss-7-4-y-v1-0-baf50db3c0d7@gmail.com>
To: stable@vger.kernel.org, Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Sasha Levin <sashal@kernel.org>, Namjae Jeon <linkinjeon@kernel.org>
Cc: Chi Zhiling <chizhiling@kylinos.cn>, 
 Youling Tang <tangyouling@kylinos.cn>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 Christian Brauner <brauner@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, exfat@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Artur Serhieiev <as211303@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798903838; l=1747;
 i=as211303@gmail.com; s=20261221; h=from:subject:message-id;
 bh=5ngDo8tz9pc8xqFZdPqffrddNlA368SPcBkqRY94bvo=;
 b=UHeGnxbHPDUxPx1Boqojd0ntsGNJr2T1CBa7yqTZzfgA58dtzTNpcUypug6ZbEFyUeUvIXlEI
 mthsRLpSvkBDjgTrNqX7ulHJpTVP9MsbIJ5Cq4LzgYVg9BkF2260ZnM
X-Developer-Key: i=as211303@gmail.com; a=ed25519;
 pk=oseO+TYUSXnekPutnatxoBBHJQJtL3v6MiPDrEoNTVc=
X-Endpoint-Received: by B4 Relay for as211303@gmail.com/20261221 with auth_id=1955
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Namjae Jeon <linkinjeon@kernel.org>

commit 6bc2fae669e3ab45ffdcc6a48865bc16da3018d3 upstream.

File expansion changes allocation and i_size while mmap write faults
can initialize the invalid range. Cleaning only the old EOF folio does
not serialize the whole expansion with those faults.

Wait for direct I/O and hold invalidate_lock exclusively across cluster
allocation, EOF cleanup and the i_size update. Apply this to the common
expansion path used by ftruncate and fallocate.

Fixes: 98431d2cd1eb ("exfat: mark straddling folio RO and zero the post-EOF range")
Signed-off-by: Namjae Jeon <linkinjeon@kernel.org>
Signed-off-by: Artur Serhieiev <as211303@gmail.com>
---
 fs/exfat/file.c | 13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)

diff --git a/fs/exfat/file.c b/fs/exfat/file.c
index d19c38b78..f82fa55c1 100644
--- a/fs/exfat/file.c
+++ b/fs/exfat/file.c
@@ -81,7 +81,7 @@ static void exfat_pagecache_isize_extended(struct inode *inode, loff_t from,
 	folio_put(folio);
 }
 
-static int exfat_cont_expand(struct inode *inode, loff_t size)
+static int __exfat_cont_expand(struct inode *inode, loff_t size)
 {
 	int ret;
 	unsigned int num_clusters, new_num_clusters, last_clu;
@@ -158,6 +158,17 @@ static int exfat_cont_expand(struct inode *inode, loff_t size)
 	return -EIO;
 }
 
+static int exfat_cont_expand(struct inode *inode, loff_t size)
+{
+	int ret;
+
+	inode_dio_wait(inode);
+	filemap_invalidate_lock(inode->i_mapping);
+	ret = __exfat_cont_expand(inode, size);
+	filemap_invalidate_unlock(inode->i_mapping);
+	return ret;
+}
+
 /*
  * Preallocate space for a file. This implements exfat's fallocate file
  * operation, which gets called from sys_fallocate system call. User space

-- 
2.98.0

