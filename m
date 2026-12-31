From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 18:11:33 +0100
Subject: [PATCH v9 01/16] ntfs: do not compress a file that has clusters
 allocated
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-ntfs-compress-fix-v9-1-42fb848c3f49@proton.me>
References: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
In-Reply-To: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3099;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=vDFZtfcs+zhAkM3NXpTuTPk5MEq+7ruxzfsqemWLZB0=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyznqOvo/dy793uuDVWPv3uVaODXOzeInrXfQSni/4pX
 PX0jEpTRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACaiOpGR4UfgoyuxpzmZj/e+
 +54X4rKOo3+njui/9ckLuxd+esu+QYLhn/3bwgPn9eXsjNlVd9tEr54XsiLmptSeaRbzH2xn5HS
 S4gYA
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
the allocation. ntfs_write_cb() replaces the runs of the whole block all
the same, also the part that is not allocated. When the data needs more
clusters than were allocated, the runlist ends past the allocated size.
The driver then calls the attribute corrupt after a remount, and
unlinking the file leaves its clusters marked as used in $Bitmap.

This happens today when the allocation starts with a hole. When it does
not, reading the rest of the block first fails with -EIO at the end
of the allocation, and the write fails with it. A later patch fixes that
read, so close this first.

To reproduce it, fallocate() the second cluster of an empty file with
FALLOC_FL_KEEP_SIZE, set the compressed attribute, write two clusters
of random data and unmount.

Refuse to compress a file that has clusters allocated. Also refuse
to write to a compressed file whose allocation does not end
on a compression block, because a volume can already hold such a file.
This also refuses a first write of exactly one whole block, which worked
before. Another later patch replaces a whole block in the runlist
at once and relies on this.

Fixes: fc053f05ca28 ("ntfs: add reparse and ea operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/ea.c   | 9 +++++++++
 fs/ntfs/file.c | 9 +++++++++
 2 files changed, 18 insertions(+)

diff --git a/fs/ntfs/ea.c b/fs/ntfs/ea.c
index c3066941f37..f9ceac57eac 100644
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
index 0e168ed348b..c3640e7e465 100644
--- a/fs/ntfs/file.c
+++ b/fs/ntfs/file.c
@@ -1137,6 +1137,15 @@ ssize_t ntfs_file_write_iter(struct kiocb *iocb, struct iov_iter *from)
 		goto out_lock;
 	}
 
+	/* Compressed data is written in whole compression blocks. */
+	if (NInoNonResident(ni) && NInoCompressed(ni) &&
+	    ni->allocated_size & (ni->itype.compressed.block_size - 1)) {
+		ntfs_warning(vi->i_sb, "Inode 0x%llx has a partly allocated compression block",
+			     ni->mft_no);
+		ret = -EIO;
+		goto out_lock;
+	}
+
 	err = ntfs_file_modified(iocb);
 	if (err) {
 		ret = err;

-- 
2.98.0

