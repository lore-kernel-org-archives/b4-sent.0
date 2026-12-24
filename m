From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 19:57:21 +0900
Subject: [PATCH] f2fs: don't wait for the EOF block if it is not on disk
 yet
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-f2fs-append-nowait-v1-1-2fe31f1ccc76@samsung.com>
X-B4-Tracking: v=1; b=H4sIAJD6LGsC/x3MMQqAMAxA0atIZgM2FEWvIg7VJpqlllZUEO9uc
 XzD/w9kTsoZhuqBxKdm3UOBqStYNhdWRvXFQA21hsiikGR0MXLwGPbL6YEyW8vcd2JmDyWMiUX
 vfzpO7/sB75Is3mQAAAA=
To: Jaegeuk Kim <jaegeuk@kernel.org>, Chao Yu <chao@kernel.org>
Cc: Jan Prusakowski <jprusakowski@google.com>, 
 linux-f2fs-devel@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798109840; l=4736;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=T5HXvh1xqsYS6Vt1qyQ0VuhlNYlcclArlOeELiDsYp8=;
 b=OiT8TWx8ahh1E+n6ToUi8BBdvU0xMoPYvxOOQECJOgLyXjX4IPDJd49NpJdQgQbOYBr+kllZW
 KHANR/MhpX6D49iY4pVM7n0MsFiZ3Z6bEntiga/dWg1q76CCztM68Pi
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Growing a file from an unaligned size writes the EOF block and waits, so
that old data behind the EOF cannot show up after a crash. This makes
every small append synchronous, in every fsync_mode.

A reserved block has no old data on disk. Zero its tail in the page cache
and leave it to normal writeback.

Blocks that are on disk still wait, and so do compressed and pinned files.
As with any new block, old data can show up if the power fails while its
first write is in flight.

Write requests until the last call returns, in a QEMU guest with a virtio
disk:

  workload                                    before    after
  20,000 appends of 100 bytes                 19,948        8
  100 bytes every 10 ms for 60 s               5,687       67
  5,000 inserts, growing SQLite WAL,
  synchronous=normal, no auto-checkpoint      10,522        2
  5,000 appends of 100 bytes + fdatasync      19,929   19,929

Fixes: 5eced87b7d19 ("f2fs: fix to zero post-EOF data when extending file size")
Fixes: fda0c0dcefc2 ("f2fs: do f2fs_zero_post_eof_page for all the time")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
In a QEMU guest with an NVMe SSD behind the virtio disk, the median 100
byte append without fsync() fell from 15 us to 1 us. With an fsync() after
every 100 appends the guest did 67,900 appends per second instead of 38,700
(median of 8 runs). With one after every 10 or every single append the rate
stayed the same. generic/794 passes, and fstests in the default mode, with
mode=lfs and with fsync_mode=strict show no new failure. They ran with my
other pending f2fs fixes applied.

Once the block has been written, an append into it still writes and waits,
as in the last row. So does growing a compressed or pinned file.

This also applies to fsync_mode=strict. The base writes the block before it
changes the size. Without that, four cases get weaker. Other newly written
blocks have the first three problems today.

- Data in the block that was never synced can read as zeros after a crash
  that keeps the larger size.

- If the first write of the block fails, the call that grew the file has
  already returned success. A later call such as fsync() returns the error.
  Old data can then show up in the whole block, today only before the old
  EOF. An O_DIRECT write that falls back to a buffered write also returns
  success.

- If a checkpoint, or a sync of another range of the file, completes while
  that write is in flight and the power fails, the whole block can hold old
  data.

- A store behind the EOF through a shared mapping that races with
  ftruncate() or F2FS_IOC_MOVE_RANGE can stay visible in the larger file.
  With write() and fallocate() it can today.

Jan Prusakowski's pending "f2fs: zero post-EOF data regardless of
fsync_mode when extending file size" never waits when a write starts at the
EOF. This patch still does if the block is on disk.

The patch looks the block up again because fill_zero() does not return its
address. Passing it up through the helpers would make the backport larger.

Commit fda0c0dcefc2 is in the dev branch. Both commits in Fixes: are marked
for stable.
---
 fs/f2fs/file.c | 18 ++++++++++++++++++
 1 file changed, 18 insertions(+)

diff --git a/fs/f2fs/file.c b/fs/f2fs/file.c
index 6993c30162..d8a1fb35a2 100644
--- a/fs/f2fs/file.c
+++ b/fs/f2fs/file.c
@@ -43,6 +43,7 @@ static int do_zero_post_eof_page(struct inode *inode, loff_t new_size)
 {
 	struct f2fs_sb_info *sbi = F2FS_I_SB(inode);
 	loff_t old_size = i_size_read(inode);
+	struct dnode_of_data dn;
 	unsigned int offset, len;
 	pgoff_t bidx;
 	int err;
@@ -67,6 +68,23 @@ static int do_zero_post_eof_page(struct inode *inode, loff_t new_size)
 	err = fill_zero(inode, bidx, offset, len);
 	if (err)
 		return err;
+
+	/*
+	 * A block that is still only reserved has no old data on disk, so
+	 * normal writeback can take care of it. A compressed cluster can have
+	 * data on disk behind a reserved block, and fallocate() on a pinned
+	 * file gives a reserved block an address without writing it.
+	 */
+	if (!f2fs_compressed_file(inode) && !f2fs_is_pinned_file(inode)) {
+		set_new_dnode(&dn, inode, NULL, NULL, 0);
+		err = f2fs_get_dnode_of_data(&dn, bidx, LOOKUP_NODE);
+		if (err)
+			return err;
+		f2fs_put_dnode(&dn);
+		if (dn.data_blkaddr == NEW_ADDR)
+			return 0;
+	}
+
 	return filemap_write_and_wait_range(inode->i_mapping,
 				old_size, old_size + len - 1);
 }

---
base-commit: 7b9e3243d8c3b553e14c283d111f274308f8975a
change-id: 20261224-f2fs-append-nowait-fb44ee97f1bd

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

