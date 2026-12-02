From: Karthick Kumaran <karthickkumaran.asv@gmail.com>
Date: Tue, 01 Dec 2026 16:34:43 -0800
Subject: [PATCH 1/2] btrfs: fix lost inode flag updates between writeback
 and fileattr_set
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-btrfs-inode-flags-race-v1-1-94aebc02daa1@gmail.com>
References: <20261201-btrfs-inode-flags-race-v1-0-94aebc02daa1@gmail.com>
In-Reply-To: <20261201-btrfs-inode-flags-race-v1-0-94aebc02daa1@gmail.com>
To: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Nick Terrell <terrelln@fb.com>, Anand Jain <anand.jain@oracle.com>, 
 Boris Burkov <boris@bur.io>, Leo Martins <loemra.dev@gmail.com>
Cc: linux-btrfs@vger.kernel.org, 
 Karthick Kumaran <karthickkumaran.asv@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796171691; l=5946;
 i=karthickkumaran.asv@gmail.com; s=20261201; h=from:subject:message-id;
 bh=scq267m9KuzQsHenvmiAVuUME+wAjyL/InbLXjBvGug=;
 b=MDxX14uAKn+7zigxdSt9AjRLXekYEzjbRRAnNjmcghVuWFpTsHXf30LvA7Y5BEHA9Ong1U50J
 eoC9FtX55z9Aq1Z2bRGgeM7Y9Esat5HFY2uExQIqhRwWYaowIXosvcW
X-Developer-Key: i=karthickkumaran.asv@gmail.com; a=ed25519;
 pk=HwK16Nrj8POCgNqn86RsHS7oXoo+y5CTJNTtHf95UBQ=
X-Endpoint-Received: by B4 Relay for karthickkumaran.asv@gmail.com/20261201 with auth_id=1715
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

compress_file_range() sets BTRFS_INODE_NOCOMPRESS on inode->flags with a
plain read-modify-write when it finds data incompressible.  It runs from
a writeback worker and does not hold the VFS inode lock.

btrfs_fileattr_set() (FS_IOC_SETFLAGS / FS_IOC_FSSETXATTR) holds the
inode lock, but it samples inode->flags into a local copy, starts a
transaction and possibly updates the compression property, and then
writes the whole local copy back:

  CPU 0 (ioctl)                  CPU 1 (writeback worker)
  btrfs_fileattr_set()
    flags = inode->flags;
    btrfs_start_transaction()
                                 compress_file_range()
                                   inode->flags |= NOCOMPRESS;
    inode->flags = flags;        <- NOCOMPRESS is lost

If the ioctl stores last, the NOCOMPRESS hint is lost and every later
writeback wastes CPU recompressing data we already know is
incompressible.  If the worker's store lands last, it can write back a
stale value and silently undo the user's chattr change.

Fix this by doing all runtime read-modify-write updates of inode->flags
under inode->lock via a new helper, btrfs_inode_change_flags(), and by
making btrfs_fileattr_set() apply only the bits it actually changed
relative to the value it sampled, rather than overwriting the whole
word. The store is done with WRITE_ONCE() since bit tests of
inode->flags remain lockless. inode->lock is a spinlock that the
writeback worker can safely take; taking the VFS inode lock there would
deadlock against callers that wait for writeback while holding it (e.g.
fsync).

The race can be reproduced by toggling an unrelated attribute with
FS_IOC_FSSETXATTR while writing back incompressible data on a
compress=zstd mount: the file ends up without NOCOMPRESS (no 'm' in
lsattr). KCSAN also reports it as a data race between
compress_file_range() and btrfs_fileattr_set().

Fixes: d2b8fcfe4315 ("btrfs: modify local copy of btrfs_inode flags")
Link: https://sashiko.dev/#/bug/linux-249f973b-6e85-4fe0-80d5-5b42e7be3e22
Signed-off-by: Karthick Kumaran <karthickkumaran.asv@gmail.com>
---
 fs/btrfs/btrfs_inode.h | 27 ++++++++++++++++++++++++++-
 fs/btrfs/inode.c       |  2 +-
 fs/btrfs/ioctl.c       | 15 +++++++++++++--
 3 files changed, 40 insertions(+), 4 deletions(-)

diff --git a/fs/btrfs/btrfs_inode.h b/fs/btrfs/btrfs_inode.h
index c9893a1e433b..7696ff41f915 100644
--- a/fs/btrfs/btrfs_inode.h
+++ b/fs/btrfs/btrfs_inode.h
@@ -323,7 +323,12 @@ struct btrfs_inode {
 		u64 ref_root_id;
 	};
 
