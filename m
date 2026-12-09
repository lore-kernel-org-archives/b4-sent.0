From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Wed, 09 Dec 2026 19:39:47 +0100
Subject: [PATCH v6 2/2] btrfs: let COW direct writes start on a compressed
 extent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-btrfs-cow-dio-extent-split-v6-2-8204ecc8509a@proton.me>
References: <20261209-btrfs-cow-dio-extent-split-v6-0-8204ecc8509a@proton.me>
In-Reply-To: <20261209-btrfs-cow-dio-extent-split-v6-0-8204ecc8509a@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1982;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=m//e1ykrm8roi9AuXmWhx89dJUx/dgpqVeJPMegKBb8=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzJBUVsi78tForumB2h8krwteZcWQ9Jy1jOonlu36bdi
 TRgbNTtKGVhEONikBVTZOn4fyPEJ+Tbp2VxWn0wc1iZQIYwcHEKwESsyxn+2TREf7jLrm/zOGKd
 gn3U9CTPdJbos9lLHjl9/Rh7pqHEg+GfXVtKFLdtMotCspD/stxtR4qMf6UGpuxMiTjVMdNyZQ8
 DAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btrfs_dio_iomap_begin() falls back to buffered IO when the range starts
on a compressed extent, because a read has to decompress the whole
extent. A COW write does not read the old extent. It gets a new one, and
the compressed extent is split as for a buffered write. A direct write
that starts on an uncompressed extent already goes on across
the compressed extents after it, so only the extent where the write
starts decides whether it falls back.

Fall back on a compressed extent only for reads and for writes without
a data space reservation, which have to be NOCOW and cannot write into
a compressed extent.

Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/direct-io.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/fs/btrfs/direct-io.c b/fs/btrfs/direct-io.c
index fa5b84cac78..14fefb08a55 100644
--- a/fs/btrfs/direct-io.c
+++ b/fs/btrfs/direct-io.c
@@ -553,13 +553,17 @@ static int btrfs_dio_iomap_begin(struct inode *inode, loff_t start,
 	 *
 	 * For COMPRESSED we _have_ to read the entire extent in so we can
 	 * decompress it, so there will be buffering required no matter what we
-	 * do, so go ahead and fallback to buffered.
+	 * do, so go ahead and fallback to buffered. A write with data space
+	 * reserved does not read the extent: it can not be NOCOW, so it gets
+	 * a new extent, and only a write without the reservation falls back.
 	 *
 	 * We return -ENOTBLK because that's what makes DIO go ahead and go back
 	 * to buffered IO.  Don't blame me, this is the price we pay for using
 	 * the generic code.
 	 */
-	if (btrfs_extent_map_is_compressed(em) || em->disk_bytenr == EXTENT_MAP_INLINE) {
+	if (em->disk_bytenr == EXTENT_MAP_INLINE ||
+	    (btrfs_extent_map_is_compressed(em) &&
+	     !(write && dio_data->data_space_reserved))) {
 		btrfs_free_extent_map(em);
 		/*
 		 * If we are in a NOWAIT context, return -EAGAIN in order to

-- 
2.56.1

