From: Thomas Meng <txm20@cantab.ac.uk>
Date: Sat, 02 Jan 2027 13:18:33 +0000
Subject: [PATCH 1/9] xfs: zero the rest of blocks that only exist in the
 CoW fork
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-xfs-cow-freed-blocks-v1-1-19cd3a306c5c@cantab.ac.uk>
References: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
In-Reply-To: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
To: Carlos Maiolino <cem@kernel.org>
Cc: "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 John Garry <john.garry@linux.dev>, Eddie Susalla <ejsusalla@gmail.com>, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 Willy Tarreau <w@1wt.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798895917; l=2581;
 i=txm20@cantab.ac.uk; s=xfs-series; h=from:subject:message-id;
 bh=08CVBDWjwVI1JofMRWjVo0MJaXp23odKUdbVqCNeqHQ=;
 b=rk5NsVHsvNuXLedXXAYGIaejILIhp4YxnCpJKGaG1kjl373bbWd/JpTyeBZD3C8um/5VjlESX
 NeARSzi5enrCYX9biYTh9lZYPfqmP84RHgpshc12shynONw/PuB3XnR
X-Developer-Key: i=txm20@cantab.ac.uk; a=ed25519;
 pk=o3aPPy28tuG4WyITSANXyCc/wwDcWQ5hSlgPJwdntVk=
X-Endpoint-Received: by B4 Relay for txm20@cantab.ac.uk/xfs-series with auth_id=2094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Because of the CoW extent size hint, the CoW fork can have an extent where
the data fork has a hole. If a buffered write only covers a part of such a
block, iomap reads the rest from that extent unless it is unwritten.

CoW fork extents are converted to written before the data is submitted. So
if a direct write to the same block is still in flight, the buffered write
reads what was in the block before it was allocated. That then becomes
part of the file.

Nothing has been written to the file at this offset yet, so report the
extent as unwritten, and iomap zeroes the rest of the block. This is also
what happens if the direct write goes to an unwritten extent in the data
fork. DAX already zeroes the rest of the block if there is no source
mapping, so it doesn't need this.

Fixes: db46e604adf8 ("xfs: merge COW handling into xfs_file_iomap_begin_delay")
Cc: <stable@vger.kernel.org> # v5.1
Signed-off-by: Thomas Meng <txm20@cantab.ac.uk>
---
 fs/xfs/xfs_iomap.c | 19 +++++++++++++++++++
 1 file changed, 19 insertions(+)

diff --git a/fs/xfs/xfs_iomap.c b/fs/xfs/xfs_iomap.c
index 4798ae51e..018f6956c 100644
--- a/fs/xfs/xfs_iomap.c
+++ b/fs/xfs/xfs_iomap.c
@@ -868,6 +868,22 @@ xfs_bmap_hw_atomic_write_possible(
 	return len <= xfs_inode_buftarg(ip)->bt_awu_max;
 }
 
+/*
+ * Prepare a COW fork extent over a hole in the data fork for a buffered write.
+ *
+ * Without a source mapping, iomap fills the rest of a partially written block
+ * from the extent itself if it isn't unwritten.  But COW fork extents are
+ * converted before the data is written, so if a direct write to it is still in
+ * flight that would bring back what was in the block before it was allocated.
+ * Nothing has been written to the file there yet, so it has to be zeroed.
+ */
+static inline void
+xfs_iomap_cow_over_hole(
+	struct xfs_bmbt_irec	*cmap)
+{
+	cmap->br_state = XFS_EXT_UNWRITTEN;
+}
+
 static int
 xfs_direct_write_iomap_begin(
 	struct inode		*inode,
@@ -1050,6 +1066,8 @@ xfs_direct_write_iomap_begin(
 		error = xfs_bmbt_to_iomap(ip, srcmap, &imap, flags, 0, seq);
 		if (error)
 			goto out_unlock;
+	} else if (!(flags & IOMAP_DIRECT) && !IS_DAX(inode)) {
+		xfs_iomap_cow_over_hole(&cmap);
 	}
 	seq = xfs_iomap_inode_sequence(ip, IOMAP_F_SHARED);
 	xfs_iunlock(ip, lockmode);
@@ -2128,6 +2146,7 @@ xfs_buffered_write_iomap_begin(
 	} else {
 		xfs_trim_extent(&cmap, offset_fsb,
 				imap.br_startoff - offset_fsb);
+		xfs_iomap_cow_over_hole(&cmap);
 	}
 
 	iomap_flags |= IOMAP_F_SHARED;

-- 
2.51.0

