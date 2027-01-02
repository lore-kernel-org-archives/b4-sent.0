From: Thomas Meng <txm20@cantab.ac.uk>
Date: Sat, 02 Jan 2027 13:18:40 +0000
Subject: [PATCH 8/9] xfs: redo CoW-based atomic writes if writeback has
 used their blocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-xfs-cow-freed-blocks-v1-8-19cd3a306c5c@cantab.ac.uk>
References: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
In-Reply-To: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
To: Carlos Maiolino <cem@kernel.org>
Cc: "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 John Garry <john.garry@linux.dev>, Eddie Susalla <ejsusalla@gmail.com>, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 Willy Tarreau <w@1wt.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798895918; l=6222;
 i=txm20@cantab.ac.uk; s=xfs-series; h=from:subject:message-id;
 bh=Dls3bL9arrJoh5AKjpehBzN90kOf/xD5ss2rufQuYVI=;
 b=MhTA5VjEWqdUouOpAV6ufNpFCbMPcmSELr9xLQAzSQHOo78L/KE0lqlMi7qGu2bAtWKZy8Zsq
 NP/MTDJYi7XCcmRfe3F4d2ow51Mw4fB+N7SM2wixk5vg9aBU3W7Si4u
X-Developer-Key: i=txm20@cantab.ac.uk; a=ed25519;
 pk=o3aPPy28tuG4WyITSANXyCc/wwDcWQ5hSlgPJwdntVk=
X-Endpoint-Received: by B4 Relay for txm20@cantab.ac.uk/xfs-series with auth_id=2094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A CoW-based atomic write allocates its new blocks in the CoW fork, and
moves them to the data fork when all of the data has been written. If a
page of the same range is dirtied through a mapping in the meantime,
writeback in a reflink file finds these blocks, writes the page to them,
and moves them to the data fork itself. That can be background writeback,
msync(), or the flush at the end of the atomic write.

The end of the atomic write skips what isn't in the CoW fork any more, and
returns success. But what writeback has moved can have the content of the
page, which is the old data around the bytes that were stored. Then the
write was only done in part.

The flush was added by "xfs: keep out other direct I/O during a CoW-based
atomic write". Before that, such a page could also stay dirty, and
overwrite a part of the new data later. But then the next fsync() returned
-EIO. Now there wouldn't be any error.

So before moving anything, check that all of the new blocks are still in
the CoW fork. If they aren't, do the whole write again before dropping the
IOLOCK. Just returning an error isn't enough, because blocks that
writeback has moved can also have the new data, if that was written after
the page.

If the system crashes or the process is killed before the second try is
done, a part of the new data can still be in the file. The same is true if
a try fails, for example with -EAGAIN because a page is dirty again when
the second one starts.

Atomic writes that the disk can do by itself aren't changed. In reflink
files, they have the same problem if the blocks are shared.

Tested with 400 atomic writes to a cloned file on a slow disk, and one
store through a mapping at a random time during each of them: 162 were
torn without this patch, and none with it.

Fixes: 9baeac3ab1f8 ("xfs: add xfs_file_dio_write_atomic()")
Cc: <stable@vger.kernel.org> # v6.16
Signed-off-by: Thomas Meng <txm20@cantab.ac.uk>
---
 fs/xfs/xfs_file.c    | 25 +++++++++++++++++++++++--
 fs/xfs/xfs_reflink.c | 31 +++++++++++++++++++++++++++++++
 fs/xfs/xfs_reflink.h |  2 ++
 3 files changed, 56 insertions(+), 2 deletions(-)

