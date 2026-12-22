From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:26:06 +0100
Subject: [PATCH v13 17/22] ntfs: zero a partly initialized cluster before
 raising initialized_size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v13-17-6c1c5ef47a43@proton.me>
References: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
In-Reply-To: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3242;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=FHW4cobek0NZ8JLQ7XPd6euSO2VcqZ4Z91zjmC2GGKs=;
 b=kA0DAAoWcwdpo3piFP8ByyZiAGspw5Ghyn/P5ZraRnoAAVk6RiJpgN7vDnJX1Yz7T/Xmlo4/7
 4h1BAAWCgAdFiEEiP/YVExU9vKmXiqOcwdpo3piFP8FAmspw5EACgkQcwdpo3piFP8ffwD/ShB5
 /8J7tkpzmHlTpI6wVCSKHkesJo95cgjna08mHLoBAKicHPw8BEOmXN6eQ/thHrzZH5F4xmEVPqc
 w9z+P6cII
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A buffered write that ends past the initialized size raises
initialized_size before it copies its data, and
__ntfs_extend_initialized_size() zeroes from the old initialized size
only up to the start of the write. When the write starts at or below
the old initialized size, the rest of the cluster that contains the old
initialized size is left untouched: its blocks in the page cache stay
clean, and on disk the cluster still holds old data. Writeback that runs
during the copy (the flusher, sync_file_range(), fadvise(DONTNEED))
writes only the dirty blocks of the cluster. If writeback allocates
the cluster, page faults and splice(), which do not wait for the inode
lock, can read the rest of the cluster from the disk. That range is now
below initialized_size, so they see data of deleted files.

Reproducer: fill the free space with a pattern and delete that data.
Write one block of a 1 to 4 KiB cluster, and then write the whole
cluster from a buffer that faults through userfaultfd. While the copy
waits, write the file back with sync_file_range(), drop the page, and
read the cluster through a shared mapping: the rest of the cluster shows
the pattern.

To fix this, also zero from the old initialized size to the end
of the cluster that contains it, but not past the new size, so that
those blocks are dirty and writeback writes them. This zeroes at most
one cluster for each write that extends a partly initialized cluster,
and the copy then overwrites the zeroed range.

Fixes: af0db57d4293 ("ntfs: update inode operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/inode.c | 16 +++++++++++++---
 1 file changed, 13 insertions(+), 3 deletions(-)

diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index 83c4303f850..ce81db2549a 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -2622,7 +2622,7 @@ int __ntfs_extend_initialized_size(struct inode *vi, const loff_t offset,
 {
 	struct ntfs_inode *ni = NTFS_I(vi);
 	struct ntfs_inode *mrec_ni = ntfs_base_inode(ni);
-	loff_t old_init_size, clear_size;
+	loff_t old_init_size, clear_size, zero_end;
 	unsigned long flags;
 	int err = 0;
 
@@ -2650,9 +2650,19 @@ int __ntfs_extend_initialized_size(struct inode *vi, const loff_t offset,
 		clear_size = max_t(loff_t, i_size_read(vi), new_size);
 		truncate_pagecache_range(vi, old_init_size, clear_size - 1);
 
-		if (old_init_size < offset) {
+		/*
+		 * Zero up to the write, and the rest of the cluster that holds
+		 * the old initialized size even where the write will copy
+		 * into it: the new size is set before the copy, and writeback
+		 * that allocates the cluster meanwhile writes only its dirty
+		 * blocks, so its other blocks below the new size would read
+		 * what the disk held there before.
+		 */
+		zero_end = round_up(old_init_size, ni->vol->cluster_size);
+		zero_end = max(offset, min(new_size, zero_end));
+		if (old_init_size < zero_end) {
 			err = iomap_zero_range(vi, old_init_size,
-					       offset - old_init_size,
+					       zero_end - old_init_size,
 					       NULL, ntfs_seek_iomap_next,
 					       &ntfs_iomap_folio_ops, NULL);
 			if (err)

-- 
2.56.1