-	/* Backwards incompatible flags, lower half of inode_item::flags  */
+	/*
+	 * Backwards incompatible flags, lower half of inode_item::flags.
+	 *
+	 * Once the inode is visible, read-modify-write updates must go through
+	 * btrfs_inode_change_flags()
+	 */
 	u32 flags;
 	/* Read-only compatibility flags, upper half of inode_item::flags */
 	u32 ro_flags;
@@ -389,6 +394,26 @@ static inline void btrfs_get_inode_key(const struct btrfs_inode *inode,
 	key->offset = 0;
 }
 
+/*
+ * Set and clear bits in inode->flags as one atomic update.
+ *
+ * inode->flags is modified at runtime from contexts that do not share a common
+ * lock: ioctls and property handlers run with the VFS inode lock held, while
+ * compress_file_range() sets BTRFS_INODE_NOCOMPRESS from a writeback worker
+ * that cannot take it.  Doing the read-modify-write under inode->lock makes
+ * sure that an update from one context never overwrites a concurrent update
+ * from another.  Readers that only test a bit may keep reading inode->flags
+ * locklessly.
+ */
+static inline void btrfs_inode_change_flags(struct btrfs_inode *inode,
+					    u32 set, u32 clear)
+{
+	spin_lock(&inode->lock);
+	/* Pairs with lockless readers of inode->flags. */
+	WRITE_ONCE(inode->flags, (inode->flags & ~clear) | set);
+	spin_unlock(&inode->lock);
+}
+
 static inline void btrfs_set_inode_number(struct btrfs_inode *inode, u64 ino)
 {
 	inode->vfs_inode.i_ino = ino;
diff --git a/fs/btrfs/inode.c b/fs/btrfs/inode.c
index 402bbba0b11a..7ea5e4063cb7 100644
--- a/fs/btrfs/inode.c
+++ b/fs/btrfs/inode.c
@@ -977,7 +977,7 @@ static void compress_file_range(struct btrfs_work *work)
 
 mark_incompressible:
 	if (!btrfs_test_opt(fs_info, FORCE_COMPRESS) && !inode->prop_compress)
-		inode->flags |= BTRFS_INODE_NOCOMPRESS;
+		btrfs_inode_change_flags(inode, BTRFS_INODE_NOCOMPRESS, 0);
 cleanup_and_bail_uncompressed:
 	ret = add_async_extent(async_chunk, start, end - start + 1, NULL);
 	BUG_ON(ret);
diff --git a/fs/btrfs/ioctl.c b/fs/btrfs/ioctl.c
index 6ebb59d06b0c..5dd981e5dd1b 100644
--- a/fs/btrfs/ioctl.c
+++ b/fs/btrfs/ioctl.c
@@ -288,7 +288,9 @@ int btrfs_fileattr_set(const struct mnt_idmap *idmap,
 	unsigned int fsflags, old_fsflags;
 	int ret;
 	const char *comp = NULL;
+	u32 old_flags;
 	u32 inode_flags;
+	u32 changed;
 	bool prop_set = false;
 
 	if (btrfs_root_readonly(root))
@@ -322,7 +324,8 @@ int btrfs_fileattr_set(const struct mnt_idmap *idmap,
 	if (ret)
 		goto out;
 
-	inode_flags = inode->flags;
+	old_flags = READ_ONCE(inode->flags);
+	inode_flags = old_flags;
 	if (fsflags & FS_SYNC_FL)
 		inode_flags |= BTRFS_INODE_SYNC;
 	else
@@ -472,7 +475,15 @@ int btrfs_fileattr_set(const struct mnt_idmap *idmap,
 	}
 
 update_flags:
-	inode->flags = inode_flags;
+	/*
+	 * Only apply the bits we changed relative to old_flags.  inode->flags
+	 * may have been modified since we sampled it, e.g. by
+	 * compress_file_range() setting BTRFS_INODE_NOCOMPRESS from writeback,
+	 * and writing back our whole local copy would silently undo that.
+	 */
+	changed = inode_flags ^ old_flags;
+	btrfs_inode_change_flags(inode, inode_flags & changed,
+				 ~inode_flags & changed);
 	btrfs_update_inode_mapping_flags(inode);
 	btrfs_sync_inode_flags_to_i_flags(inode);
 	inode_inc_iversion(&inode->vfs_inode);

-- 
2.53.0

