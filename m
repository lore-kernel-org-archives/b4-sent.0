From: Artur Serhieiev <as211303@gmail.com>
Date: Sat, 02 Jan 2027 15:27:02 +0000
Subject: [PATCH 7.4.y 04/10] exfat: drain dirty pages after forced shutdown
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-exfat-data-loss-7-4-y-v1-4-baf50db3c0d7@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798903838; l=2781;
 i=as211303@gmail.com; s=20261221; h=from:subject:message-id;
 bh=Z+J1Q1qZHAdT4DBeA32lGItOr0X+6r/bbR+nWNaLaGw=;
 b=WvSnYqIuDfqKLRsw+/VLGj7cNUKJU9WQck+FrEgf+E/Opb24PsnL+GFjFTRl+TiBVugZpwOXH
 6c7AyW92S7+CYMkd4Gvx57gIqP9P7gUDUIS6byJsUgx0TWdVmO1iv9k
X-Developer-Key: i=as211303@gmail.com; a=ed25519;
 pk=oseO+TYUSXnekPutnatxoBBHJQJtL3v6MiPDrEoNTVc=
X-Endpoint-Received: by B4 Relay for as211303@gmail.com/20261221 with auth_id=1955
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Chi Zhiling <chizhiling@kylinos.cn>

commit 8948c0630bdde55574e8b47eaa8e587dadb6ae06 upstream.

A forced shutdown sets EXFAT_FLAGS_SHUTDOWN, after which
exfat_writepages() returns -EIO.  Pages dirtied before the shutdown can
then never be written back, so a writer throttled in
balance_dirty_pages() while extending valid_size sleeps forever.

Stuck stack:
  balance_dirty_pages+0x4f0/0xb40
  exfat_prepare_valid_range+0x43/0x140
  exfat_file_write_iter+0x413/0x520
  iter_file_splice_write+0x32d/0x5a0
  direct_splice_actor+0x51/0x270
  splice_direct_to_actor+0xf5/0x270
  do_splice_direct+0x76/0xc0
  vfs_copy_file_range+0x244/0x710
  __do_sys_copy_file_range+0xe6/0x240
  do_syscall_64+0x106/0x5f0
  entry_SYSCALL_64_after_hwframe+0x77/0x7f

Do not reject writeback up front.  Reject it per folio from
->writeback_range() instead: iomap then ends writeback and clears the
dirty state without issuing I/O, which lets the dirty limits drain and
unblocks the writer.

Write syscalls and page faults are still rejected in
exfat_file_write_iter() and exfat_page_mkwrite().  A write that is
already in progress may continue to dirty folios; writeback retires
them without I/O as described above.

Fixes: f761fcdd289d0 ("exfat: Implement sops->shutdown and ioctl")
Signed-off-by: Chi Zhiling <chizhiling@kylinos.cn>
Signed-off-by: Namjae Jeon <linkinjeon@kernel.org>
Signed-off-by: Artur Serhieiev <as211303@gmail.com>
---
 fs/exfat/inode.c |  6 ------
 fs/exfat/iomap.c | 11 ++++++++---
 2 files changed, 8 insertions(+), 9 deletions(-)

diff --git a/fs/exfat/inode.c b/fs/exfat/inode.c
index 531560175..2cc87b3fa 100644
--- a/fs/exfat/inode.c
+++ b/fs/exfat/inode.c
@@ -283,12 +283,6 @@ static int exfat_writepages(struct address_space *mapping,
 		.wbc		= wbc,
 		.ops		= &exfat_writeback_ops,
 	};
-	int ret;
-
-	ret = exfat_emergency_state(mapping->host->i_sb);
-	if (unlikely(ret))
-		return ret;
-
 	return iomap_writepages(&wpc);
 }
 
diff --git a/fs/exfat/iomap.c b/fs/exfat/iomap.c
index 4e6f3ed9d..72184ba22 100644
--- a/fs/exfat/iomap.c
+++ b/fs/exfat/iomap.c
@@ -249,11 +249,16 @@ DEFINE_IOMAP_ITER_NEXT_END(exfat_write_iomap_next, exfat_write_iomap_begin,
 static ssize_t exfat_writeback_range(struct iomap_writepage_ctx *wpc,
 		struct folio *folio, u64 offset, unsigned int len, u64 end_pos)
 {
+	struct inode *inode = wpc->inode;
+	int error;
+
+	error = exfat_emergency_state(inode->i_sb);
+	if (unlikely(error))
+		return error;
+
 	if (offset < wpc->iomap.offset ||
 	    offset >= wpc->iomap.offset + wpc->iomap.length) {
-		int error;
-
-		error = __exfat_iomap_begin(wpc->inode, offset, len,
+		error = __exfat_iomap_begin(inode, offset, len,
 				0, &wpc->iomap, false);
 		if (error)
 			return error;

-- 
2.98.0

