From: Thomas Meng <txm20@cantab.ac.uk>
Date: Sat, 02 Jan 2027 13:18:34 +0000
Subject: [PATCH 2/9] xfs: don't write over CoW fork extents in place beyond
 EOF
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-xfs-cow-freed-blocks-v1-2-19cd3a306c5c@cantab.ac.uk>
References: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
In-Reply-To: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
To: Carlos Maiolino <cem@kernel.org>
Cc: "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 John Garry <john.garry@linux.dev>, Eddie Susalla <ejsusalla@gmail.com>, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 Willy Tarreau <w@1wt.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798895917; l=1747;
 i=txm20@cantab.ac.uk; s=xfs-series; h=from:subject:message-id;
 bh=vNDmloHSKBMbnvWTd4+RWWTfWdW0WtyXF+pgbKhHGlA=;
 b=A1+1tTSwu4q/P9OphFXztNINoATktQLTSJUgIyO6p5RdyCKfeeUQD7M/+ouUvV8X1qNmt5y6B
 RD8L8Cf+S3IBumwrj3D2L3/KeTBQJbOQR/ImTLeBneXCZv5gEULy6v/
X-Developer-Key: i=txm20@cantab.ac.uk; a=ed25519;
 pk=o3aPPy28tuG4WyITSANXyCc/wwDcWQ5hSlgPJwdntVk=
X-Endpoint-Received: by B4 Relay for txm20@cantab.ac.uk/xfs-series with auth_id=2094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a direct write finds a hole in the data fork and an extent in the CoW
fork behind it, xfs_direct_write_iomap_begin() only allocates blocks up to
that extent. The rest of the write is supposed to go to the CoW fork.

But beyond EOF, the allocation is rounded up to the stripe unit or the
extent size hint. That only looks at the data fork, so the new blocks can
reach into the range of the CoW fork extent, and the write uses all of
them in place. If another direct write uses the CoW fork extent at the
same time, the end of the CoW frees these blocks while the first one is
still writing to them.

So trim the mapping to what the write has asked for. It still allocates
the same blocks, but looks up the rest of its range again and finds the
CoW fork extent.

Fixes: 43caeb187deb ("xfs: move mappings from cow fork to data fork after copy-write")
Cc: <stable@vger.kernel.org> # v4.9
Signed-off-by: Thomas Meng <txm20@cantab.ac.uk>
---
 fs/xfs/xfs_iomap.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/fs/xfs/xfs_iomap.c b/fs/xfs/xfs_iomap.c
index 018f6956c..07f8ff0ba 100644
--- a/fs/xfs/xfs_iomap.c
+++ b/fs/xfs/xfs_iomap.c
@@ -1054,6 +1054,14 @@ xfs_direct_write_iomap_begin(
 	if (error)
 		return error;
 
+	/*
+	 * Allocations beyond EOF are rounded up.  Don't let the write use more
+	 * than we have looked at: if there is an extent in the COW fork behind
+	 * that, the rest of the write has to go there.
+	 */
+	xfs_trim_extent(&imap, offset_fsb,
+			xfs_iomap_end_fsb(mp, offset, length) - offset_fsb);
+
 	trace_xfs_iomap_alloc(ip, offset, length, XFS_DATA_FORK, &imap);
 	return xfs_bmbt_to_iomap(ip, iomap, &imap, flags,
 				 iomap_flags | IOMAP_F_NEW, seq);

-- 
2.51.0

