From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 19:48:45 +0900
Subject: [PATCH] f2fs: mark the device of blocks moved by move_data_block()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-f2fs-gc-mark-device-v1-1-468f612d80dd@samsung.com>
X-B4-Tracking: v=1; b=H4sIAIz4LGsC/x3MSwqAMAwA0atI1gZqlApeRVyUNqlB/NCCCNK7W
 1zO4s0LmZNyhql5IfGtWc+jRtc24Fd3REYNtYEM2Y5oQCHJGD3uLm0YqvCMI4+mN16cpQBVXol
 Fn/86L6V8cdSU6GUAAAA=
To: Jaegeuk Kim <jaegeuk@kernel.org>, Chao Yu <chao@kernel.org>
Cc: linux-f2fs-devel@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798109324; l=2028;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=RjOCCW/B2l1wCIJ/i/aK4MW6g30XWx+gLwr27CeHF8Q=;
 b=2U8uz+cgYRLzTn9MVUJzz9pASCXIfCLZJb3E1mDtJTXguULWRfRiAUo80ffjBDfyHfbesM6gv
 IxIbNNODbEbAdm41le//wIgGR8Nwo8qHzuA2PTnyD/KvgyFaklhZpsA
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a volume with several devices, fsync() and a checkpoint flush a
secondary device only if it is marked dirty. move_data_block(), which GC
uses for encrypted, verity, compressed and atomic files, sets no mark.

If GC moves such blocks to an unmarked device, a power cut after fsync()
or sync() can lose data that was safely on disk before.

Set the marks as do_write_block() does. fsync() with fsync_mode=strict
and the commit of an atomic write do not use the marks, so there only
sync() is fixed. fsync() also still does not wait for a write that GC
has not finished.

Fixes: 39d787bec4f7 ("f2fs: enhance multiple device flush")
Fixes: 1228b482c4ee ("f2fs: fix to flush multiple device in checkpoint")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Two null_blk devices with volatile caches, an encrypted file of 1,598
blocks on the first one. GC moved 960 of them to the second one. fsync()
or sync() followed 0.5 s later, then a power cut of both devices after
another second. Before, the 960 blocks read back as garbage in 6 of 6
runs. With the patch, no block was lost in 6 runs.

fstests in the default mode, with mode=lfs and with fsync_mode=strict show
no new failure. They ran with my other pending f2fs fixes applied.
---
 fs/f2fs/gc.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/fs/f2fs/gc.c b/fs/f2fs/gc.c
index 2d2d26eb60..6fd3d495eb 100644
--- a/fs/f2fs/gc.c
+++ b/fs/f2fs/gc.c
@@ -1527,6 +1527,9 @@ static int move_data_block(struct inode *inode, block_t bidx,
 	fio.new_blkaddr = newaddr;
 	f2fs_submit_cache_write(&fio);
 
+	/* fsync() looks up the atomic file, not its COW inode */
+	f2fs_update_device_state(fio.sbi, mapping->host->i_ino, newaddr, 1);
+
 	f2fs_update_iostat(fio.sbi, NULL, FS_GC_DATA_IO,
 					F2FS_BLKSIZE(fio.sbi));
 

---
base-commit: 7b9e3243d8c3b553e14c283d111f274308f8975a
change-id: 20261224-f2fs-gc-mark-device-7e7030cfa62d

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

