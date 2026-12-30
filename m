From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 30 Dec 2026 18:47:37 +0900
Subject: [PATCH v3 3/4] xfs: handle cached and delalloc blocks past EOF in
 a pNFS LAYOUTCOMMIT
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-xfs-pnfs-delalloc-eof-v3-3-c04e646b0abe@samsung.com>
References: <20261230-xfs-pnfs-delalloc-eof-v3-0-c04e646b0abe@samsung.com>
In-Reply-To: <20261230-xfs-pnfs-delalloc-eof-v3-0-c04e646b0abe@samsung.com>
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: "Darrick J. Wong" <djwong@kernel.org>, Dave Chinner <dgc@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Chuck Lever <cel@kernel.org>, 
 Jeff Layton <jlayton@kernel.org>, linux-nfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798624054; l=7102;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=CfbRHxVrB5Heosi/ho0z8bB6bTg23ITqnmUdclwi62Y=;
 b=6KmXAVDJjEPLdmDjT06e29IgKa91llpQeJZ4+B1aEwzIjK0KuGmUzsLZ8kqvf2la/AtH4Ea/p
 rgY5oO4gTFMBioLumY7OF+Fj5k0ivKsgcSRqUuBBrxcGRHHmoddAmsu
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A client that appends to a written block does not list it in its
LAYOUTCOMMIT. A folio cached on the server then keeps zeroes there, and
writeback writes them over the client data. Read that data from disk
before i_size moves.

A client that keeps a recalled layout can also move EOF over delalloc.
The next LAYOUTGET there fails, and inode reclaim leaks the reservation.
Punch it first.

Fixes: 527851124d10 ("xfs: implement pNFS export operations")
Cc: <stable@vger.kernel.org> # e735d7fcc69b: xfs: take the MMAPLOCK in xfs_fs_commit_blocks()
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Depends on the helper from patch 2.

Dropping the folio instead loses the data of a direct I/O read that has
it pinned.

New with this patch:

- What an in-flight direct I/O read stores behind the block with the old
  EOF is lost if there was delalloc, as over a hole.

- If a dirty folio is written back, stat() sees EOF at the end of its
  old block until the LAYOUTCOMMIT is done, and a crash or an error can
  leave it there.

- A LAYOUTCOMMIT fails if the read from disk fails.

- If the server truncates the file inside a written block, and a client
  that kept a recalled layout then sends a LAYOUTCOMMIT past that EOF,
  the truncated data can come back. The zeroes behind EOF can still be
  only in the page cache at that point.

Not fixed, as without this patch:

- If a local store has dirtied the folio, writeback zeroes what the
  client appends later in the block with EOF.

- A direct I/O read loses its data if the folio is clean and the
  LAYOUTCOMMIT lists it, or if a write() has dirtied another block of
  it. The writeback here can clean the folio earlier than before.

- A dirty folio in a listed range triggers the WARN_ON_ONCE().

- Cached data before the old EOF stays stale if the client overwrote a
  block that it does not list.

I will send patches for the last two, and one for nfsd to check the
range of a LAYOUTCOMMIT.

Tested with pynfs and an mmap writer on the server, which also wrote the
client's data to the disk, with 1 KiB and 4 KiB blocks. Client data in
and behind the block with the old EOF, and a local store into a hole
behind it, were lost before and are kept now. Without the punch, 512 KiB
of delalloc stays inside EOF after a sync. With it none does.
---
 fs/xfs/xfs_pnfs.c | 129 ++++++++++++++++++++++++++++++++++++++++++++++++++++--
 1 file changed, 126 insertions(+), 3 deletions(-)

diff --git a/fs/xfs/xfs_pnfs.c b/fs/xfs/xfs_pnfs.c
index 06b5a49997..3e90dfefb1 100644
--- a/fs/xfs/xfs_pnfs.c
+++ b/fs/xfs/xfs_pnfs.c
@@ -11,6 +11,7 @@
 #include "xfs_inode.h"
 #include "xfs_trans.h"
 #include "xfs_bmap.h"
+#include "xfs_bmap_util.h"
 #include "xfs_iomap.h"
 #include "xfs_pnfs.h"
 #include <linux/exportfs_block.h>
@@ -295,6 +296,123 @@ xfs_pnfs_validate_isize(
 	return 0;
 }
 
