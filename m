From: Thomas Meng <txm20@cantab.ac.uk>
Date: Sat, 02 Jan 2027 13:18:41 +0000
Subject: [PATCH 9/9] xfs: don't cancel CoW extents that direct I/O might be
 writing to
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-xfs-cow-freed-blocks-v1-9-19cd3a306c5c@cantab.ac.uk>
References: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
In-Reply-To: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
To: Carlos Maiolino <cem@kernel.org>
Cc: "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 John Garry <john.garry@linux.dev>, Eddie Susalla <ejsusalla@gmail.com>, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 Willy Tarreau <w@1wt.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798895918; l=1876;
 i=txm20@cantab.ac.uk; s=xfs-series; h=from:subject:message-id;
 bh=5U0uqUDylRGUsLnNLJ0XlFTDQDL/4Ynrpsz3bR6/hls=;
 b=hILDdtn0wILHiru8uKOOisopOtUoiHEt19qoCHiueRcIZHsNUjraDWHAnr4XXYaR2GJAXxHeV
 CK1gis4Gj+1BNYwWrfvWOuYt89uNbvhgSQWqoNyY5P+e3N1hm7PmuqQ
X-Developer-Key: i=txm20@cantab.ac.uk; a=ed25519;
 pk=o3aPPy28tuG4WyITSANXyCc/wwDcWQ5hSlgPJwdntVk=
X-Endpoint-Received: by B4 Relay for txm20@cantab.ac.uk/xfs-series with auth_id=2094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If writeback to the CoW fork fails, xfs_end_ioend_write() removes the
staging extents in its range and frees their blocks. But a direct write to
the same range uses the same staging extents, and can still be in flight.
It then writes to blocks that don't belong to the file any more.

So only cancel staging extents that have been converted to written if there
is no direct I/O in flight. Direct I/O is counted in i_dio_count before it
looks up its blocks under the ILOCK, so it is enough to check that with the
ILOCK held. All other callers that cancel such extents have waited for
direct I/O before, or there can't be any.

Extents that stay are like those that a failed direct write leaves behind:
the next write to the range uses them, or they are freed with the inode.

Fixes: 787eb485509f ("xfs: fix and streamline error handling in xfs_end_io")
Cc: <stable@vger.kernel.org> # v4.11
Signed-off-by: Thomas Meng <txm20@cantab.ac.uk>
---
 fs/xfs/xfs_reflink.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/fs/xfs/xfs_reflink.c b/fs/xfs/xfs_reflink.c
index 7c922e065..74ea807b0 100644
--- a/fs/xfs/xfs_reflink.c
+++ b/fs/xfs/xfs_reflink.c
@@ -873,6 +873,16 @@ xfs_reflink_cancel_cow_range(
 	xfs_ilock(ip, XFS_ILOCK_EXCL);
 	xfs_trans_ijoin(tp, ip, 0);
 
+	/*
+	 * Direct writes that are in flight can be writing to extents that have
+	 * been converted already, so keep these.  All direct I/O is counted
+	 * before it looks up its blocks under the ILOCK.  This only happens
+	 * when writeback has failed: all other callers that cancel real extents
+	 * have waited for direct I/O before.
+	 */
+	if (atomic_read(&VFS_I(ip)->i_dio_count))
+		cancel_real = false;
+
 	/* Scrape out the old CoW reservations */
 	error = xfs_reflink_cancel_cow_blocks(ip, &tp, offset_fsb, end_fsb,
 			cancel_real);

-- 
2.51.0

