From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 01:25:39 +0100
Subject: [PATCH v6 10/11] ntfs: check that a one-cluster extent covers its
 attribute
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v6-10-3390e58438d8@proton.me>
References: <20261222-b4-ntfs-compress-fix-v6-0-3390e58438d8@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v6-0-3390e58438d8@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3725;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=LV+UFZeUM33ujW8nzX2zJq8pzKOV+ZzQiD8G+nbMcX0=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNw9XVx+N/2KlxX4l1P9hjdFSObWPjo/4OLbs2IZN/z
 75vZv/RUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgIm4GDAyTElOf5759MP0+42q
 8z0mSklHTH6/xOjf1cUlzAtDttRZfWT4Z3hJtE55nf3Nk+aiv//vedpl0h3MKBn3oV0k4Y5vbvB
 HZgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_mapping_pairs_decompress() compares highest_vcn with the allocated
size to see whether more extents follow. It skips this when highest_vcn
is zero, and ntfs_attr_map_whole_runlist() skips its own check too. But
zero is also the highest_vcn of an extent of one cluster.

When the mapping pairs of a damaged attribute end after one cluster,
its runlist therefore looks complete, however large the allocated size
is. Code that trusts the allocated size then works past the end
of the runlist. A compressed write replaces a whole block
of 16 clusters, which leaves a run of negative length.

Treat a highest_vcn of zero like any other when the extent has one
cluster. If zero stands for a longer extent, require that the extent
covers the allocated size. Writing to such a file now fails with -EIO.

Fixes: 1e9ea7e04472 ("Revert "fs: Remove NTFS classic"")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c  |  2 +-
 fs/ntfs/runlist.c | 35 ++++++++++++++++++-----------------
 2 files changed, 19 insertions(+), 18 deletions(-)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index c7c23bbe531..362d0d32b4d 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -3540,7 +3540,7 @@ int ntfs_attr_map_whole_runlist(struct ntfs_inode *ni)
 		ntfs_error(sb, "Couldn't find attribute for runlist mapping");
 		goto err_out;
 	}
-	if (not_mapped && highest_vcn && highest_vcn != last_vcn - 1) {
+	if (not_mapped && highest_vcn != last_vcn - 1) {
 		err = -EIO;
 		ntfs_error(sb,
 			"Failed to load full runlist: inode: %llu highest_vcn: 0x%llx last_vcn: 0x%llx",
diff --git a/fs/ntfs/runlist.c b/fs/ntfs/runlist.c
index 2815989a7cf..77650c2af51 100644
--- a/fs/ntfs/runlist.c
+++ b/fs/ntfs/runlist.c
@@ -1034,30 +1034,31 @@ struct runlist_element *ntfs_mapping_pairs_decompress(const struct ntfs_volume *
 				vol->cluster_size - 1) >>
 				vol->cluster_size_bits) - 1;
 		/*
-		 * A highest_vcn of zero means this is a single extent
-		 * attribute so simply terminate the runlist with LCN_ENOENT).
+		 * A highest_vcn of zero is right for an extent of one cluster.
+		 * With any other length it is not set: then this has to be the
+		 * only extent.
 		 */
-		if (deltaxcn) {
+		if (!deltaxcn && vcn != 1) {
+			if (unlikely(vcn - 1 != max_cluster))
+				goto mpa_err;
+		} else if (deltaxcn < max_cluster) {
 			/*
 			 * If there is a difference between the highest_vcn and
 			 * the highest cluster, the runlist is either corrupt
 			 * or, more likely, there are more extents following
 			 * this one.
 			 */
-			if (deltaxcn < max_cluster) {
-				ntfs_debug("More extents to follow; deltaxcn = 0x%llx, max_cluster = 0x%llx",
-						deltaxcn, max_cluster);
-				rl[rlpos].vcn = vcn;
-				vcn += rl[rlpos].length = max_cluster -
-						deltaxcn;
-				rl[rlpos].lcn = LCN_RL_NOT_MAPPED;
-				rlpos++;
-			} else if (unlikely(deltaxcn > max_cluster)) {
-				ntfs_error(vol->sb,
-					   "Corrupt attribute. deltaxcn = 0x%llx, max_cluster = 0x%llx",
-					   deltaxcn, max_cluster);
-				goto mpa_err;
-			}
+			ntfs_debug("More extents to follow; deltaxcn = 0x%llx, max_cluster = 0x%llx",
+					deltaxcn, max_cluster);
+			rl[rlpos].vcn = vcn;
+			vcn += rl[rlpos].length = max_cluster - deltaxcn;
+			rl[rlpos].lcn = LCN_RL_NOT_MAPPED;
+			rlpos++;
+		} else if (unlikely(deltaxcn > max_cluster)) {
+			ntfs_error(vol->sb,
+				   "Corrupt attribute. deltaxcn = 0x%llx, max_cluster = 0x%llx",
+				   deltaxcn, max_cluster);
+			goto mpa_err;
 		}
 		rl[rlpos].lcn = LCN_ENOENT;
 	} else /* Not the base extent. There may be more extents to follow. */

-- 
2.56.1

