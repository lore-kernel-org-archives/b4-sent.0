From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Wed, 09 Dec 2026 19:39:46 +0100
Subject: [PATCH v6 1/2] btrfs: do not split COW direct writes at old extent
 boundaries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-btrfs-cow-dio-extent-split-v6-1-8204ecc8509a@proton.me>
References: <20261209-btrfs-cow-dio-extent-split-v6-0-8204ecc8509a@proton.me>
In-Reply-To: <20261209-btrfs-cow-dio-extent-split-v6-0-8204ecc8509a@proton.me>
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=6128;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=UKK06xTLFfAmjvArATbOz82A80OYkiS02JEoT7Wir1c=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzJBUXn1syJ9fio9fk3k1jcymV5s+IWMtZ1a8nt89g94
 WdznkBoRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACaiacDwPzX95KWjc7m5Pjdk
 hKSULbmkz/u/qmDzzv2XYyybtjo+jGf4p37rjozYrGsH/6nls7Ry21zdY+Malbxwh2jT77CZW+t
 M2AA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btrfs_dio_iomap_begin() caps every mapping at the end of the extent map
that contains its start. Reads and NOCOW writes need this, but COW
writes allocate a new extent for the whole mapped length. A sequential
direct IO rewrite of a fragmented file therefore allocates one small
extent per old extent, and pays for an extent reservation, an ordered
extent and a bio each time.

Commit f85781fb505e ("btrfs: switch to iomap for direct IO") introduced
this limit. Checksummed files avoided it from 6.15 to 7.2 because
of commit 968f19c5b1b7 ("btrfs: always fallback to buffered write
if the inode requires checksum"), and hit it again in 7.3 because
of commit e9b7b9d9e78e ("btrfs: use IOMAP_DIO_BOUNCE flag instead
of falling back to buffered IO").

Allow COW writes to extend their mapping across later extent maps,
stopping at a preallocated extent or at fs_info->max_extent_size. Look
for preallocated extents only when the inode has BTRFS_INODE_PREALLOC,
as should_nocow() does for buffered writes, and look at each extent map
once per write. Compressed extents after the start do not stop
the mapping, since the write replaces whole blocks and never reads them.
Keep the single-extent limit for reads, NOCOW writes, and writes without
a data space reservation (NOWAIT or no space left).

Using 1 MiB direct writes to rewrite a 256 MiB file fragmented into
65536 extents allocates 256 data extents instead of 65536, and leaves
256 file extent items instead of 65536.

Fixes: f85781fb505e ("btrfs: switch to iomap for direct IO")
Cc: stable@vger.kernel.org # 7.3+
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/btrfs/direct-io.c | 80 +++++++++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 79 insertions(+), 1 deletion(-)

diff --git a/fs/btrfs/direct-io.c b/fs/btrfs/direct-io.c
index ca0311e352a..fa5b84cac78 100644
--- a/fs/btrfs/direct-io.c
+++ b/fs/btrfs/direct-io.c
@@ -19,6 +19,8 @@ struct btrfs_dio_data {
 	struct extent_changeset *data_reserved;
 	struct btrfs_ordered_extent *ordered;
 	u64 data_space_consumed;
+	/* No preallocated extent below this offset, checked in this write. */
+	u64 cow_checked_end;
 	bool data_space_reserved;
 	bool nocow_done;
 	bool updated_isize;
@@ -371,6 +373,66 @@ static int btrfs_get_blocks_direct_write(struct extent_map **map,
 	return ret;
 }
 
+/*
+ * Return how much of the range [@start, @start + @len) a COW direct write can
+ * map in one go, given the extent map @em that contains @start.
+ *
+ * A COW write allocates a new extent for the whole mapping, so it does not
+ * have to end where the extent map at @start ends. Ending there makes the new
+ * extents copy the boundaries of the old ones: a sequential rewrite of a file
+ * that was fragmented by small random writes allocates one small extent per
+ * old extent and stays as fragmented as it was.
+ */
+static u64 btrfs_dio_cow_write_len(struct btrfs_inode *inode,
+				   const struct extent_map *em, u64 start,
+				   u64 len, u64 *checked_end)
+{
+	u64 cur = btrfs_extent_map_end(em);
+	u64 end;
+
+	/* Map no more than the largest extent a buffered write allocates. */
+	end = min(start + len,
+		  max(cur, start + inode->root->fs_info->max_extent_size));
+	/*
+	 * Only an inode with the flag has preallocated extents that a write
+	 * fills without COW, as should_nocow() decides for buffered writes.
+	 * fallocate() can not set it during the write, which holds the inode
+	 * lock.
+	 */
+	if (!(inode->flags & BTRFS_INODE_PREALLOC))
+		return end - start;
+	/*
+	 * After a short allocation the next mapping of the same write starts
+	 * inside the range already walked. The inode lock keeps preallocated
+	 * extents out of it, so walk only the part not walked yet.
+	 */
+	cur = max(cur, *checked_end);
+
+	while (cur < end) {
+		struct extent_map *next;
+		bool stop;
+
+		next = btrfs_get_extent(inode, NULL, cur, end - cur);
+		/* The next mapping will look up the extent map again. */
+		if (IS_ERR(next))
+			break;
+		/*
+		 * A preallocated extent may be written without COW, which needs
+		 * a mapping of its own.
+		 */
+		stop = next->flags & EXTENT_FLAG_PREALLOC;
+		if (!stop)
+			cur = btrfs_extent_map_end(next);
+		btrfs_free_extent_map(next);
+		if (stop)
+			break;
+		cond_resched();
+	}
+	*checked_end = max(*checked_end, cur);
+
+	return min(cur, end) - start;
+}
+
 static int btrfs_dio_iomap_begin(struct inode *inode, loff_t start,
 		loff_t length, unsigned int flags, struct iomap *iomap,
 		struct iomap *srcmap)
@@ -385,6 +447,7 @@ static int btrfs_dio_iomap_begin(struct inode *inode, loff_t start,
 	int ret = 0;
 	u64 len = length;
 	const u64 data_alloc_len = length;
+	u64 checked_end;
 	u32 unlock_bits = EXTENT_LOCKED;
 
 	/*
@@ -443,7 +506,9 @@ static int btrfs_dio_iomap_begin(struct inode *inode, loff_t start,
 		}
 	}
 
+	checked_end = dio_data->cow_checked_end;
 	memset(dio_data, 0, sizeof(*dio_data));
+	dio_data->cow_checked_end = checked_end;
 
 	/*
 	 * We always try to allocate data space and must do it before locking
@@ -512,7 +577,20 @@ static int btrfs_dio_iomap_begin(struct inode *inode, loff_t start,
 		goto unlock_err;
 	}
 
-	len = min(len, em->len - (start - em->start));
+	/*
+	 * Reads and NOCOW writes (into a preallocated extent or an extent of a
+	 * NODATACOW inode) use the existing extent and must stay within it. A
+	 * COW write gets a new extent and can go past it. It needs the data
+	 * space reserved above: without it (a NOWAIT write, or no space left)
+	 * only a NOCOW write can succeed, see btrfs_get_blocks_direct_write().
+	 */
+	if (dio_data->data_space_reserved &&
+	    !(em->flags & EXTENT_FLAG_PREALLOC) &&
+	    !(BTRFS_I(inode)->flags & BTRFS_INODE_NODATACOW))
+		len = btrfs_dio_cow_write_len(BTRFS_I(inode), em, start, len,
+					      &dio_data->cow_checked_end);
+	else
+		len = min(len, em->len - (start - em->start));
 
 	/*
 	 * If we have a NOWAIT request and the range contains multiple extents

-- 
2.56.1

