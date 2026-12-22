From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 13:59:20 +0100
Subject: [PATCH v6 9/9] ntfs: stop readdir in an index that is not a tree
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-ntfs-metadata-folio-nofs-v6-9-47e4585bdaf1@proton.me>
References: <20261222-ntfs-metadata-folio-nofs-v6-0-47e4585bdaf1@proton.me>
In-Reply-To: <20261222-ntfs-metadata-folio-nofs-v6-0-47e4585bdaf1@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2468;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=uSYtSqdhSsnbB71YeRub+m27dpaKYiS0BamgePCE0N4=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmytEkUdY/9f52xnLrqly5usGfw5s3TRfTZp6XtMyh0bL
 U9+vNjdUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgIn8XMzw33uO68ITWk6X3hxh
 q3SbdrtDfd3HuC9OKtnrfeW3WZal32VkOF+6eMshx9WG87Y0r4jI1dpo2N7y6bFxTu6RYx7bPXj
 /cAAA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In a damaged index, the entries of a block can all point to the same
child block. ntfs_readdir() then walks through that block once for each
of them. With 30 blocks that each point to the next one twice, that
is a billion times, with the mrec_lock of the directory held. The check
for unsorted names does not end this when none of the names is shown,
for example because all are DOS names.

Count the entries, and return -EIO when there are more than the index
has room for.

tests/ntfs_readdir_error.sh in linux-ntfs [1] takes seconds instead
of milliseconds without this change.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c | 25 +++++++++++++++++++++++++
 1 file changed, 25 insertions(+)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index a4ca190e534..1183d8a5e4a 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -745,6 +745,26 @@ static int ntfs_ia_blocks_readahead(struct ntfs_inode *ia_ni, loff_t pos)
 	return 0;
 }
 
+/*
+ * Are there bytes for @nr entries in the index?  In a damaged one, several
+ * entries can point to the same block, and those in it as well.  The walk down
+ * all these ways takes hours, although the index is small.
+ */
+static bool ntfs_readdir_fits(struct ntfs_index_context *ictx, u64 nr)
+{
+	struct ntfs_inode *ndir = ictx->idx_ni;
+	loff_t size = ndir->vol->mft_record_size;
+
+	if (ictx->ia_ni)
+		size += i_size_read(VFS_I(ictx->ia_ni));
+	if (nr <= size / sizeof(struct index_entry_header))
+		return true;
+
+	ntfs_error(ndir->vol->sb, "Index of directory inode %llu is not a tree.",
+		   ndir->mft_no);
+	return false;
+}
+
 /*
  * ntfs_readdir_fill - copy index entries of a directory to a buffer
  * @file:	open directory
@@ -778,6 +798,7 @@ static int ntfs_readdir_fill(struct file *file, struct dir_context *actor,
 	struct rb_root ra_root = RB_ROOT;
 	struct file_ra_state *ra;
 	unsigned int nofs_flags;
+	u64 nr = 0;
 
 	*used = 0;
 	mutex_lock_nested(&ndir->mrec_lock, NTFS_INODE_MUTEX_PARENT);
@@ -923,6 +944,10 @@ static int ntfs_readdir_fill(struct file *file, struct dir_context *actor,
 		if (!next)
 			break;
 nextdir:
+		if (!ntfs_readdir_fits(ictx, ++nr)) {
+			err = -EIO;
+			goto out;
+		}
 		if (ie_pos < actor->pos) {
 			ie_pos += le16_to_cpu(next->length);
 			continue;

-- 
2.56.1

