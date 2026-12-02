From: Karthick Kumaran <karthickkumaran.asv@gmail.com>
Date: Tue, 01 Dec 2026 16:34:44 -0800
Subject: [PATCH 2/2] btrfs: serialize the remaining runtime updates of
 inode->flags
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-btrfs-inode-flags-race-v1-2-94aebc02daa1@gmail.com>
References: <20261201-btrfs-inode-flags-race-v1-0-94aebc02daa1@gmail.com>
In-Reply-To: <20261201-btrfs-inode-flags-race-v1-0-94aebc02daa1@gmail.com>
To: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Nick Terrell <terrelln@fb.com>, Anand Jain <anand.jain@oracle.com>, 
 Boris Burkov <boris@bur.io>, Leo Martins <loemra.dev@gmail.com>
Cc: linux-btrfs@vger.kernel.org, 
 Karthick Kumaran <karthickkumaran.asv@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796171691; l=3019;
 i=karthickkumaran.asv@gmail.com; s=20261201; h=from:subject:message-id;
 bh=lRJbVVTmfuBo6z9+rTHcwVa6dA1rjoWX73gNctfPZUk=;
 b=DZ0kTzliu6AwbMmWwY+mRC7M2KStCEHres/dt92M3ItnfHR8w8yctc7hZxXzpeLxuLdFI8y6l
 oU7sxeeiwD/C+4f4mbLhgve8LoPBdqXmUvAeV5uEMKjNvUBhRxtJ/gT
X-Developer-Key: i=karthickkumaran.asv@gmail.com; a=ed25519;
 pk=HwK16Nrj8POCgNqn86RsHS7oXoo+y5CTJNTtHf95UBQ=
X-Endpoint-Received: by B4 Relay for karthickkumaran.asv@gmail.com/20261201 with auth_id=1715
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Besides btrfs_fileattr_set(), two more places do plain read-modify-write
updates of inode->flags on a live inode, and both can race with
compress_file_range() setting BTRFS_INODE_NOCOMPRESS from a writeback
worker:

- prop_compression_apply(), reached via setxattr("btrfs.compression")
  and btrfs_set_prop(), toggles BTRFS_INODE_COMPRESS/NOCOMPRESS;
- btrfs_prealloc_file_range() sets BTRFS_INODE_PREALLOC from
  fallocate, while earlier dirty pages of the same file may be under
  compressed writeback.

Either side can overwrite the other's bit.  Convert both to
btrfs_inode_change_flags() so that all runtime updates of inode->flags
are serialized by inode->lock.

Updates done while the inode is being created or loaded
(btrfs_inherit_iflags(), btrfs_create_new_inode(),
btrfs_read_locked_inode()) happen before the inode is visible and are
left as plain stores.

Signed-off-by: Karthick Kumaran <karthickkumaran.asv@gmail.com>
---
 fs/btrfs/inode.c |  2 +-
 fs/btrfs/props.c | 12 ++++++------
 2 files changed, 7 insertions(+), 7 deletions(-)

diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index 7ea5e4063cb7..5226fa250059 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -9271,7 +9271,7 @@ int btrfs_prealloc_file_range(struct inode *inode, int mode,
 		inode_inc_iversion(inode);
 		if (update_times)
 			inode_set_ctime_current(inode);
-		BTRFS_I(inode)->flags |= BTRFS_INODE_PREALLOC;
+		btrfs_inode_change_flags(BTRFS_I(inode), BTRFS_INODE_PREALLOC, 0);
 		if (!(mode & FALLOC_FL_KEEP_SIZE) &&
 		    (actual_len > inode->i_size) &&
 		    (cur_offset > inode->i_size)) {
diff --git a/fs/btrfs/props.c b/fs/btrfs/props.c
index 271f169aa5b0..481272188454 100644
--- a/fs/btrfs/props.c
+++ b/fs/btrfs/props.c
@@ -334,8 +334,8 @@ static int prop_compression_apply(struct btrfs_inode *inode, const char *value,
 
 	/* Reset to defaults */
 	if (len == 0) {
-		inode->flags &= ~BTRFS_INODE_COMPRESS;
-		inode->flags &= ~BTRFS_INODE_NOCOMPRESS;
+		btrfs_inode_change_flags(inode, 0, BTRFS_INODE_COMPRESS |
+						 BTRFS_INODE_NOCOMPRESS);
 		inode->prop_compress = BTRFS_COMPRESS_NONE;
 		return 0;
 	}
@@ -343,8 +343,8 @@ static int prop_compression_apply(struct btrfs_inode *inode, const char *value,
 	/* Set NOCOMPRESS flag */
 	if ((len == 2 && strncmp("no", value, 2) == 0) ||
 	    (len == 4 && strncmp("none", value, 4) == 0)) {
-		inode->flags |= BTRFS_INODE_NOCOMPRESS;
-		inode->flags &= ~BTRFS_INODE_COMPRESS;
+		btrfs_inode_change_flags(inode, BTRFS_INODE_NOCOMPRESS,
+					 BTRFS_INODE_COMPRESS);
 		inode->prop_compress = BTRFS_COMPRESS_NONE;
 
 		return 0;
@@ -362,8 +362,8 @@ static int prop_compression_apply(struct btrfs_inode *inode, const char *value,
 		return -EINVAL;
 	}
 
-	inode->flags &= ~BTRFS_INODE_NOCOMPRESS;
-	inode->flags |= BTRFS_INODE_COMPRESS;
+	btrfs_inode_change_flags(inode, BTRFS_INODE_COMPRESS,
+				 BTRFS_INODE_NOCOMPRESS);
 	inode->prop_compress = type;
 
 	return 0;

-- 
2.53.0

