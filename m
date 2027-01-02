From: Thomas Meng <txm20@cantab.ac.uk>
Date: Sat, 02 Jan 2027 13:18:36 +0000
Subject: [PATCH 4/9] xfs: keep out other direct I/O during a CoW-based
 atomic write
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-xfs-cow-freed-blocks-v1-4-19cd3a306c5c@cantab.ac.uk>
References: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
In-Reply-To: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
To: Carlos Maiolino <cem@kernel.org>
Cc: "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 John Garry <john.garry@linux.dev>, Eddie Susalla <ejsusalla@gmail.com>, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 Willy Tarreau <w@1wt.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798895917; l=6405;
 i=txm20@cantab.ac.uk; s=xfs-series; h=from:subject:message-id;
 bh=Y2n8d8z6uTgBNgBrc7XfURijdMlsFGTBfF+A8mEztzs=;
 b=U1TOBkZ+QDftQoeufK3noThK83P4HNrYFKBf7yzmBXrM37FDAlrPeWQwP3bO914s85t8Ik+qa
 BsSRDIwPqQ2DWxm4TLJUBQte6C04hFb77ptuY3Ki1qF2Z1nA+qS3p9d
X-Developer-Key: i=txm20@cantab.ac.uk; a=ed25519;
 pk=o3aPPy28tuG4WyITSANXyCc/wwDcWQ5hSlgPJwdntVk=
X-Endpoint-Received: by B4 Relay for txm20@cantab.ac.uk/xfs-series with auth_id=2094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Atomic writes that the disk can't do by itself go to new blocks in the CoW
fork. When they are done, these replace the old blocks in the data fork,
whether the old ones are shared or not. If they aren't shared, they are
freed. But nothing waits for other direct I/O that has already looked up
its blocks. It can then write to blocks that don't belong to the file any
more, or read from them.

So wait for all direct I/O to the file before an atomic write that uses
the CoW fork, and hold the IOLOCK exclusively until it is done. Unaligned
direct writes that may have to zero the rest of a block already work in
the same way.

Page faults and writeback don't take the IOLOCK. So before replacing the
blocks, take the MMAPLOCK as well, and remove the range from the page
cache. If a page can't be removed because it is dirty again, return
-EAGAIN, as at the start of an atomic write.

That isn't enough to keep the write atomic if pages of its range are
dirtied in the meantime, because writeback can use some of the new blocks
for them. See "xfs: redo CoW-based atomic writes if writeback has used
their blocks" for that.

The cost is that only one of these atomic writes can run at a time, and
that all other reads and writes of the same file have to wait for it.
Atomic writes that the disk can do by itself can still run in parallel.

Fixes: 9baeac3ab1f8 ("xfs: add xfs_file_dio_write_atomic()")
Cc: <stable@vger.kernel.org> # v6.16
Signed-off-by: Thomas Meng <txm20@cantab.ac.uk>
---
 fs/xfs/xfs_file.c    | 66 +++++++++++++++++++++++++++++++++++++++++-----------
 fs/xfs/xfs_reflink.c |  3 +++
 2 files changed, 56 insertions(+), 13 deletions(-)

diff --git a/fs/xfs/xfs_file.c b/fs/xfs/xfs_file.c
index f55a2de84..b8ba443a0 100644
--- a/fs/xfs/xfs_file.c
+++ b/fs/xfs/xfs_file.c
@@ -702,6 +702,40 @@ static const struct iomap_dio_ops xfs_dio_write_ops = {
 	.end_io		= xfs_dio_write_end_io,
 };
 
