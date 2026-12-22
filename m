From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:26:10 +0100
Subject: [PATCH v13 21/22] ntfs: zero the clusters fallocate() adds before
 the runlist shows them
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v13-21-6c1c5ef47a43@proton.me>
References: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
In-Reply-To: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Baolin Liu <liubaolin@kylinos.cn>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3307;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=ngKJy8vpO34OXMocFd8Gafi+9d6ro5gK1gZ+41TTyPw=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNwxPlViZ9iN5j3XJUenVdivnVvRU7n5omn7T6ZJlsw
 H7+0I2ijlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAEyE5zUjw4vFHwtmGvku0+Ke
 Ea9+d6t5wNLzb5eImH+2SizaGn5K8AfDP4PGN9H2a15oesqtVp4rMfneWu5nyRtEtpR/4pTiOeL
 6lh0A
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_attr_fallocate() fills the holes below initialized_size with
ntfs_attr_map_cluster(). That puts the new clusters into the runlist,
and ntfs_attr_fallocate() zeroes them on disk only afterwards. When
ntfs_dio_zero_range() fails, fallocate() returns the error, but
the clusters stay mapped, so reads of the former hole return what
the clusters held before, data of deleted files.

Pass zero_new to ntfs_attr_map_cluster(), as write faults do. It zeroes
the clusters before it merges them into the runlist, and frees them when
the zeroing fails, so the range stays a hole. The zeroing now runs under
mrec_lock and the runlist lock, so fill a large hole in steps of at most
16 MiB, the limit writeback uses for one mapping.

Reproducer: fill the free space with a file of a marker pattern and
delete that file, punch a hole of 896 KiB into a 1 MiB file, and make
the device fail writes (dm-flakey) while fallocate() fills the hole.
fallocate() fails with EIO, and then all 917504 bytes of the hole read
as the marker with 4 KiB and 64 KiB clusters, and 506368 of them with
512-byte clusters. With this patch the range reads as zeroes.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Reported-by: Baolin Liu <liubaolin@kylinos.cn>
Closes: https://lore.kernel.org/all/ac9b6f2b-9edb-42d4-9a27-d22b2b65a44b@163.com/
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c | 18 ++++++------------
 1 file changed, 6 insertions(+), 12 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index dc258790fe0..26429b690ff 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -6316,6 +6316,7 @@ int ntfs_attr_fallocate(struct ntfs_inode *ni, loff_t start, loff_t byte_len, bo
 	s64 vcn_start, vcn_end, vcn_uninit, vcn, try_alloc_cnt;
 	s64 lcn, alloc_cnt;
 	s64 rl_lcn, rl_length, rl_vcn;
+	s64 zero_max = max_t(s64, 1, ntfs_bytes_to_cluster(vol, SZ_16M));
 	int err = 0;
 	struct runlist_element *rl;
 	bool balloc;
@@ -6394,7 +6395,9 @@ int ntfs_attr_fallocate(struct ntfs_inode *ni, loff_t start, loff_t byte_len, bo
 
 	/*
 	 * we have to allocate clusters for holes and delayed within initialized_size,
-	 * and zero out the clusters only for the holes.
+	 * and zero out the clusters only for the holes.  They are zeroed
+	 * before the runlist shows them, with the runlist locked, so a large
+	 * hole is filled in steps.
 	 */
 	vcn = vcn_start;
 	while (vcn < vcn_uninit) {
@@ -6426,22 +6429,13 @@ int ntfs_attr_fallocate(struct ntfs_inode *ni, loff_t start, loff_t byte_len, bo
 						NTFS_INODE_MUTEX_NORMAL);
 				down_write(&ni->runlist.lock);
 				err = ntfs_attr_map_cluster(ni, vcn, &lcn, &alloc_cnt,
-							    try_alloc_cnt, &balloc, false, false,
-							    false);
+							    min(try_alloc_cnt, zero_max),
+							    &balloc, false, false, true);
 				up_write(&ni->runlist.lock);
 				mutex_unlock(&base_ni->mrec_lock);
 				if (err)
 					goto out;
 
-				if (balloc) {
-					err = ntfs_dio_zero_range(VFS_I(ni),
-								  lcn << vol->cluster_size_bits,
-								  alloc_cnt <<
-								  vol->cluster_size_bits);
-					if (err)
-						goto out;
-				}
-
 				if (fatal_signal_pending(current))
 					goto signal_out;
 

-- 
2.56.1

