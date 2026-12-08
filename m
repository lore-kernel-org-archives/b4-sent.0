From: Bryanna Marihugh <bryannamarihugh@manhattantech.edu>
Date: Tue, 08 Dec 2026 02:29:12 -0600
Subject: [PATCH v2] fat: flush with new writeback_inode() helper that sets
 I_SYNC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-fat-flush-isync-v2-1-4c3a831e5c97@manhattantech.edu>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQrCMBBFr1Jm7UgyYEldeQ/pIiQTM6CpJGmxl
 N7d2L3L9+C/v0HhLFzg2m2QeZEiU2pApw5ctOnBKL4xkKJeKxow2IrhOZeIUtbk0LIhw0obZgV
 t9c4c5HMU72PjKKVOeT0OFv2z/1uLRo394BQ5uhiv3O1lU7S12lTZxTP7GcZ937/avVQRtgAAA
 A==
X-Change-ID: 20261029-fat-flush-isync-ae828e018ee0
To: OGAWA Hirofumi <hirofumi@mail.parknet.co.jp>
Cc: Andrew Morton <akpm@linux-foundation.org>, Jan Kara <jack@suse.cz>, 
 Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>, linux-fsdevel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Bryanna Marihugh <bryannamarihugh@manhattantech.edu>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796718560; l=8399;
 i=bryannamarihugh@manhattantech.edu; s=20261029; h=from:subject:message-id;
 bh=3Y9Tf8As13T7Z2peV9COyIr93PmSW8GY2e86C/SdRLQ=;
 b=T2j00fwSQ/IGeiiWjwwhbphvWG1Ym2AN+KzNkgqbW3lFvflyKFkgp5g4v0uXr2C5Yu5pspj5U
 qV65h2hgnrdDDttXnKNO/njzWLDKRXsFqNdt3bEFgGPpc9WKPVC9vc/
X-Developer-Key: i=bryannamarihugh@manhattantech.edu; a=ed25519;
 pk=9KJhRQBfRNks2S9TlKp7eVVyWBMuygW2+Zzy+kMGOZw=
X-Endpoint-Received: by B4 Relay for bryannamarihugh@manhattantech.edu/20261029 with auth_id=1355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When FAT is mounted with flush, the current FAT writeback_inode()
does not set I_SYNC. The background flusher can begin writing the same
inode as the flush on close, causing request sizes to shrink.

udisks mounts FAT with flush. With cheap USB 3.0 drives this
behavior causes write speeds to drop by 2-3x.
Nicer drives with UASP and SATA SSD handle smaller writes without issue.

A new generic function writeback_inode() is created.
It does not wait on I/O, it sets I_SYNC and will hold close
while the background flusher is running on the same inode.
FAT's fat_flush_inodes() now calls it.
FAT's writeback_inode() is removed.

Copying a 3 GiB file to a USB 3 stick (PNY, 154b:00ed) on
v7.4-rc6, before 6.8-9.1 MB/s, after 17.2-18.0 MB/s.
Average write request size 293 KB before, 984 KB after.

Suggested-by: OGAWA Hirofumi <hirofumi@mail.parknet.co.jp>
Signed-off-by: Bryanna Marihugh <bryannamarihugh@manhattantech.edu>
---
This is a performance fix for cheap USB 3 sticks on FAT mounted with
flush (the udisks default). It stops close and the flusher from writing
the same file at the same time.

Tested on v7.4-rc6 (stock and patched), bare metal, same device.

I did tests with this machine's dirty_background_ratio=5 rather than the
default 10 to simulate a machine with less memory than mine. This gave a
3.9 GiB threshold, and I also did the tests with
dirty_background_bytes=256M and dirty_writeback_centisecs=100 to test a
worst case low memory machine.