diff --git a/fs/xfs/xfs_file.c b/fs/xfs/xfs_file.c
index 0625122dd..a6b81bea9 100644
--- a/fs/xfs/xfs_file.c
+++ b/fs/xfs/xfs_file.c
@@ -712,6 +712,12 @@ static const struct iomap_dio_ops xfs_dio_write_ops = {
  * direct I/O.  Lock out page faults as well, and remove the range from the page
  * cache.  That writes back what was dirtied since the start of the write, and
  * waits for reads and writeback that are in flight.
+ *
+ * In reflink files, writeback uses the COW fork as well, and moves what it has
+ * written to the data fork.  If some of the new blocks are gone because of
+ * that, replacing the others could tear the write.  Return -ESTALE instead, so
+ * that the caller does all of it again.  A page that can't be removed because
+ * it is dirty again is handled in the same way.
  */
 static int
 xfs_dio_atomic_cow_write_end_io(
@@ -727,8 +733,9 @@ xfs_dio_atomic_cow_write_end_io(
 
 	xfs_ilock(ip, XFS_MMAPLOCK_EXCL);
 	error = kiocb_invalidate_pages(iocb, size);
-	if (error == -EBUSY)
-		error = -EAGAIN;
+	if (error == -EBUSY ||
+	    (!error && !xfs_reflink_has_cow_blocks(ip, iocb->ki_pos, size)))
+		error = -ESTALE;
 	error = xfs_dio_write_end_io(iocb, size, error, flags);
 	xfs_iunlock(ip, XFS_MMAPLOCK_EXCL);
 	return error;
@@ -910,6 +917,7 @@ xfs_file_dio_write_atomic(
 	trace_xfs_file_direct_write(iocb, from);
 	if (mapping_stable_writes(iocb->ki_filp->f_mapping))
 		dio_flags |= IOMAP_DIO_BOUNCE;
+redo:
 	ret = iomap_dio_rw(iocb, from, next, dops, dio_flags, NULL, 0);
 
 	/*
@@ -924,6 +932,19 @@ xfs_file_dio_write_atomic(
 		goto retry_cow;
 	}
 
+	/*
+	 * Pages were dirtied during the write, and writeback can have used some
+	 * of the new blocks for them.  A part of the data can already be in the
+	 * file, so don't just return an error, but do all of it again.  Keep
+	 * the IOLOCK, so that nobody can clone or move that part before.
+	 */
+	if (ret == -ESTALE) {
+		iov_iter_revert(from, ocount - iov_iter_count(from));
+		if (!fatal_signal_pending(current))
+			goto redo;
+		ret = -EINTR;
+	}
+
 out_unlock:
 	if (iolock)
 		xfs_iunlock(ip, iolock);
diff --git a/fs/xfs/xfs_reflink.c b/fs/xfs/xfs_reflink.c
index c832dc160..7c922e065 100644
--- a/fs/xfs/xfs_reflink.c
+++ b/fs/xfs/xfs_reflink.c
@@ -1267,6 +1267,37 @@ xfs_reflink_end_cow(
 	return error;
 }
 
+/*
+ * Check if the CoW fork has written blocks for all of a range.
+ */
+bool
+xfs_reflink_has_cow_blocks(
+	struct xfs_inode	*ip,
+	xfs_off_t		offset,
+	xfs_off_t		count)
+{
+	struct xfs_mount	*mp = ip->i_mount;
+	struct xfs_ifork	*ifp = ip->i_cowfp;
+	xfs_fileoff_t		offset_fsb = XFS_B_TO_FSBT(mp, offset);
+	xfs_fileoff_t		end_fsb = XFS_B_TO_FSB(mp, offset + count);
+	struct xfs_iext_cursor	icur;
+	struct xfs_bmbt_irec	got;
+	bool			found;
+
+	xfs_ilock(ip, XFS_ILOCK_SHARED);
+	found = xfs_iext_lookup_extent(ip, ifp, offset_fsb, &icur, &got);
+	while (found && offset_fsb < end_fsb) {
+		if (got.br_startoff > offset_fsb ||
+		    !xfs_bmap_is_written_extent(&got))
+			break;
+		offset_fsb = got.br_startoff + got.br_blockcount;
+		found = xfs_iext_next_extent(ifp, &icur, &got);
+	}
+	xfs_iunlock(ip, XFS_ILOCK_SHARED);
+
+	return offset_fsb >= end_fsb;
+}
+
 /*
  * Fully remap all of the file's data fork at once, which is the critical part
  * in achieving atomic behaviour.
diff --git a/fs/xfs/xfs_reflink.h b/fs/xfs/xfs_reflink.h
index e51a799ce..0a024b245 100644
--- a/fs/xfs/xfs_reflink.h
+++ b/fs/xfs/xfs_reflink.h
@@ -63,6 +63,8 @@ extern int xfs_reflink_cancel_cow_range(struct xfs_inode *ip, xfs_off_t offset,
 		xfs_off_t count, bool cancel_real);
 extern int xfs_reflink_end_cow(struct xfs_inode *ip, xfs_off_t offset,
 		xfs_off_t count);
+bool xfs_reflink_has_cow_blocks(struct xfs_inode *ip, xfs_off_t offset,
+		xfs_off_t count);
 int xfs_reflink_end_atomic_cow(struct xfs_inode *ip, xfs_off_t offset,
 		xfs_off_t count);
 extern int xfs_reflink_recover_cow(struct xfs_mount *mp);

-- 
2.51.0

