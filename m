From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 30 Dec 2026 18:47:38 +0900
Subject: [PATCH v3 4/4] xfs: punch delalloc blocks past EOF before mapping
 a pNFS layout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-xfs-pnfs-delalloc-eof-v3-4-c04e646b0abe@samsung.com>
References: <20261230-xfs-pnfs-delalloc-eof-v3-0-c04e646b0abe@samsung.com>
In-Reply-To: <20261230-xfs-pnfs-delalloc-eof-v3-0-c04e646b0abe@samsung.com>
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: "Darrick J. Wong" <djwong@kernel.org>, Dave Chinner <dgc@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Chuck Lever <cel@kernel.org>, 
 Jeff Layton <jlayton@kernel.org>, linux-nfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798624054; l=1488;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=xH+wbgtAd0KRzZLr1ubj92Og+hugkTgZNj7nFseTpkk=;
 b=6LT1UNaqNQ8cLirLBhZFYp5Lxsng8En8yJmVYeZwLIokrnikg3L9R6mxOWrJfjVi2jH+/Zxt4
 yDHg5jL14NfDS/lIsM59TymMxDxLoNa/3I6FkyqMTuHawljBKYNCSg9
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Writeback on fragmented free space can leave speculative preallocation
past EOF as delalloc. A LAYOUTGET over it warns in nfsd and fails.

Punch it before the lookup. This needs "xfs: handle cached and delalloc
blocks past EOF in a pNFS LAYOUTCOMMIT", or a local store can be lost.

Fixes: 527851124d10 ("xfs: implement pNFS export operations")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Tested with pynfs on XFS_DEBUG, with the bmap_alloc_minlen_extent error
tag set to leave delalloc blocks. A LAYOUTGET over them no longer
asserts.

With blocks smaller than a page, a direct I/O append on the server can
lose a later mmap store into a hole behind the old EOF, also without
pNFS. Delalloc blocks there hid that, and this patch can leave a hole
instead. I will look at it separately.
---
 fs/xfs/xfs_pnfs.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/fs/xfs/xfs_pnfs.c b/fs/xfs/xfs_pnfs.c
index 3e90dfefb1..1dfd253afb 100644
--- a/fs/xfs/xfs_pnfs.c
+++ b/fs/xfs/xfs_pnfs.c
@@ -196,6 +196,13 @@ xfs_fs_map_blocks(
 	if (WARN_ON_ONCE(error))
 		goto out_unlock;
 
+	/*
+	 * Writeback can leave speculative preallocation past EOF as delalloc,
+	 * and does not come back for it without dirty data. A layout cannot
+	 * describe it.
+	 */
+	xfs_free_posteof_delalloc(ip);
+
 	end_fsb = XFS_B_TO_FSB(mp, (xfs_ufsize_t)offset + length);
 	offset_fsb = XFS_B_TO_FSBT(mp, offset);
 

-- 
2.43.0