PNY 32G USB 3.0 (usb-storage), copying a 3 GiB file 3x, then sync, MB/s
(requests and average size are from the third run, which was traced)

  5% threshold
    stock:  9.1, 8.6, 6.8     (10,736 requests, avg 293 KB)
    patch:  17.6, 17.2, 18.0  (3,199 requests, avg 984 KB)

  256 MB threshold
    stock:  8.1, 6.8, 6.6     (14,408 requests, avg 219 KB)
    patch:  17.6, 14.4, 14.6  (3,356 requests, avg 938 KB)

PNY 32G stick, copying 1000 x 1 MiB files 2x, then sync, MB/s

  5% threshold
    stock:  5.40, 5.40
    patch:  5.74, 5.62

Samsung SSD 870 EVO SATA, copying a 4 GiB file 3x, then sync, MB/s

  5% threshold
    stock:  336, 326, 328
    patch:  341, 324, 322

  256 MB threshold
    stock:  371, 372, 369
    patch:  377, 378, 360

870 EVO, copying 1000 x 1 MiB files 2x, then sync, MB/s

  5% threshold
    stock:  9.61, 9.60
    patch:  9.60, 9.61

PNY 32G stick, 3 GiB file, cp then umount right away,
average of 3 runs (5% threshold) and 5 runs (256 MB):

5% threshold   cp returns  dirty at close  umount   total
stock               441 s            3 MB   0.7 s   441 s
patch               181 s            1 MB   0.6 s   182 s

256 MB         cp returns  dirty at close  umount   total
stock               319 s            3 MB   0.7 s   320 s
patch               216 s            1 MB   0.6 s   216 s

Samsung SSD 870 EVO SATA, 4 GiB file, cp then umount right away,
average of 3 runs (5% threshold) and 5 runs (256 MB):

5% threshold   cp returns  dirty at close  in flight  umount   total
stock              12.9 s            3 MB       0 MB   1.2 s  14.1 s
patch              12.8 s            0 MB       0 MB   1.0 s  13.8 s

256 MB         cp returns  dirty at close  in flight  umount   total
stock              12.0 s            2 MB      23 MB   1.3 s  13.2 s
patch              11.7 s            0 MB       0 MB   1.1 s  12.8 s

These HDD tests were on an older merge window base (c339f4010dea), with
the same function. Disk positions were set to be the same.

WD Blue 500G 5400RPM HDD SATA
copying a 4 GiB file 3x, then sync, MB/s

  5% threshold
    stock:  90.4, 89.4, 90.5
    patch:  93.2, 92.2, 95.4

  256 MB threshold
    stock:  86.5, 85.1, 82.7
    patch:  100.9, 95.8, 97.3

WD Blue 500G, copying 1000 x 1 MiB files 2x, then sync, MB/s

  5% threshold
    stock:  9.46, 9.51
    patch:  9.47, 9.52

WD Blue 500G 5400RPM HDD SATA, 4 GiB file, cp then umount right away,
average of 3 runs (5% threshold) and 5 runs (256 MB):

5% threshold   cp returns  dirty at close  umount   total
stock              46.2 s            3 MB   0.8 s  47.0 s
patch              43.1 s            1 MB   1.2 s  44.3 s

256 MB         cp returns  dirty at close  umount   total
stock              50.5 s            3 MB   1.4 s  51.9 s
patch              44.7 s            1 MB   1.3 s  46.0 s

I am a sysadmin not a C dev haven't written it much since school and
used an LLM for help reading the writeback code, analysing the block
traces and reviewing and editing the patch and text and who to email. I
wrote my portion, reviewed and tested the change myself. OGAWA suggested
and wrote the new generic function in the v1 patch thread.
---
Changes in v2:
- Use new generic writeback_inode(), as suggested by OGAWA.
- New writeback_inode() does not wait for I/O to complete, still sets
  I_SYNC.
