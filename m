From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Mon, 21 Dec 2026 09:20:41 +0100
Subject: [PATCH v12 15/21] ntfs: keep the allocation of a named stream on
 the stream inode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-ntfs-delalloc-fixes-v12-15-a08e6c1855ee@proton.me>
References: <20261221-b4-ntfs-delalloc-fixes-v12-0-a08e6c1855ee@proton.me>
In-Reply-To: <20261221-b4-ntfs-delalloc-fixes-v12-0-a08e6c1855ee@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4731;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=DIo+eDV42OEjxbLl1OLOFU+X5Q6mp0KHVlPGAl92knY=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyNh77i+xY/+++Q05hhI6R/0+FUyQz7ZSeTOaw//JzEs
 GqP6L/FHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZhIVQsjw7uluU77/CODK+Ie
 3v0w/2uo8+ojF5Ymxc7zXshhaP++4C0jw7mEPAfbjq4owZSA/1KT8n6v7W+dmsP99ony45pQ3qw
 kXgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A named stream has an inode of its own, and
ntfs_read_locked_attr_inode() sets its i_blocks from the stream's
allocated (or compressed) size, while the base inode's i_blocks
describes the unnamed data stream. Once the stream's runlist changes,
though, ntfs_attr_update_meta(), ntfs_non_resident_attr_shrink() and
the rollback in ntfs_non_resident_attr_expand() store the stream's size
in the i_blocks of the base inode. st_blocks of the stream then stays
at what it was when the inode was read, and st_blocks of the file shows
the size of its stream, until the inodes are read again.

Reproducer: write 1 MiB into the named stream of an empty file and
fsync it. stat of the stream reports 0 blocks and stat of the file 2048,
and the other way round after a remount.

The same functions run for the other attributes of a file. Setting
an extended attribute that is too large for the MFT record makes stat
report the size of the $EA attribute as st_blocks of the file.

Set i_blocks on the stream inode for named streams. On the base inode, set
it only from the unnamed data stream or, for a directory, from its index
allocation.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Fixes: 48996054b706 ("ntfs: add named stream ioctls support")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c | 46 ++++++++++++++++++++++++++++++++++------------
 1 file changed, 34 insertions(+), 12 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index 7451757e47b..10066880300 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -3771,6 +3771,26 @@ int ntfs_attr_record_move_away(struct ntfs_attr_search_ctx *ctx, int extra)
 	return err;
 }
 
+/*
+ * Set i_blocks from the allocation of the attribute @ni.  A named stream
+ * reports its own allocation, like ntfs_read_locked_attr_inode() sets it.
+ * The unnamed data stream and the directory index report on @base_ni; what
+ * other attributes ($EA, $ATTRIBUTE_LIST, $BITMAP) use is not part of it.
+ */
+static void ntfs_attr_update_i_blocks(struct ntfs_inode *ni,
+				      struct ntfs_inode *base_ni)
+{
+	struct inode *vi = VFS_I(ntfs_inode_is_named_stream(ni) ? ni : base_ni);
+
+	if (ni->type != AT_DATA && ni->type != AT_INDEX_ALLOCATION)
+		return;
+
+	if (NInoSparse(ni) || NInoCompressed(ni))
+		vi->i_blocks = ni->itype.compressed.size >> 9;
+	else
+		vi->i_blocks = ni->allocated_size >> 9;
+}
+
 /*
  * If we are in the first extent, then set/clean sparse bit,
  * update allocated and compressed size.
@@ -3889,10 +3909,7 @@ static int ntfs_attr_update_meta(struct attr_record *a, struct ntfs_inode *ni,
 		a->data.non_resident.compressed_size = cpu_to_le64(new_compr_size);
 	}
 
-	if (NInoSparse(ni) || NInoCompressed(ni))
-		VFS_I(base_ni)->i_blocks = ni->itype.compressed.size >> 9;
-	else
-		VFS_I(base_ni)->i_blocks = ni->allocated_size >> 9;
+	ntfs_attr_update_i_blocks(ni, base_ni);
 	/*
 	 * Set FILE_NAME dirty flag, to update sparse bit and
 	 * allocated size in the index.
@@ -4738,14 +4755,21 @@ static int ntfs_non_resident_attr_shrink(struct ntfs_inode *ni,
 		/* Prepare to mapping pairs update. */
 		ni->allocated_size = ntfs_cluster_to_bytes(vol, first_free_vcn);
 
+		/*
+		 * compressed.size can lag behind the clusters a write fault
+		 * allocated without a mapping pairs update; leave i_blocks
+		 * alone then, until ntfs_attr_update_meta() recounts it.
+		 */
 		if (NInoSparse(ni) || NInoCompressed(ni)) {
 			if (nr_freed_clusters) {
 				ni->itype.compressed.size -=
-					ntfs_cluster_to_bytes(vol, nr_freed_clusters);
-				VFS_I(base_ni)->i_blocks = ni->itype.compressed.size >> 9;
+					ntfs_cluster_to_bytes(vol,
+							      nr_freed_clusters);
+				ntfs_attr_update_i_blocks(ni, base_ni);
 			}
-		} else
-			VFS_I(base_ni)->i_blocks = ni->allocated_size >> 9;
+		} else {
+			ntfs_attr_update_i_blocks(ni, base_ni);
+		}
 
 		/* Write mapping pairs for new runlist. */
 		err = ntfs_attr_update_mapping_pairs_locked(ni, 0, ni);
@@ -5115,11 +5139,9 @@ static int ntfs_non_resident_attr_expand(struct ntfs_inode *ni, const s64 newsiz
 		if (__ntfs_attr_update_mapping_pairs(ni, 0, ni, true))
 			ntfs_error(sb, "Failed to restore old mapping pairs");
 
-		if (NInoSparse(ni) || NInoCompressed(ni)) {
+		if (NInoSparse(ni) || NInoCompressed(ni))
 			ni->itype.compressed.size =  org_compressed_size;
-			VFS_I(base_ni)->i_blocks = ni->itype.compressed.size >> 9;
-		} else
-			VFS_I(base_ni)->i_blocks = ni->allocated_size >> 9;
+		ntfs_attr_update_i_blocks(ni, base_ni);
 	}
 	if (!runlist_locked)
 		up_write(&ni->runlist.lock);

-- 
2.56.1

