From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Sat, 05 Dec 2026 10:58:15 +0100
Subject: [PATCH v2] btrfs: do not split COW direct writes at old extent
 boundaries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-btrfs-cow-dio-extent-split-v2-1-03c41b39af5b@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43OQQ7CIBQE0KsY1n4FYtrElfcwXfDht2AUGsBa0
 /TuQnsBlzOZvMzCEkVHiV0PC4s0ueSCL0EeD0xb5QcCZ0pmkstGSH4BzLFPoMMHjAtAcyafIY1
 Pl0E1PTcKBUdjWAHGSL2bN/ze7Tm98UE6V7EuUCUCjMprW6vdHuy5DxF8sevGupRD/G4PJ1Gtv
 85MAgS0hmNLEiXq5jbGkIM/vYh167r+AGRKjLT6AAAA
X-Change-ID: 20261204-btrfs-cow-dio-extent-split-a6f0dab10bdd
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=7167;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=VN28vOKNb83vm4Adx7N+wnam2NBm/wQeLpbd+srF3fQ=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzhB2aC91TU35oXViSXMuybOUv7tvasrjV+8zxqerRUT
 r8/cyC7o5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABOxsGBkaBE8dqU6d6uKytml
 n0X6Ig76pu2YqTW9+WjjL+ODxTMXxjP8Uy7+96CAw/fnaQfFtK3Nee9sGme0cqSWeLP5sV9yKY/
 mAAA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btrfs_dio_iomap_begin() ends every mapping at the end of the extent map
that contains its start offset. Reads and NOCOW writes need that limit,
but a COW write allocates a new extent for the whole mapped length. As
a result, a sequential direct IO rewrite of a fragmented file allocates
one small new extent per old extent. The file stays fragmented, and
each old extent requires its own extent reservation, ordered extent,
and bio.

