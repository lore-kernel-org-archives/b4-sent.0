From: Thomas Meng <txm20@cantab.ac.uk>
Date: Sat, 02 Jan 2027 13:18:37 +0000
Subject: [PATCH 5/9] xfs: don't use the CoW fork for writeback to
 non-reflink files
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-xfs-cow-freed-blocks-v1-5-19cd3a306c5c@cantab.ac.uk>
References: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
In-Reply-To: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
To: Carlos Maiolino <cem@kernel.org>
Cc: "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 John Garry <john.garry@linux.dev>, Eddie Susalla <ejsusalla@gmail.com>, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 Willy Tarreau <w@1wt.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798895917; l=3484;
 i=txm20@cantab.ac.uk; s=xfs-series; h=from:subject:message-id;
 bh=+be8yLYv+ZtFPkAhJtUcbRLG7zhlYlkNH1gpO45RTp8=;
 b=4RLKiV3bIv8LmNfAGs3P8ZSeXiRcYm4Lab6IaOOivnrPS5ZpV90BoPqsyHlH+gfywBzVR/txq
 O2Vzkp/5OP/B3LeuUmV//xP33g+k6b5exOFQdoLkdSrRtZK6T3QhmQB
X-Developer-Key: i=txm20@cantab.ac.uk; a=ed25519;
 pk=o3aPPy28tuG4WyITSANXyCc/wwDcWQ5hSlgPJwdntVk=
X-Endpoint-Received: by B4 Relay for txm20@cantab.ac.uk/xfs-series with auth_id=2094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CoW-based atomic writes also work on files without the reflink flag. They
can leave staging extents in the CoW fork, because of the CoW extent size
hint, or because the write has failed.

All other direct writes only look at the CoW fork of reflink files. In
files without the flag, they just overwrite blocks. But writeback looks at
the CoW fork of every file that has extents there. So it writes to what an
atomic write has left behind, and when it is done, the blocks in the data
fork are replaced and freed. If a direct write to the same blocks is still
in flight, it then writes to blocks that don't belong to the file any
more.

So only use the CoW fork for writeback if direct writes use it as well.
Atomic writes don't need this either: before they replace the blocks in
the data fork, they write back everything that is dirty in their range,
and wait for that.

Fixes: 9baeac3ab1f8 ("xfs: add xfs_file_dio_write_atomic()")
Cc: <stable@vger.kernel.org> # v6.16
Signed-off-by: Thomas Meng <txm20@cantab.ac.uk>
---
 fs/xfs/xfs_aops.c    | 19 +++++++++++++++++--
 fs/xfs/xfs_reflink.c |  2 ++
 2 files changed, 19 insertions(+), 2 deletions(-)

diff --git a/fs/xfs/xfs_aops.c b/fs/xfs/xfs_aops.c
index 4ed11eb07..df004bc02 100644
--- a/fs/xfs/xfs_aops.c
+++ b/fs/xfs/xfs_aops.c
@@ -112,6 +112,21 @@ xfs_discard_folio(
 				folio_next_pos(folio), NULL);
 }
 
+/*
+ * Check if there can be blocks for writeback in the COW fork.
+ *
+ * Atomic writes also use the COW fork of files without the reflink flag, and
+ * can leave extents there.  But all other direct writes to these files just
+ * overwrite blocks.  So writeback has to do that as well.  If it used these
+ * extents, it would free the blocks that a direct write might be writing to.
+ */
+static inline bool
+xfs_wb_has_cow_data(
+	const struct xfs_inode	*ip)
+{
+	return xfs_is_cow_inode(ip) && xfs_inode_has_cow_data(ip);
+}
+
 /*
  * Fast revalidation of the cached writeback mapping. Return true if the current
  * mapping is valid, false otherwise.
@@ -145,7 +160,7 @@ xfs_imap_valid(
 				XFS_WPC(wpc)->data_seq, XFS_DATA_FORK);
 		return false;
 	}
-	if (xfs_inode_has_cow_data(ip) &&
+	if (xfs_wb_has_cow_data(ip) &&
 	    XFS_WPC(wpc)->cow_seq != READ_ONCE(ip->i_cowfp->if_seq)) {
 		trace_xfs_wb_cow_iomap_invalid(ip, &wpc->iomap,
 				XFS_WPC(wpc)->cow_seq, XFS_COW_FORK);
@@ -212,7 +227,7 @@ xfs_map_blocks(
 	 * Check if this is offset is covered by a COW extents, and if yes use
 	 * it directly instead of looking up anything in the data fork.
 	 */
-	if (xfs_inode_has_cow_data(ip) &&
+	if (xfs_wb_has_cow_data(ip) &&
 	    xfs_iext_lookup_extent(ip, ip->i_cowfp, offset_fsb, &icur, &imap))
 		cow_fsb = imap.br_startoff;
 	if (cow_fsb != NULLFILEOFF && cow_fsb <= offset_fsb) {
diff --git a/fs/xfs/xfs_reflink.c b/fs/xfs/xfs_reflink.c
index eb24ad322..6ef2403b3 100644
--- a/fs/xfs/xfs_reflink.c
+++ b/fs/xfs/xfs_reflink.c
@@ -80,6 +80,8 @@
  *
  * CoW-based atomic writes always replace blocks, whether they are shared or
  * not.  So they wait for other direct I/O, and keep it out until they are done.
+ * They also work on files without the reflink flag.  Nobody else uses the CoW
+ * fork of these, so it doesn't matter what an atomic write leaves there.
  *
  * When dirty pages are being written out (typically in writepage), the
  * delalloc reservations are converted into unwritten mappings by

-- 
2.51.0

