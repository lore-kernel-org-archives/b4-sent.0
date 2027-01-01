From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 01 Jan 2027 23:05:37 +0900
Subject: [PATCH v4 2/2] xfs: refuse a pNFS layout over delalloc past EOF
 without a warning
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-xfs-pnfs-delalloc-eof-v4-2-60e8e2cb3dcf@samsung.com>
References: <20270101-xfs-pnfs-delalloc-eof-v4-0-60e8e2cb3dcf@samsung.com>
In-Reply-To: <20270101-xfs-pnfs-delalloc-eof-v4-0-60e8e2cb3dcf@samsung.com>
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: "Darrick J. Wong" <djwong@kernel.org>, Dave Chinner <dgc@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Josef Bacik <josef@bacik.io>, 
 Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 linux-nfs@vger.kernel.org, linux-kernel@vger.kernel.org, pdaejun@gmail.com, 
 stable@vger.kernel.org, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798812335; l=2534;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=jjJ8/BvVVeWeT67oJlIPodPrleR1+AZsF5uZOmLG9+k=;
 b=ojzNukGUyRwn8ageGxCwXACzIsU7GdskK1W59HtFpirD4LJpb9MBRBhgTOG8MuN1E9Po4YaPX
 qIA2bo63SicDd3NBTBdIQWZEx3pspUT1LY7S4Gp27XCa+t/h4pVSc4V
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writeback can leave delalloc blocks past EOF when no free extent is as
long as the delalloc extent. nfsd refuses a layout over them, but with a
WARN, and XFS debug kernels hit an assertion.

Return -ENXIO to avoid both. A write LAYOUTGET still marks the inode as
preallocated first.

Freeing the blocks would give out a layout, and a folio cached with the
old EOF could then overwrite the client's append. Other layouts past EOF
still have that problem.

Delalloc inside EOF is a bug, so keep both warnings for it.

Fixes: 527851124d10 ("xfs: implement pNFS export operations")
Cc: <stable@vger.kernel.org> # 97bdbf2613eb: xfs: fix use of uninitialized imap in xfs_fs_map_blocks error path
Cc: <stable@vger.kernel.org>
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
xfs_free_eofblocks() would lose the append in the same way. It would also
free allocated blocks, unless the inode is marked as preallocated. A
server mmap store can need those blocks after a direct append. That loss
also happens without pNFS and needs its own fix.
---
 fs/xfs/xfs_pnfs.c | 19 +++++++++++++++++--
 1 file changed, 17 insertions(+), 2 deletions(-)

diff --git a/fs/xfs/xfs_pnfs.c b/fs/xfs/xfs_pnfs.c
index f278969caa..54f4bcf043 100644
--- a/fs/xfs/xfs_pnfs.c
+++ b/fs/xfs/xfs_pnfs.c
@@ -223,8 +223,6 @@ xfs_fs_map_blocks(
 				offset_fsb);
 	seq = xfs_iomap_inode_sequence(ip, 0);
 
-	ASSERT(!nimaps || imap.br_startblock != DELAYSTARTBLOCK);
-
 	if (write && (!nimaps || imap.br_startblock == HOLESTARTBLOCK)) {
 		if (offset + length > XFS_ISIZE(ip))
 			end_fsb = xfs_iomap_eof_align_last_fsb(ip, end_fsb);
@@ -259,6 +257,23 @@ xfs_fs_map_blocks(
 		if (error)
 			goto out_unlock;
 	}
+
+	/*
+	 * Writeback can leave delalloc past EOF. It has no disk address, so let
+	 * the client do its I/O through the server. Delalloc inside EOF is a
+	 * bug, so leave it to the warnings below and in nfsd.
+	 *
+	 * Test only after marking the inode above: without the mark, blockgc
+	 * can free allocated blocks that a store through an existing mmap needs
+	 * once a direct append has moved EOF over them. That problem does not
+	 * need pNFS.
+	 */
+	if (imap.br_startblock == DELAYSTARTBLOCK &&
+	    imap.br_startoff >= XFS_B_TO_FSB(mp, XFS_ISIZE(ip))) {
+		error = -ENXIO;
+		goto out_unlock;
+	}
+	ASSERT(imap.br_startblock != DELAYSTARTBLOCK);
 	xfs_iunlock(ip, XFS_IOLOCK_EXCL | XFS_MMAPLOCK_EXCL);
 
 	error = xfs_bmbt_to_iomap(ip, iomap, &imap, 0, 0, seq);

-- 
2.43.0

