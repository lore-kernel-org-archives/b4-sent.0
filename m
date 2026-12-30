From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 30 Dec 2026 18:47:36 +0900
Subject: [PATCH v3 2/4] xfs: split a helper out of xfs_free_eofblocks()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-xfs-pnfs-delalloc-eof-v3-2-c04e646b0abe@samsung.com>
References: <20261230-xfs-pnfs-delalloc-eof-v3-0-c04e646b0abe@samsung.com>
In-Reply-To: <20261230-xfs-pnfs-delalloc-eof-v3-0-c04e646b0abe@samsung.com>
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: "Darrick J. Wong" <djwong@kernel.org>, Dave Chinner <dgc@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Chuck Lever <cel@kernel.org>, 
 Jeff Layton <jlayton@kernel.org>, linux-nfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798624054; l=3451;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=dxOfCInYoLSSE4K/iExYPh7OMUE6a5vOnblCbyxHQM4=;
 b=TstPYavxeEzYAdiPznQ34catk0GDmPtaTokESH44c9fnZAmsvkBL++cwZpAMMwo60UNOwuiJE
 M+VuApvAhywAkp2xHov7QOOU1CLCbeHNdG66+qnx3q+/faL3wNmWBV5
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The pNFS code has to punch delalloc blocks past EOF too. It can leave
the allocated ones alone, as a layout can describe them, and freeing
them takes a transaction. Move the part for preallocated and append-only
files, which only punches delalloc, to a helper.

The helper also skips an extent list that has not been read in, and an
eofblocks tag that is not set.

Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Nothing changes for the current callers. They call
xfs_can_free_eofblocks() first, which returns false while the extents
have not been read in.

Calling xfs_free_eofblocks() from the pNFS code does not fit. If the
file is not preallocated, it also frees allocated blocks. A READ
LAYOUTGET would then need a transaction, and a check for a read-only
mount. A LAYOUTCOMMIT outside its layout would lose the blocks it has
just converted.

The tag stays on a file that is neither preallocated nor append-only, as
blockgc can still have allocated blocks to free there.
---
 fs/xfs/xfs_bmap_util.c | 32 ++++++++++++++++++++++++++------
 fs/xfs/xfs_bmap_util.h |  1 +
 2 files changed, 27 insertions(+), 6 deletions(-)

diff --git a/fs/xfs/xfs_bmap_util.c b/fs/xfs/xfs_bmap_util.c
index 4808bb728a..dd748859ea 100644
--- a/fs/xfs/xfs_bmap_util.c
+++ b/fs/xfs/xfs_bmap_util.c
@@ -567,6 +567,31 @@ xfs_can_free_eofblocks(
 	return found_blocks;
 }
 
+/*
+ * Punch the delalloc blocks past EOF, which never hold data. Preallocated and
+ * append-only files keep their other blocks past EOF, so nothing is left for
+ * blockgc in them. An extent list that has not been read in has no delalloc
+ * extents, though i_delayed_blks can still count COW fork blocks.
+ */
+void
+xfs_free_posteof_delalloc(
+	struct xfs_inode	*ip)
+{
+	if (!(inode_state_read_once(VFS_I(ip)) & I_FREEING))
+		xfs_assert_ilocked(ip, XFS_IOLOCK_EXCL);
+
+	if (ip->i_delayed_blks && !xfs_need_iread_extents(&ip->i_df))
+		xfs_bmap_punch_delalloc_range(ip, XFS_DATA_FORK,
+				round_up(XFS_ISIZE(ip),
+					 ip->i_mount->m_sb.sb_blocksize),
+				LLONG_MAX, NULL);
+
+	/* Do not take the AG lock if there is no tag to clear. */
+	if ((ip->i_diflags & (XFS_DIFLAG_PREALLOC | XFS_DIFLAG_APPEND)) &&
+	    xfs_iflags_test(ip, XFS_IEOFBLOCKS))
+		xfs_inode_clear_eofblocks_tag(ip);
+}
+
 /*
  * This is called to free any blocks beyond eof. The caller must hold
  * IOLOCK_EXCL unless we are in the inode reclaim path and have the only
@@ -595,12 +620,7 @@ xfs_free_eofblocks(
 	 * place for preallocated files.
 	 */
 	if (ip->i_diflags & (XFS_DIFLAG_PREALLOC | XFS_DIFLAG_APPEND)) {
-		if (ip->i_delayed_blks) {
-			xfs_bmap_punch_delalloc_range(ip, XFS_DATA_FORK,
-				round_up(XFS_ISIZE(ip), mp->m_sb.sb_blocksize),
-				LLONG_MAX, NULL);
-		}
-		xfs_inode_clear_eofblocks_tag(ip);
+		xfs_free_posteof_delalloc(ip);
 		return 0;
 	}
 
diff --git a/fs/xfs/xfs_bmap_util.h b/fs/xfs/xfs_bmap_util.h
index c7b48b2602..b8562acabf 100644
--- a/fs/xfs/xfs_bmap_util.h
+++ b/fs/xfs/xfs_bmap_util.h
@@ -71,6 +71,7 @@ int	xfs_insert_file_space(struct xfs_inode *, xfs_off_t offset,
 
 /* EOF block manipulation functions */
 bool	xfs_can_free_eofblocks(struct xfs_inode *ip);
+void	xfs_free_posteof_delalloc(struct xfs_inode *ip);
 int	xfs_free_eofblocks(struct xfs_inode *ip);
 
 int	xfs_swap_extents(struct xfs_inode *ip, struct xfs_inode *tip,

-- 
2.43.0