+/*
+ * Complete a COW-based atomic write.
+ *
+ * This replaces blocks whether they are shared or not, so the old ones can be
+ * freed, and nobody may be using them anymore.  The caller keeps out other
+ * direct I/O.  Lock out page faults as well, and remove the range from the page
+ * cache.  That writes back what was dirtied since the start of the write, and
+ * waits for reads and writeback that are in flight.
+ */
+static int
+xfs_dio_atomic_cow_write_end_io(
+	struct kiocb		*iocb,
+	ssize_t			size,
+	int			error,
+	unsigned int		flags)
+{
+	struct xfs_inode	*ip = XFS_I(file_inode(iocb->ki_filp));
+
+	if (error || !size)
+		return xfs_dio_write_end_io(iocb, size, error, flags);
+
+	xfs_ilock(ip, XFS_MMAPLOCK_EXCL);
+	error = kiocb_invalidate_pages(iocb, size);
+	if (error == -EBUSY)
+		error = -EAGAIN;
+	error = xfs_dio_write_end_io(iocb, size, error, flags);
+	xfs_iunlock(ip, XFS_MMAPLOCK_EXCL);
+	return error;
+}
+
+static const struct iomap_dio_ops xfs_dio_atomic_cow_write_ops = {
+	.end_io		= xfs_dio_atomic_cow_write_end_io,
+};
+
 static void
 xfs_dio_zoned_submit_io(
 	const struct iomap_iter	*iter,
@@ -825,8 +859,9 @@ xfs_file_dio_write_zoned(
  * - REQ_ATOMIC-based, which would typically use some form of HW offload in the
  *   disk
  * - COW-based, which uses a COW fork as a staging extent for data updates
- *   before atomically updating extent mappings for the range being written
- *
+ *   before atomically updating extent mappings for the range being written.
+ *   This frees the old blocks, so there must not be any other direct I/O to the
+ *   file until it is done.
  */
 static noinline ssize_t
 xfs_file_dio_write_atomic(
@@ -837,18 +872,23 @@ xfs_file_dio_write_atomic(
 	unsigned int		iolock = XFS_IOLOCK_SHARED;
 	ssize_t			ret, ocount = iov_iter_count(from);
 	unsigned int		dio_flags = 0;
-	iomap_iter_next_fn	next;
+	iomap_iter_next_fn	next = xfs_direct_write_iomap_next;
+	const struct iomap_dio_ops *dops = &xfs_dio_write_ops;
 
 	/*
 	 * HW offload should be faster, so try that first if it is already
 	 * known that the write length is not too large.
 	 */
-	if (ocount > xfs_inode_buftarg(ip)->bt_awu_max)
+	if (ocount > xfs_inode_buftarg(ip)->bt_awu_max) {
+retry_cow:
+		if (iocb->ki_flags & IOCB_NOWAIT)
+			return -EAGAIN;
+		iolock = XFS_IOLOCK_EXCL;
+		dio_flags = IOMAP_DIO_FORCE_WAIT;
 		next = xfs_atomic_write_cow_iomap_next;
-	else
-		next = xfs_direct_write_iomap_next;
+		dops = &xfs_dio_atomic_cow_write_ops;
+	}
 
-retry:
 	ret = xfs_ilock_iocb_for_write(iocb, &iolock);
 	if (ret)
 		return ret;
@@ -857,8 +897,10 @@ xfs_file_dio_write_atomic(
 	if (ret)
 		goto out_unlock;
 
-	/* Demote similar to xfs_file_dio_write_aligned() */
-	if (iolock == XFS_IOLOCK_EXCL) {
+	if (dio_flags & IOMAP_DIO_FORCE_WAIT) {
+		inode_dio_wait(VFS_I(ip));
+	} else if (iolock == XFS_IOLOCK_EXCL) {
+		/* Demote similar to xfs_file_dio_write_aligned() */
 		xfs_ilock_demote(ip, XFS_IOLOCK_EXCL);
 		iolock = XFS_IOLOCK_SHARED;
 	}
@@ -866,8 +908,7 @@ xfs_file_dio_write_atomic(
 	trace_xfs_file_direct_write(iocb, from);
 	if (mapping_stable_writes(iocb->ki_filp->f_mapping))
 		dio_flags |= IOMAP_DIO_BOUNCE;
-	ret = iomap_dio_rw(iocb, from, next, &xfs_dio_write_ops, dio_flags,
-			NULL, 0);
+	ret = iomap_dio_rw(iocb, from, next, dops, dio_flags, NULL, 0);
 
 	/*
 	 * The retry mechanism is based on the iomap_iter_next_fn callback
@@ -878,8 +919,7 @@ xfs_file_dio_write_atomic(
 	 */
 	if (ret == -ENOPROTOOPT && next == xfs_direct_write_iomap_next) {
 		xfs_iunlock(ip, iolock);
-		next = xfs_atomic_write_cow_iomap_next;
-		goto retry;
+		goto retry_cow;
 	}
 
 out_unlock:
diff --git a/fs/xfs/xfs_reflink.c b/fs/xfs/xfs_reflink.c
index f842d4eb2..eb24ad322 100644
--- a/fs/xfs/xfs_reflink.c
+++ b/fs/xfs/xfs_reflink.c
@@ -78,6 +78,9 @@
  * is direct I/O in flight.  Writeback that is overwriting such a block is
  * waited for by the direct writes that use the CoW fork.
  *
+ * CoW-based atomic writes always replace blocks, whether they are shared or
+ * not.  So they wait for other direct I/O, and keep it out until they are done.
+ *
  * When dirty pages are being written out (typically in writepage), the
  * delalloc reservations are converted into unwritten mappings by
  * allocating blocks and replacing the delalloc mapping with real ones.

-- 
2.51.0

