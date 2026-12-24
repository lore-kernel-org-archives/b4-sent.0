From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 19:48:35 +0900
Subject: [PATCH 1/3] f2fs: flush all devices before an atomic commit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-f2fs-flush-devices-v1-1-f3429df74774@samsung.com>
References: <20261224-f2fs-flush-devices-v1-0-f3429df74774@samsung.com>
In-Reply-To: <20261224-f2fs-flush-devices-v1-0-f3429df74774@samsung.com>
To: Jaegeuk Kim <jaegeuk@kernel.org>, Chao Yu <chao@kernel.org>
Cc: Jingbo Fan <fanjingbo1@gmail.com>, Daeho Jeong <daeho43@gmail.com>, 
 linux-f2fs-devel@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798109314; l=5655;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=VXxdWLV5klwmj1EjcC0tGM9z/4uB84qvvSMbBdDslQM=;
 b=kAU39co8naI4zesfEHhFjCKz0Gvwr9fDj85hKuBAspzzB0Xoc/fyP0c0qKvUxTorfYnY7k5M+
 /HDnUbo9nZ4CiJIpS4rMQKXxhKKP2lhDVAzANBQJoKP6gBgFPaW5uUn
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a volume with several devices, REQ_PREFLUSH on the last node block of
an atomic commit only reaches the device of that block. A power cut can
then keep the new node blocks and lose the data on another device. The
file has neither the old nor the new content.

Flush all devices before the COW blocks replace the old ones, so that a
failed flush aborts the commit. Hold i_gc_rwsem until the node blocks are
written, so that GC cannot move the flushed blocks. Write the data back
before taking it, as that can need GC to move blocks of this file.

Fixes: e7c75ab099c8 ("f2fs: avoid out-of-order execution of atomic writes")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Two null_blk devices with volatile caches, data on the second one, power
cut 1 s after the last commit: 15 of 20 files lost their data before, 0 of
20 after. The commits wrote one node block each. 50 of them sent 50 and 1
flushes to the two devices before, 100 and 51 after.

Each commit now waits for one flush of all devices. In a QEMU guest, with
both devices on one NVMe SSD, the median commit took 0.08 ms before and
1.0 ms after with 20 ms between commits. For commits back to back it stays
at 1.4 ms, as they already waited for the flush of the commit before.

If the flush fails, the commit returns EIO and the file keeps its old
content. The dirty device marks cannot pick the devices here, as fsync()
with fsync_mode=nobarrier clears them without a flush.

A commit whose node blocks are on two devices can still be lost as a whole
after it returned, because nothing flushes the device of the earlier ones
after they are written. Recovery stops there, so later fsync() calls of
other files can be lost too, unless they flush that device. From reading
the code, the commit can also be lost on one device, if the earlier node
blocks went out in their own bio that is still in flight when the last one
is submitted. All of this is the same before this patch and needs its own
fix.

A GC write that is still in flight when the commit flushes is not covered,
also for blocks that the transaction did not write. With GC running on the
file at the same time, 7 of 30 commits lost such blocks. The code before
this patch does not wait for these writes either, and neither does fsync()
of an encrypted file.

Daeho Jeong's pending "f2fs: flush devices when a sync checkpoint is
skipped" adds a helper that flushes all devices. This can use it if that
goes in first.

This is for v6.1 and later. Kernels before v5.19 have no COW inode.
---
 fs/f2fs/file.c    | 15 ++++++++++++---
 fs/f2fs/segment.c | 28 +++++++++++++++++++++-------
 2 files changed, 33 insertions(+), 10 deletions(-)

