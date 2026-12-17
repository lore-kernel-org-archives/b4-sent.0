From: Christopher Lusk <clusk@northecho.dev>
Date: Thu, 17 Dec 2026 08:34:57 -0500
Subject: [PATCH v6 3/4] ntfs3, ntfs: pass IOMAP_KILLABLE when zeroing from
 the initialized size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-ext4-eintr-v6-3-f54730d2cbb5@northecho.dev>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514504; l=2043;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=niAWEg1e0gWIjK5P+wFWZILSJ4uo9h9NA/nBRmJjL4g=;
 b=1HvJPn5u2OH+DZgRyfK6guYBPaOIufipqQWefsK6dT14yJXQMJkaRKp1NrK6oZIJVgb1r0k7B
 3/t8j3CzQZLC/D3Fx2EjYNTNX+R8ysKIcAOdKkilM2UjdpSWSGAZuTK
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs3's ntfs_extend_initialized_size() and ntfs's
__ntfs_extend_initialized_size() zero from the initialized size up to
a write or mmap past it. ntfs3's ntfs_fallocate() can zero from the
initialized size up to the head of a hole punch. Where the blocks are
allocated, iomap zeroes all of them, and the range is as large as the
user makes it; from mmap this runs under mmap_write_lock.

Pass IOMAP_KILLABLE so that this zeroing still stops for a fatal
signal after the next patch.

Signed-off-by: Christopher Lusk <clusk@northecho.dev>
Reviewed-by: Christoph Hellwig <hch@lst.de>
---
 fs/ntfs/inode.c | 3 ++-
 fs/ntfs3/file.c | 5 +++--
 2 files changed, 5 insertions(+), 3 deletions(-)

diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index 6a12ea170280..26c6d90da6ff 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -2597,7 +2597,8 @@ static int __ntfs_extend_initialized_size(struct inode *vi,
 			err = iomap_zero_range(vi, old_init_size,
 					       offset - old_init_size,
 					       NULL, ntfs_seek_iomap_next,
-					       &ntfs_iomap_folio_ops, NULL, 0);
+					       &ntfs_iomap_folio_ops, NULL,
+					       IOMAP_KILLABLE);
 			if (err)
 				goto out;
 		}
diff --git a/fs/ntfs3/file.c b/fs/ntfs3/file.c
index 91c7ebd40378..050cc652a0bc 100644
--- a/fs/ntfs3/file.c
+++ b/fs/ntfs3/file.c
@@ -320,7 +320,7 @@ static int ntfs_extend_initialized_size(struct file *file,
 
 	err = iomap_zero_range(inode, valid, new_valid - valid, NULL,
 			       ntfs_iomap_next, &ntfs_iomap_folio_ops, NULL,
-			       0);
+			       IOMAP_KILLABLE);
 	if (err) {
 		ni->i_valid = valid;
 		ntfs_inode_warn(inode,
@@ -560,7 +560,8 @@ static long ntfs_fallocate(struct file *file, int mode, loff_t vbo, loff_t len)
 		if (tmp > from) {
 			err = iomap_zero_range(inode, from, tmp - from, NULL,
 					       ntfs_iomap_next,
-					       &ntfs_iomap_folio_ops, NULL, 0);
+					       &ntfs_iomap_folio_ops, NULL,
+					       IOMAP_KILLABLE);
 			if (err)
 				goto out;
 		}

-- 
2.56.1