- Remove FAT's private writeback_inode().
- Redo benchmarks at v7.4-rc6, and add unmount times.
- Drop RFC.
- Link to v1: https://lore.kernel.org/r/20261029-fat-flush-isync-v1-1-69c02c258d0c@manhattantech.edu
---
 fs/fat/inode.c            | 21 ---------------------
 fs/fs-writeback.c         | 32 ++++++++++++++++++++++++++++++++
 include/linux/writeback.h |  1 +
 3 files changed, 33 insertions(+), 21 deletions(-)

diff --git a/fs/fat/inode.c b/fs/fat/inode.c
index 642e690632d8..572dace81ff6 100644
--- a/fs/fat/inode.c
+++ b/fs/fat/inode.c
@@ -1910,27 +1910,6 @@ int fat_fill_super(struct super_block *sb, struct fs_context *fc,
 
 EXPORT_SYMBOL_GPL(fat_fill_super);
 
-/*
- * helper function for fat_flush_inodes.  This writes both the inode
- * and the file data blocks, waiting for in flight data blocks before
- * the start of the call.  It does not wait for any io started
- * during the call
- */
-static int writeback_inode(struct inode *inode)
-{
-
-	int ret;
-
-	/* if we used wait=1, sync_inode_metadata waits for the io for the
-	* inode to finish.  So wait=0 is sent down to sync_inode_metadata
-	* and filemap_fdatawrite is used for the data blocks
-	*/
-	ret = sync_inode_metadata(inode, 0);
-	if (!ret)
-		ret = filemap_fdatawrite(inode->i_mapping);
-	return ret;
-}
-
 /*
  * write data and metadata corresponding to i1 and i2.  The io is
  * started but we do not wait for any of it to finish.
diff --git a/fs/fs-writeback.c b/fs/fs-writeback.c
index 15260cf2a29b..64c60eb123de 100644
--- a/fs/fs-writeback.c
+++ b/fs/fs-writeback.c
@@ -3103,6 +3103,38 @@ int write_inode_now(struct inode *inode, int sync)
 }
 EXPORT_SYMBOL(write_inode_now);
 
+/**
+ * writeback_inode - write an inode to disk without waiting
+ * @inode: the inode to write
+ *
+ * Write an inode and its data to disk without waiting for I/O to
+ * complete. Sets I_SYNC, waiting for it if writeback is already running,
+ * so the flusher does not write the inode at the same time.
+ *
+ * Note: sets for_sync, so only for filesystems that do not rely on a later
+ * ->sync_fs() for that flag.
+ *
+ * Return: 0 on success or a negative error code.
+ */
+int writeback_inode(struct inode *inode)
+{
+	struct writeback_control wbc = {
+		.nr_to_write = LONG_MAX,
+		.sync_mode = WB_SYNC_ALL,
+		.range_start = 0,
+		.range_end = LLONG_MAX,
+		.for_sync = 1,	/* don't wait for completion */
+	};
+
+	might_sleep();
+
+	if (!mapping_can_writeback(inode->i_mapping))
+		wbc.nr_to_write = 0;
+
+	return writeback_single_inode(inode, &wbc);
+}
+EXPORT_SYMBOL_GPL(writeback_inode);
+
 /**
  * sync_inode_metadata - write an inode to disk
  * @inode: the inode to sync
diff --git a/include/linux/writeback.h b/include/linux/writeback.h
index b749a9a5a5ee..1bb8682cf0fb 100644
--- a/include/linux/writeback.h
+++ b/include/linux/writeback.h
@@ -187,6 +187,7 @@ void wakeup_flusher_threads(enum wb_reason reason);
 void wakeup_flusher_threads_bdi(struct backing_dev_info *bdi,
 				enum wb_reason reason);
 void inode_wait_for_writeback(struct inode *inode);
+int writeback_inode(struct inode *inode);
 void inode_io_list_del(struct inode *inode);
 
 static inline xa_mark_t wbc_to_tag(struct writeback_control *wbc)

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261029-fat-flush-isync-ae828e018ee0

Best regards,
-- 
Bryanna Marihugh <bryannamarihugh@manhattantech.edu>