COW writes have been limited this way since commit f85781fb505e
("btrfs: switch to iomap for direct IO"). Previously, the mapping
length was reset to the full request before allocating the new extent.
From 6.15 to 7.2, direct writes to files with data checksums fell back
to buffered IO because of commit 968f19c5b1b7 ("btrfs: always fallback
to buffered write if the inode requires checksum"), so they avoided
this split. Since commit e9b7b9d9e78e ("btrfs: use IOMAP_DIO_BOUNCE
flag instead of falling back to buffered IO") in 7.3, they use direct
IO again and hit the same split.

Allow COW writes to extend their mapping across subsequent extent maps.
Stop at a preallocated extent (which must be filled in place) and at
compressed or inline extents (where direct IO falls back to buffered IO
as before). Also stop after scanning 256 extent maps, so a mapping
shortened by fragmented free space does not force subsequent mappings
to rescan the same extent maps. Keep the old single-extent limit for
reads, NOCOW writes, and writes without a data space reservation
(NOWAIT or no space left).

In a 6 vCPU QEMU guest (3 runs each), a 4 GiB file is fragmented with
20 s of 8 KiB random direct IO and then rewritten with 20 s of 1 MiB
sequential direct writes:

                        before          after
  rewrite MiB/s         73, 84, 82      856, 1002, 1134
  MiB dirtied           4060 to 5117    188 to 284

The test does no buffered IO, so the dirtied pages are btrfs metadata.
For writes to a fresh file, the throughput change is smaller than the
run-to-run variation.

Fixes: f85781fb505e ("btrfs: switch to iomap for direct IO")
Cc: stable@vger.kernel.org # 7.3+
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
The fstests test for this is on fstests@: "btrfs: test that a direct IO
rewrite does not keep old extent boundaries" (btrfs/366).

Tested on btrfs for-next 14c2fa7e3d in QEMU guests, with KASAN, lockdep
and CONFIG_BTRFS_ASSERT. btrfs/366 fails 3 of 3 runs without the patch
and passes 3 of 3 with it. check -g quick, without btrfs/142 and 143
(they hang here), ran 951 tests on each kernel, split over 16 VMs so
that lockdep stays on. btrfs/366 fails only without the patch. Both
kernels fail btrfs/318 and 334 and generic/131, 294, 321, 402, 571,
634, 635, 786 and 787. Neither kernel logs a KASAN, lockdep or
assertion report.

A COW write still stops at a compressed extent and falls back to
buffered IO there. A full-block write does not read the old data, so it
could also extend past a compressed extent. Is that worth a follow-up?
---
Changes in v2:
- Fixes: points at f85781fb505e, which introduced the split, instead of
  e9b7b9d9e78e, which only made checksummed files reach it again (Qu).
- Commit message shortened. No code change.
- Cc: stable stays at 7.3+, where checksummed files regressed. The patch
  uses extent map helpers renamed in 6.16, so backports to earlier
  kernels would need rework.
- Rebased onto for-next 14c2fa7e3d.
- Link to v1: https://patch.msgid.link/20261204-btrfs-cow-dio-extent-split-v1-1-7d0b7e2b2bc6@proton.me
---
 fs/btrfs/direct-io.c | 65 +++++++++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 64 insertions(+), 1 deletion(-)

diff --git a/fs/btrfs/direct-io.c b/fs/btrfs/direct-io.c
index ca0311e352a..44c57d65c6d 100644
--- a/fs/btrfs/direct-io.c
+++ b/fs/btrfs/direct-io.c
@@ -371,6 +371,57 @@ static int btrfs_get_blocks_direct_write(struct extent_map **map,
 	return ret;
 }
 
+/*
+ * Upper limit on the number of extent maps btrfs_dio_cow_write_len() walks.
+ * It bounds the work done for one mapping when the file is fragmented: a
+ * mapping that is cut short by the extent allocation would otherwise make
+ * the next mapping walk the same extent maps again.
+ */
+#define BTRFS_DIO_COW_MAX_EXTENT_MAPS	256
+
+/*
+ * Return how much of the range [@start, @start + @len) a COW direct write can
+ * map in one go, given the extent map @em that contains @start.
+ *
+ * A COW write allocates a new extent for the whole mapping, so it does not
+ * have to end where the extent map at @start ends. Ending there makes the new
+ * extents copy the boundaries of the old ones: a sequential rewrite of a file
+ * that was fragmented by small random writes allocates one small extent per
+ * old extent and stays as fragmented as it was.
+ *
+ * The mapping still ends before a preallocated extent, which the write must
+ * fill instead of allocating new space, and before a compressed or inline
+ * extent, for which btrfs_dio_iomap_begin() falls back to buffered IO.
+ */
+static u64 btrfs_dio_cow_write_len(struct btrfs_inode *inode,
+				   const struct extent_map *em, u64 start,
+				   u64 len)
+{
+	const u64 end = start + len;
+	u64 cur = btrfs_extent_map_end(em);
+	int nr = 0;
+
+	while (cur < end && nr++ < BTRFS_DIO_COW_MAX_EXTENT_MAPS) {
+		struct extent_map *next;
+		bool stop;
+
+		next = btrfs_get_extent(inode, NULL, cur, end - cur);
+		/* The next mapping will look up the extent map again. */
+		if (IS_ERR(next))
+			break;
+		stop = (next->flags & EXTENT_FLAG_PREALLOC) ||
+		       btrfs_extent_map_is_compressed(next) ||
+		       next->disk_bytenr == EXTENT_MAP_INLINE;
+		if (!stop)
+			cur = btrfs_extent_map_end(next);
+		btrfs_free_extent_map(next);
+		if (stop)
+			break;
+	}
+
+	return min(cur, end) - start;
+}
+
 static int btrfs_dio_iomap_begin(struct inode *inode, loff_t start,
 		loff_t length, unsigned int flags, struct iomap *iomap,
 		struct iomap *srcmap)
@@ -512,7 +563,19 @@ static int btrfs_dio_iomap_begin(struct inode *inode, loff_t start,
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
+		len = btrfs_dio_cow_write_len(BTRFS_I(inode), em, start, len);
+	else
+		len = min(len, em->len - (start - em->start));
 
 	/*
 	 * If we have a NOWAIT request and the range contains multiple extents

---
base-commit: 14c2fa7e3ddfa035a7c1521050bd8d94c3d37f05
change-id: 20261204-btrfs-cow-dio-extent-split-a6f0dab10bdd

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

