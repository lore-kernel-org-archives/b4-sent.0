From: Christopher Lusk <clusk@northecho.dev>
Date: Thu, 17 Dec 2026 08:34:55 -0500
Subject: [PATCH v6 1/4] iomap: add a flags argument to iomap_zero_range()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-ext4-eintr-v6-1-f54730d2cbb5@northecho.dev>
References: <20261217-b4-ext4-eintr-v6-0-f54730d2cbb5@northecho.dev>
In-Reply-To: <20261217-b4-ext4-eintr-v6-0-f54730d2cbb5@northecho.dev>
To: Christian Brauner <brauner@kernel.org>, Theodore Ts'o <tytso@mit.edu>, 
 Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Christoph Hellwig <hch@infradead.org>, Michal Hocko <mhocko@suse.com>, 
 Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Carlos Maiolino <cem@kernel.org>, 
 Andreas Gruenbacher <agruenba@redhat.com>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 Zhan Xusheng <zhanxusheng1024@gmail.com>, Jonathan Corbet <corbet@lwn.net>, 
 linux-ext4@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-fsdevel@vger.kernel.org, linux-mm@kvack.org, 
 linux-doc@vger.kernel.org, gfs2@lists.linux.dev, ntfs3@lists.linux.dev, 
 ntfs@lists.linux.dev, exfat@lists.linux.dev, 
 Christopher Lusk <clusk@northecho.dev>, Christoph Hellwig <hch@lst.de>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514504; l=6900;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=gqhbR80Cgw2PeioFAyO5yzHzyskPUAlhzkSqksfhxJ4=;
 b=Pry4eFu/0vwA5vHVHujvR8w122Zj81+9B9IW9X9Fgw8JLAUQ3wKz1rRETsscIN97oKDlJRUH2
 bKoMmhylsYCA1rQHe4fLdTj5Hps9Rqnff+j2lWqC2SEQJvFnmeptnhU
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a flags argument that is ORed into the iter flags. All callers pass
0, and any other value is rejected for now.

No functional change.

Suggested-by: Christoph Hellwig <hch@infradead.org>
Signed-off-by: Christopher Lusk <clusk@northecho.dev>
Reviewed-by: Christoph Hellwig <hch@lst.de>
---
 fs/ext4/inode.c        |  2 +-
 fs/gfs2/bmap.c         |  2 +-
 fs/iomap/buffered-io.c | 10 +++++++---
 fs/ntfs/file.c         |  4 ++--
 fs/ntfs/inode.c        |  2 +-
 fs/ntfs/iomap.c        |  2 +-
 fs/ntfs3/file.c        |  7 ++++---
 fs/xfs/xfs_iomap.c     |  2 +-
 include/linux/iomap.h  |  3 ++-
 9 files changed, 20 insertions(+), 14 deletions(-)

diff --git a/fs/ext4/inode.c b/fs/ext4/inode.c
index 07a62d8569d3..109eebfe87d3 100644
--- a/fs/ext4/inode.c
+++ b/fs/ext4/inode.c
@@ -4906,7 +4906,7 @@ static int ext4_block_iomap_zero_range(struct inode *inode, loff_t from,
 
 	ret = iomap_zero_range(inode, from, length, did_zero,
 			       ext4_iomap_zero_next, &ext4_iomap_write_ops,
-			       NULL);
+			       NULL, 0);
 	if (ret)
 		return ret;
 
diff --git a/fs/gfs2/bmap.c b/fs/gfs2/bmap.c
index 09884f698d91..b233e6eb3745 100644
--- a/fs/gfs2/bmap.c
+++ b/fs/gfs2/bmap.c
@@ -1321,7 +1321,7 @@ static int gfs2_block_zero_range(struct inode *inode, loff_t from, loff_t length
 		return 0;
 	length = min(length, inode->i_size - from);
 	return iomap_zero_range(inode, from, length, NULL, gfs2_iomap_next,
-			&gfs2_iomap_write_ops, NULL);
+			&gfs2_iomap_write_ops, NULL, 0);
 }
 
 int gfs2_clear_beyond_eof(struct inode *inode, loff_t end)
