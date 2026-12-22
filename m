From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:25:36 +0100
Subject: [PATCH v6 07/11] ntfs: do not compress a file that has clusters
 allocated
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v6-7-3390e58438d8@proton.me>
References: <20261222-b4-ntfs-compress-fix-v6-0-3390e58438d8@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v6-0-3390e58438d8@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2520;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=FoeoBV2KY44lFUZ1D+ZgNLrp8+WAvR0E+PDrtk4EdXE=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNw1V53u90LHb3aCpOWesr/FGl73rhlZk2WvUsgbKrX
 kozdu7uKGVhEONikBVTZOn4fyPEJ+Tbp2VxWn0wc1iZQIYwcHEKwER+HGD4H3Js+bI1KTWl7rv+
 rGe4LXlnSsvvtUL6dr8NnZv+OQhLrWJkOGbA9NarwVdqjtEB8ZebZ5eKrDB8GCSgxsZ8f1Z1wpv
 jLAA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Setting FILE_ATTR_COMPRESSED through the system.ntfs_attrib extended
attribute is refused for a file that holds data. It is allowed
for an empty file with clusters that fallocate() with
FALLOC_FL_KEEP_SIZE allocated past the end of the file. Compressed data
is kept in blocks of 16 clusters, and nothing makes that allocation end
on such a block.

A write that stays within the allocated size does not extend
the allocation, so ntfs_write_cb() tries to replace the runs of a whole
block that is allocated only in part, and the write fails with -EIO.

To reproduce it, fallocate() one cluster of an empty file with
FALLOC_FL_KEEP_SIZE, set the compressed attribute, and write one
cluster.

Refuse to compress a file that has clusters allocated. Also refuse
to write to a compressed file whose allocation does not end
on a compression block, because a volume can already hold such a file.
A later patch replaces a whole block in the runlist at once and relies
on this.

Fixes: fc053f05ca28 ("ntfs: add reparse and ea operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/ea.c   | 9 +++++++++
 fs/ntfs/file.c | 9 +++++++++
 2 files changed, 18 insertions(+)

diff --git a/fs/ntfs/ea.c b/fs/ntfs/ea.c
index 63c705a01df..1a49038e44b 100644
--- a/fs/ntfs/ea.c
+++ b/fs/ntfs/ea.c
@@ -759,6 +759,15 @@ static int ntfs_new_attr_flags(struct ntfs_inode *ni, __le32 fattr)
 			err = -EOPNOTSUPP;
 			goto err_out;
 		}
+		/*
+		 * fallocate() can have allocated clusters past the end of the
+		 * file.  They need not end on a compression block, and
+		 * they hold no compressed data.
+		 */
+		if ((new_aflags & ATTR_IS_COMPRESSED) && ni->allocated_size) {
+			err = -EOPNOTSUPP;
+			goto err_out;
+		}
 	}
 
 	old_name_ofs = le16_to_cpu(a->name_offset);
diff --git a/fs/ntfs/file.c b/fs/ntfs/file.c
index 5a041108cec..82c3b2f205e 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -1125,6 +1125,15 @@ ssize_t ntfs_file_write_iter(struct kiocb *iocb, struct iov_iter *from)
 		goto out_lock;
 	}
 
+	/* Compressed data is written in whole compression blocks. */
+	if (NInoNonResident(ni) && NInoCompressed(ni) &&
+	    ni->allocated_size & (ni->itype.compressed.block_size - 1)) {
+		ntfs_error(vi->i_sb, "Inode 0x%llx has a partly allocated compression block",
+			   ni->mft_no);
+		ret = -EIO;
+		goto out_lock;
+	}
+
 	err = ntfs_file_modified(iocb);
 	if (err) {
 		ret = err;

-- 
2.56.1