+/* Copy a range past EOF from disk into the locked folio with EOF. */
+static int
+xfs_pnfs_read_past_eof(
+	struct xfs_inode	*ip,
+	struct folio		*folio,
+	loff_t			pos,
+	loff_t			end)
+{
+	struct xfs_buftarg	*btp = xfs_inode_buftarg(ip);
+	unsigned int		blocksize = i_blocksize(VFS_I(ip));
+	void			*buf;
+	int			error = 0;
+
+	if (pos >= end)
+		return 0;
+
+	buf = kmalloc(blocksize, GFP_NOFS);
+	if (!buf)
+		return -ENOMEM;
+
+	while (pos < end) {
+		unsigned int		off = pos & (blocksize - 1);
+		size_t			len = min_t(loff_t, blocksize - off,
+						    end - pos);
+		struct xfs_bmbt_irec	imap;
+		int			nimaps = 1;
+		unsigned int		lock_mode;
+
+		lock_mode = xfs_ilock_data_map_shared(ip);
+		error = xfs_bmapi_read(ip, XFS_B_TO_FSBT(ip->i_mount, pos), 1,
+				&imap, &nimaps, 0);
+		xfs_iunlock(ip, lock_mode);
+		if (error)
+			break;
+
+		if (xfs_bmap_is_written_extent(&imap)) {
+			error = bdev_rw_virt(btp->bt_bdev,
+					xfs_fsb_to_db(ip, imap.br_startblock),
+					buf, blocksize, REQ_OP_READ);
+			if (error) {
+				/* Report -EIO, as a buffered read does. */
+				error = -EIO;
+				break;
+			}
+			memcpy_to_folio(folio, offset_in_folio(folio, pos),
+					buf + off, len);
+		} else {
+			folio_zero_range(folio, offset_in_folio(folio, pos),
+					len);
+		}
+		pos += len;
+	}
+
+	kfree(buf);
+	return error;
+}
+
+/*
+ * A client can write past EOF without the server's page cache noticing. Bring
+ * the folio with EOF up to date, then move i_size to new_size. The folio cannot
+ * be dropped instead, as an mmap store can have dirtied it, and a direct I/O
+ * read into a mapping of it can have it pinned.
+ *
+ * Writeback zeroes a folio past i_size, so i_size has to move before the folio
+ * is unlocked.
+ */
+static int
+xfs_pnfs_extend_isize(
+	struct xfs_inode	*ip,
+	loff_t			new_size)
+{
+	struct inode		*inode = VFS_I(ip);
+	loff_t			old_size = i_size_read(inode);
+	loff_t			eof;
+	struct folio		*folio;
+	int			error;
+
+	folio = filemap_lock_folio(inode->i_mapping, old_size >> PAGE_SHIFT);
+	if (IS_ERR(folio)) {
+		i_size_write(inode, new_size);
+		return 0;
+	}
+	folio_wait_writeback(folio);
+
+	/* Any later writeback writes all of the block with the old EOF. */
+	eof = min_t(u64, new_size, round_up((u64)old_size, i_blocksize(inode)));
+	error = xfs_pnfs_read_past_eof(ip, folio, old_size, eof);
+	if (error)
+		goto out_unlock;
+
+	/*
+	 * The client can still be writing to the blocks behind that one. If
+	 * they get inside EOF, write a dirty folio back first, while i_size
+	 * keeps writeback away from them. It also makes the next mmap store
+	 * fault, so that the store reserves the blocks inside EOF by then.
+	 * fsync() of the local writer reports a writeback error.
+	 */
+	if (new_size > eof && folio_test_dirty(folio)) {
+		i_size_write(inode, eof);
+		folio_unlock(folio);
+		filemap_write_and_wait_range(inode->i_mapping, old_size,
+				new_size - 1);
+		folio_lock(folio);
+		folio_wait_writeback(folio);
+	}
+
+	error = xfs_pnfs_read_past_eof(ip, folio, eof,
+			min(new_size, folio_next_pos(folio)));
+	if (!error)
+		i_size_write(inode, new_size);
+
+out_unlock:
+	folio_unlock(folio);
+	folio_put(folio);
+	return error;
+}
+
 /*
  * Make sure the blocks described by maps are stable on disk.  This includes
  * converting any unwritten extents, flushing the disk cache and updating the
@@ -376,6 +494,13 @@ xfs_fs_commit_blocks(
 		error = xfs_pnfs_validate_isize(ip, size);
 		if (error)
 			goto out_drop_iolock;
+
+		/* Delalloc without dirty data must not end up inside EOF. */
+		xfs_free_posteof_delalloc(ip);
+
+		error = xfs_pnfs_extend_isize(ip, new_size);
+		if (error)
+			goto out_drop_iolock;
 	}
 
 	error = xfs_trans_alloc(mp, &M_RES(mp)->tr_ichange, 0, 0, 0, &tp);
@@ -391,10 +516,8 @@ xfs_fs_commit_blocks(
 	inode_set_atime_to_ts(inode, now);
 	inode_set_mtime_to_ts(inode, now);
 
-	if (update_isize) {
-		i_size_write(inode, new_size);
+	if (update_isize)
 		ip->i_disk_size = new_size;
-	}
 
 	error = xfs_trans_commit(tp);
 	if (error)

-- 
2.43.0

