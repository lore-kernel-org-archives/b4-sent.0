From: Karthick Kumaran <karthickkumaran.asv@gmail.com>
Date: Thu, 03 Dec 2026 00:47:54 -0800
Subject: [PATCH v2] btrfs: skip the subvol_sem write lock for a no-op
 subvolume flags change
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-btrfs-setflags-noop-read-lock-v2-1-f7465e59b04b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBBFr0Jm7Ringgor72FY1DKFiUBJhxAN4
 e5WTuDmJ+8v3ltBOQorVNkKkRdRCWMCc8jAdXZsGaVJDOZkLpQGn3P0isqz722rOIYwYWTbYB/
 cC9kx3bjM8+ZcQHJMkb28d/+jTtyJziF+9txCv/df80JIWLKhwlh/NVTe28FKf3RhgHrbti8il
 XGaygAAAA==
X-Change-ID: 20261202-btrfs-setflags-noop-read-lock-ece18e944d35
To: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>
Cc: linux-btrfs@vger.kernel.org, Boris Burkov <boris@bur.io>, 
 Leo Matrins <loemra.dev@gmail.com>, 
 Karthick Kumaran <karthickkumaran.asv@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796287682; l=4623;
 i=karthickkumaran.asv@gmail.com; s=20261201; h=from:subject:message-id;
 bh=v2Loa1p0DmnrjL/iIx7w8iXsEd8TqtVs7rS0zXDyA3A=;
 b=nu8XhcBfERiyemQAc34YgAtUsFplixWpI62RngZ6vjyoxhAtEPBoxIhcKrvof8kMY3Uy9Qr+I
 XZLh06WLDYqCj3ir+qwYC++44F3zFxP02TUJF6wLlRDpSYvNvqmPrOy
X-Developer-Key: i=karthickkumaran.asv@gmail.com; a=ed25519;
 pk=HwK16Nrj8POCgNqn86RsHS7oXoo+y5CTJNTtHf95UBQ=
X-Endpoint-Received: by B4 Relay for karthickkumaran.asv@gmail.com/20261201 with auth_id=1715
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

BTRFS_IOC_SUBVOL_SETFLAGS takes fs_info->subvol_sem for write and only then
checks whether the request changes anything.  Subvolume and snapshot
creation hold subvol_sem for read for the whole operation, which includes
flushing delalloc of the snapshot source and committing a transaction.  So
a request that changes nothing, such as clearing the read-only flag of a
subvolume that is already writable, has to wait for every snapshot
creation in progress.  While it waits, new readers queue behind it, so new
subvolume and snapshot creations are blocked too.

Do the no-op check with subvol_sem held for read instead, and take it for
write only if there is something to change.  The flags may change between
the two, in which case the request is applied as if it came after the
concurrent change, at worst writing the flags the subvolume already has, so
there is no need to check again under the write lock.

Compare the whole requested flags against the current ones, obtained by a
new helper that BTRFS_IOC_SUBVOL_GETFLAGS uses as well, so that a flag
supported in the future is taken into account by the no-op check without
having to update it.

The check comes after all the existing permission and argument checks, so
no-op requests fail with the same errors as before.

Signed-off-by: Karthick Kumaran <karthickkumaran.asv@gmail.com>
---
Changes in v2:
- Do the no-op check only once, under the read lock, and drop the
  duplicated check under the write lock (review feedback).
- Compare the whole flags value through a new helper shared with
  BTRFS_IOC_SUBVOL_GETFLAGS, so that new flags are covered automatically
- Link to v1: https://lore.kernel.org/r/20261202-btrfs-setflags-noop-read-lock-v1-1-9e2152af7219@gmail.com
---
 fs/btrfs/ioctl.c | 42 +++++++++++++++++++++++++++++++++++-------
 1 file changed, 35 insertions(+), 7 deletions(-)

diff --git a/fs/btrfs/ioctl.c b/fs/btrfs/ioctl.c
index 3de41987b5f5..005789739ae6 100644
--- a/fs/btrfs/ioctl.c
+++ b/fs/btrfs/ioctl.c
@@ -1321,20 +1321,35 @@ static noinline int btrfs_ioctl_snap_create_v2(struct file *file,
 					 readonly, inherit);
 }
 
+/*
+ * Return the BTRFS_SUBVOL_* flags of a subvolume, as reported by
+ * BTRFS_IOC_SUBVOL_GETFLAGS.  Must be called with subvol_sem held.
+ */
+static u64 btrfs_root_subvol_flags(const struct btrfs_root *root)
+{
+	u64 flags = 0;
+
+	lockdep_assert_held(&root->fs_info->subvol_sem);
+
+	if (btrfs_root_readonly(root))
+		flags |= BTRFS_SUBVOL_RDONLY;
+
+	return flags;
+}
+
 static noinline int btrfs_ioctl_subvol_getflags(struct btrfs_inode *inode,
 						void __user *arg)
 {
 	struct btrfs_root *root = inode->root;
 	struct btrfs_fs_info *fs_info = root->fs_info;
 	int ret = 0;
-	u64 flags = 0;
+	u64 flags;
 
 	if (btrfs_ino(inode) != BTRFS_FIRST_FREE_OBJECTID)
 		return -EINVAL;
 
 	down_read(&fs_info->subvol_sem);
-	if (btrfs_root_readonly(root))
-		flags |= BTRFS_SUBVOL_RDONLY;
+	flags = btrfs_root_subvol_flags(root);
 	up_read(&fs_info->subvol_sem);
 
 	if (copy_to_user(arg, &flags, sizeof(flags)))
@@ -1352,6 +1367,7 @@ static noinline int btrfs_ioctl_subvol_setflags(struct file *file,
 	struct btrfs_trans_handle *trans;
 	u64 root_flags;
 	u64 flags;
+	bool noop;
 	int ret;
 
 	if (!inode_owner_or_capable(file_mnt_idmap(file), inode))
@@ -1376,11 +1392,23 @@ static noinline int btrfs_ioctl_subvol_setflags(struct file *file,
 		goto out_drop_write;
 	}
 
-	down_write(&fs_info->subvol_sem);
+	/*
+	 * Subvolume and snapshot creation hold subvol_sem for read for the
+	 * whole operation, including a transaction commit.  Check for a no-op
+	 * under the read lock, so that such a request neither waits for them
+	 * nor blocks new ones behind a queued writer.
+	 *
+	 * The flags may change before subvol_sem is taken for write.  That is
+	 * fine, the request is then applied as if it came after the concurrent
+	 * change, at worst writing the flags the subvolume already has.
+	 */
+	down_read(&fs_info->subvol_sem);
+	noop = (flags == btrfs_root_subvol_flags(root));
+	up_read(&fs_info->subvol_sem);
+	if (noop)
+		goto out_drop_write;
 
-	/* nothing to do */
-	if (!!(flags & BTRFS_SUBVOL_RDONLY) == btrfs_root_readonly(root))
-		goto out_drop_sem;
+	down_write(&fs_info->subvol_sem);
 
 	root_flags = btrfs_root_flags(&root->root_item);
 	if (flags & BTRFS_SUBVOL_RDONLY) {

---
base-commit: 14bf1d1d36414abf5f7f5b8e69a1810617c5f22f
change-id: 20261202-btrfs-setflags-noop-read-lock-ece18e944d35

Best regards,
-- 
Karthick Kumaran <karthickkumaran.asv@gmail.com>

