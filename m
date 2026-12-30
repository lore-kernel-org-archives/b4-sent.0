From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 30 Dec 2026 18:47:35 +0900
Subject: [PATCH v3 1/4] xfs: wait for direct I/O in the pNFS layout
 operations
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-xfs-pnfs-delalloc-eof-v3-1-c04e646b0abe@samsung.com>
References: <20261230-xfs-pnfs-delalloc-eof-v3-0-c04e646b0abe@samsung.com>
In-Reply-To: <20261230-xfs-pnfs-delalloc-eof-v3-0-c04e646b0abe@samsung.com>
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: "Darrick J. Wong" <djwong@kernel.org>, Dave Chinner <dgc@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Chuck Lever <cel@kernel.org>, 
 Jeff Layton <jlayton@kernel.org>, linux-nfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798624054; l=2207;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=US+wmYFvvqjP5/v9yNBEPlyzH7deEdbD9EYMTey4MG4=;
 b=b3GPMg9xREj3qVt/Qw7r/k9fnVJ1XTHWrhzZUI82YIDPu3zfZw4qNj7iuVYNi7h7CqDAZlvnp
 U5l2inmXIxZCfBJ2Iw5Xg+FH5daNC4nNsfdpdmKGzCj/Q1ZQSmmiu9e
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Async direct I/O completion converts unwritten extents and moves i_size
without the iolock. A READ layout can then describe finished data as a
hole, and a LAYOUTCOMMIT can move i_size back over a finished append.

Wait for direct I/O after taking the iolock, as fallocate does.

Suggested-by: Christoph Hellwig <hch@lst.de>
Fixes: 527851124d10 ("xfs: implement pNFS export operations")
Cc: <stable@vger.kernel.org> # 23ba20ef280c: xfs: take the invalidate lock while mapping a pNFS layout
Cc: <stable@vger.kernel.org> # 855abf2cf8cd: xfs: test for realtime and reflink under the pNFS locks
Cc: <stable@vger.kernel.org> # e735d7fcc69b: xfs: take the MMAPLOCK in xfs_fs_commit_blocks()
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Tested with pynfs and delayed I/O. A READ LAYOUTGET during an async
direct write returned NONE_DATA. It now waits and returns READ_DATA.

A client that had not answered the recall committed blocks outside its
layout, and a readahead in flight made the LAYOUTCOMMIT wait after it
had read i_size. Without the wait in xfs_fs_commit_blocks(), 423 of 888
finished writes lost data past the new size. With it, none of 704 did.

nfsd samples i_size before it calls ->commit_blocks, so the LAYOUTCOMMIT
reply can still name the smaller size. I will send an nfsd patch for
that separately.
---
 fs/xfs/xfs_pnfs.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/fs/xfs/xfs_pnfs.c b/fs/xfs/xfs_pnfs.c
index de7b8ac884..06b5a49997 100644
--- a/fs/xfs/xfs_pnfs.c
+++ b/fs/xfs/xfs_pnfs.c
@@ -159,6 +159,9 @@ xfs_fs_map_blocks(
 	 */
 	xfs_ilock(ip, XFS_IOLOCK_EXCL | XFS_MMAPLOCK_EXCL);
 
+	/* Wait on dio to ensure i_size and the extent states have settled. */
+	inode_dio_wait(inode);
+
 	/*
 	 * We can't export inodes residing on the realtime device.  The realtime
 	 * device doesn't have a UUID to identify it, so the client has no way
@@ -327,6 +330,9 @@ xfs_fs_commit_blocks(
 	 */
 	xfs_ilock(ip, XFS_IOLOCK_EXCL | XFS_MMAPLOCK_EXCL);
 
+	/* Wait on dio to ensure i_size has settled. */
+	inode_dio_wait(inode);
+
 	size = i_size_read(inode);
 	if (new_size > size) {
 		update_isize = true;

-- 
2.43.0