diff --git a/fs/iomap/buffered-io.c b/fs/iomap/buffered-io.c
index 25915c0f5e1c..06d64417b18c 100644
--- a/fs/iomap/buffered-io.c
+++ b/fs/iomap/buffered-io.c
@@ -1770,14 +1770,15 @@ EXPORT_SYMBOL_GPL(iomap_fill_dirty_folios);
 int
 iomap_zero_range(struct inode *inode, loff_t pos, loff_t len, bool *did_zero,
 		iomap_iter_next_fn next,
-		const struct iomap_write_ops *write_ops, void *private)
+		const struct iomap_write_ops *write_ops, void *private,
+		unsigned int flags)
 {
 	struct folio_batch fbatch;
 	struct iomap_iter iter = {
 		.inode		= inode,
 		.pos		= pos,
 		.len		= len,
-		.flags		= IOMAP_ZERO,
+		.flags		= IOMAP_ZERO | flags,
 		.private	= private,
 		.fbatch		= &fbatch,
 	};
@@ -1785,6 +1786,9 @@ iomap_zero_range(struct inode *inode, loff_t pos, loff_t len, bool *did_zero,
 	int ret;
 	bool range_dirty;
 
+	if (WARN_ON_ONCE(flags))
+		return -EINVAL;
+
 	folio_batch_init(&fbatch);
 
 	/*
@@ -1830,7 +1834,7 @@ iomap_truncate_page(struct inode *inode, loff_t pos, bool *did_zero,
 	if (!off)
 		return 0;
 	return iomap_zero_range(inode, pos, blocksize - off, did_zero, next,
-			write_ops, private);
+			write_ops, private, 0);
 }
 EXPORT_SYMBOL_GPL(iomap_truncate_page);
 
diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index 1861d0f07fef..7f7f4ca8ac52 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -1323,7 +1323,7 @@ static int ntfs_punch_hole(struct ntfs_inode *ni, int mode, loff_t offset,
 				   end_offset);
 			err = iomap_zero_range(vi, offset, to - offset,
 					       NULL, ntfs_seek_iomap_next,
-					       &ntfs_iomap_folio_ops, NULL);
+					       &ntfs_iomap_folio_ops, NULL, 0);
 			if (err < 0)
 				goto out;
 		}
@@ -1339,7 +1339,7 @@ static int ntfs_punch_hole(struct ntfs_inode *ni, int mode, loff_t offset,
 		if (from < ni->initialized_size) {
 			err = iomap_zero_range(vi, from, end_offset - from,
 					       NULL, ntfs_seek_iomap_next,
-					       &ntfs_iomap_folio_ops, NULL);
+					       &ntfs_iomap_folio_ops, NULL, 0);
 			if (err < 0)
 				goto out;
 		}
diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index b799e6668a69..6a12ea170280 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -2597,7 +2597,7 @@ static int __ntfs_extend_initialized_size(struct inode *vi,
 			err = iomap_zero_range(vi, old_init_size,
 					       offset - old_init_size,
 					       NULL, ntfs_seek_iomap_next,
-					       &ntfs_iomap_folio_ops, NULL);
+					       &ntfs_iomap_folio_ops, NULL, 0);
 			if (err)
 				goto out;
 		}
diff --git a/fs/ntfs/iomap.c b/fs/ntfs/iomap.c
index b459d3e6e5fa..8b4941c10339 100644
--- a/fs/ntfs/iomap.c
+++ b/fs/ntfs/iomap.c
@@ -368,7 +368,7 @@ static int ntfs_zero_range(struct inode *inode, loff_t offset, loff_t length)
 				NULL,
 				ntfs_zero_read_iomap_next,
 				&ntfs_zero_iomap_folio_ops,
-				NULL);
+				NULL, 0);
 }
 
 static int ntfs_write_simple_iomap_begin_non_resident(struct inode *inode, loff_t offset,
diff --git a/fs/ntfs3/file.c b/fs/ntfs3/file.c
index 6c84a3e1c7fe..91c7ebd40378 100644
--- a/fs/ntfs3/file.c
+++ b/fs/ntfs3/file.c
@@ -319,7 +319,8 @@ static int ntfs_extend_initialized_size(struct file *file,
 	}
 
 	err = iomap_zero_range(inode, valid, new_valid - valid, NULL,
-			       ntfs_iomap_next, &ntfs_iomap_folio_ops, NULL);
+			       ntfs_iomap_next, &ntfs_iomap_folio_ops, NULL,
+			       0);
 	if (err) {
 		ni->i_valid = valid;
 		ntfs_inode_warn(inode,
@@ -559,7 +560,7 @@ static long ntfs_fallocate(struct file *file, int mode, loff_t vbo, loff_t len)
 		if (tmp > from) {
 			err = iomap_zero_range(inode, from, tmp - from, NULL,
 					       ntfs_iomap_next,
-					       &ntfs_iomap_folio_ops, NULL);
+					       &ntfs_iomap_folio_ops, NULL, 0);
 			if (err)
 				goto out;
 		}
@@ -577,7 +578,7 @@ static long ntfs_fallocate(struct file *file, int mode, loff_t vbo, loff_t len)
 		if (vbo < end_a && end_a < end) {
 			err = iomap_zero_range(inode, end_a, end - end_a, NULL,
 					       ntfs_iomap_next,
-					       &ntfs_iomap_folio_ops, NULL);
+					       &ntfs_iomap_folio_ops, NULL, 0);
 			if (err)
 				goto out;
 		}
diff --git a/fs/xfs/xfs_iomap.c b/fs/xfs/xfs_iomap.c
index 50eae7ff6145..5e334cb6df18 100644
--- a/fs/xfs/xfs_iomap.c
+++ b/fs/xfs/xfs_iomap.c
@@ -2392,7 +2392,7 @@ xfs_zero_range(
 				      xfs_dax_write_iomap_next);
 	return iomap_zero_range(inode, pos, len, did_zero,
 			xfs_buffered_write_iomap_next, &xfs_iomap_write_ops,
-			ac);
+			ac, 0);
 }
 
 int
diff --git a/include/linux/iomap.h b/include/linux/iomap.h
index 78a1b7603a4f..6d1146890911 100644
--- a/include/linux/iomap.h
+++ b/include/linux/iomap.h
@@ -453,7 +453,8 @@ unsigned int iomap_fill_dirty_folios(struct iomap_iter *iter, loff_t *start,
 		loff_t end, unsigned int *iomap_flags);
 int iomap_zero_range(struct inode *inode, loff_t pos, loff_t len,
 		bool *did_zero, iomap_iter_next_fn next,
-		const struct iomap_write_ops *write_ops, void *private);
+		const struct iomap_write_ops *write_ops, void *private,
+		unsigned int flags);
 int iomap_truncate_page(struct inode *inode, loff_t pos, bool *did_zero,
 		iomap_iter_next_fn next,
 		const struct iomap_write_ops *write_ops, void *private);

-- 
2.56.1