diff --git a/fs/f2fs/file.c b/fs/f2fs/file.c
index 6993c30162..e2b71917f1 100644
--- a/fs/f2fs/file.c
+++ b/fs/f2fs/file.c
@@ -2765,9 +2765,18 @@ static int f2fs_ioc_commit_atomic_write(struct file *filp)
 	inode_lock(inode);
 
 	if (f2fs_is_atomic_file(inode)) {
-		ret = f2fs_commit_atomic_write(inode);
-		if (!ret)
-			ret = f2fs_do_sync_file(filp, 0, LLONG_MAX, 0, true);
+		/* this can need GC to free space, so do it without the lock */
+		ret = filemap_write_and_wait_range(inode->i_mapping, 0,
+						   LLONG_MAX);
+		if (!ret) {
+			/* GC must not move blocks until nodes are written */
+			f2fs_down_write(&F2FS_I(inode)->i_gc_rwsem[WRITE]);
+			ret = f2fs_commit_atomic_write(inode);
+			if (!ret)
+				ret = f2fs_do_sync_file(filp, 0, LLONG_MAX, 0,
+							true);
+			f2fs_up_write(&F2FS_I(inode)->i_gc_rwsem[WRITE]);
+		}
 
 		f2fs_abort_atomic_write_locked(inode, ret);
 	} else {
diff --git a/fs/f2fs/segment.c b/fs/f2fs/segment.c
index 6f4bdaec24..455ef1f5f6 100644
--- a/fs/f2fs/segment.c
+++ b/fs/f2fs/segment.c
@@ -408,21 +408,34 @@ static int __f2fs_commit_atomic_write(struct inode *inode)
 int f2fs_commit_atomic_write(struct inode *inode)
 {
 	struct f2fs_sb_info *sbi = F2FS_I_SB(inode);
-	struct f2fs_inode_info *fi = F2FS_I(inode);
+	struct f2fs_inode_info *cow_fi = F2FS_I(F2FS_I(inode)->cow_inode);
 	struct f2fs_lock_context lc;
 	int err;
 
-	err = filemap_write_and_wait_range(inode->i_mapping, 0, LLONG_MAX);
-	if (err)
-		return err;
+	/*
+	 * GC must not move the COW blocks after the flush. The caller holds
+	 * i_gc_rwsem of the atomic inode.
+	 */
+	f2fs_down_write_nested(&cow_fi->i_gc_rwsem[WRITE],
+			       SINGLE_DEPTH_NESTING);
+
+	/*
+	 * PREFLUSH on the last node block only reaches its device. Flush all
+	 * devices before the blocks are replaced, so a failure can abort.
+	 */
+	if (f2fs_is_multi_device(sbi)) {
+		err = f2fs_issue_flush(sbi, 0);
+		if (err)
+			goto out;
+	}
 
-	f2fs_down_write(&fi->i_gc_rwsem[WRITE]);
 	f2fs_lock_op(sbi, &lc);
 
 	err = __f2fs_commit_atomic_write(inode);
 
 	f2fs_unlock_op(sbi, &lc);
-	f2fs_up_write(&fi->i_gc_rwsem[WRITE]);
+out:
+	f2fs_up_write(&cow_fi->i_gc_rwsem[WRITE]);
 
 	return err;
 }
@@ -605,7 +618,7 @@ static int submit_flush_wait(struct f2fs_sb_info *sbi, nid_t ino)
 				GFP_NOFS | __GFP_NOFAIL);
 
 	for (i = 0; i < sbi->s_ndevs; i++) {
-		if (!f2fs_is_dirty_device(sbi, ino, i, FLUSH_INO))
+		if (ino && !f2fs_is_dirty_device(sbi, ino, i, FLUSH_INO))
 			continue;
 
 		bio_init(&flush_bio[i].bio, FDEV(i).bdev, NULL, 0,
@@ -671,6 +684,7 @@ static int issue_flush_thread(void *data)
 	goto repeat;
 }
 
+/* flush the devices that have dirty data of @ino, or all if @ino is 0 */
 int f2fs_issue_flush(struct f2fs_sb_info *sbi, nid_t ino)
 {
 	struct flush_cmd_control *fcc = SM_I(sbi)->fcc_info;

-- 
2.43.0

