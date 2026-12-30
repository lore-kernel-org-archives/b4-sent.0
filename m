From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 16:47:37 +0200
Subject: [PATCH v2] ocfs2: validate group descriptors read by the move
 extents ioctl
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-31-v2-1-3ec8c77be9c7@akamai.com>
X-B4-Tracking: v=1; b=H4sIAIgZNWsC/zWNyw6CMBBFf4XM2pp2ULSs/A/DopSpjAZKWiQa0
 n+XR1ye5NxzZ4gUmCKU2QyBJo7s+wXwkIFtTf8gwc3CgBILhXgVg8iVcO7UFNoYTXSBRR0COf5
 smXu1c3zXT7Ljul2NluPow3f7mdTq/ZN6T05KKIH1OddSWlsg3czLdIaP1ndQpZR+cWi7GKsAA
 AA=
X-Change-ID: 20261228-p-31-ff4d69aa9ee7
To: Mark Fasheh <mark@fasheh.com>, Joel Becker <jlbec@evilplan.org>, 
 Joseph Qi <joseph.qi@linux.alibaba.com>, Heming Zhao <heming.zhao@suse.com>, 
 Tristan Ye <tristan.ye@oracle.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: ocfs2-devel@lists.linux.dev, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798642056; l=7333;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=RBZjFVrUsy+t/UrggrbgU/A9MxKWm8AmKU+m/gXIaN8=;
 b=FwDouGWgTAvLesYJ5cII5r/C2f/HPr/jO5xGv/tX0/DcOJM/klMPYkvILqwqZJ4bV7tutKDnC
 xhkCJBx+Z65CaZC4QE//vj+q1TVDFiEKH0ueU7EHvSPzBke+EpofHJQ
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ocfs2_find_victim_alloc_group(), used by the goal-directed
OCFS2_IOC_MOVE_EXT path, reads each global bitmap group descriptor
with ocfs2_read_blocks_sync(). That bypasses
ocfs2_validate_group_descriptor() and the bitmap size check in
ocfs2_validate_gd_parent().

The descriptor's bg_bits then bounds the bitmap walk in
ocfs2_probe_alloc_group() and the bit updates and
ocfs2_find_max_contig_free_bits() walk in
ocfs2_block_group_set_bits(). A crafted descriptor claiming more bits
than fit in its block makes them read and write past the end of the
descriptor block.

Read the descriptors with ocfs2_read_group_descriptor(), which validates
them. It uses the metadata cache of the global bitmap inode, so the
cluster lock on that inode must be held. ocfs2_move_extent() already
holds it. Take it in ocfs2_validate_and_adjust_move_goal() as well, and
use the dinode that comes with the lock instead of reading it from disk
again.

Found with an AI-assisted code review. The fix and this message were
written with AI assistance.

Fixes: 1c06b9126130 ("Ocfs2/move_extents: find the victim alloc group, where the given #blk fits.")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Tested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM) with local
mounts only, not in a cluster. The crafted image gives KASAN reports
without the patch and is rejected with it. On a healthy 512 MB volume,
with and without metaecc, 40 goal-directed moves, all to goals beyond
the first cluster group, give the same result as without the patch (35
succeed, 5 fail with ENOSPC) and fsck.ocfs2 finds no errors.
A reproducer is available to the maintainers on request.

Please do not apply v1. The goal check now also reads the group
descriptors one by one with the global bitmap locked, as
ocfs2_move_extent() already did. As I can only test local mounts, a look
from someone with a cluster would help.

Changes in v2:
- take the cluster lock on the global bitmap for the goal check, because
  ocfs2_read_group_descriptor() uses its metadata cache (Sashiko)
- use the dinode that comes with the lock instead of reading it again
- Link to v1: https://patch.msgid.link/20261229-p-31-v1-1-2b53900cc62e@akamai.com
---
 fs/ocfs2/move_extents.c | 77 +++++++++++++++++++++++++++----------------------
 1 file changed, 42 insertions(+), 35 deletions(-)

diff --git a/fs/ocfs2/move_extents.c b/fs/ocfs2/move_extents.c
index 93b45531bf7d..e7fbd87d6968 100644
--- a/fs/ocfs2/move_extents.c
+++ b/fs/ocfs2/move_extents.c
@@ -362,46 +362,31 @@ static int ocfs2_defrag_extent(struct ocfs2_move_extents_context *context,
 }
 
 /*
- * find the victim alloc group, where #blkno fits.
+ * Find the global bitmap group that #vict_blkno fits in. The caller holds the
+ * cluster lock on gb_inode, and gb_bh is the dinode it got with that lock.
  */
-static int ocfs2_find_victim_alloc_group(struct inode *inode,
+static int ocfs2_find_victim_alloc_group(struct inode *gb_inode,
+					 struct buffer_head *gb_bh,
 					 u64 vict_blkno,
-					 int type, int slot,
 					 int *vict_bit,
 					 struct buffer_head **ret_bh)
 {
-	int ret, i, len, bits_per_unit = 0;
+	int ret, i, bits_per_unit;
 	u64 blkno;
-	char namebuf[40];
 
-	struct ocfs2_super *osb = OCFS2_SB(inode->i_sb);
-	struct buffer_head *ac_bh = NULL, *gd_bh = NULL;
+	struct ocfs2_super *osb = OCFS2_SB(gb_inode->i_sb);
+	struct buffer_head *gd_bh = NULL;
 	struct ocfs2_chain_list *cl;
 	struct ocfs2_chain_rec *rec;
 	struct ocfs2_dinode *ac_dinode;
 	struct ocfs2_group_desc *bg;
 
-	len = ocfs2_sprintf_system_inode_name(namebuf, sizeof(namebuf), type, slot);
-	ret = ocfs2_lookup_ino_from_name(osb->sys_root_inode, namebuf, len, &blkno);
-
-	if (ret) {
-		ret = -ENOENT;
-		goto out;
-	}
-
-	ret = ocfs2_read_blocks_sync(osb, blkno, 1, &ac_bh);
-	if (ret) {
-		mlog_errno(ret);
-		goto out;
-	}
-
-	ac_dinode = (struct ocfs2_dinode *)ac_bh->b_data;
+	ac_dinode = (struct ocfs2_dinode *)gb_bh->b_data;
 	cl = &(ac_dinode->id2.i_chain);
 	rec = &(cl->cl_recs[0]);
 
-	if (type == GLOBAL_BITMAP_SYSTEM_INODE)
-		bits_per_unit = osb->s_clustersize_bits -
-					inode->i_sb->s_blocksize_bits;
+	bits_per_unit = osb->s_clustersize_bits -
+				gb_inode->i_sb->s_blocksize_bits;
 	/*
 	 * 'vict_blkno' was out of the valid range.
 	 */
@@ -431,7 +416,13 @@ static int ocfs2_find_victim_alloc_group(struct inode *inode,
 				gd_bh = NULL;
 			}
 
-			ret = ocfs2_read_blocks_sync(osb, blkno, 1, &gd_bh);
+			/*
+			 * The descriptor's bg_bits bounds the bitmap probe and
+			 * the bit updates done by the caller, so it must go
+			 * through the group descriptor validator.
+			 */
+			ret = ocfs2_read_group_descriptor(gb_inode, ac_dinode,
+							  blkno, &gd_bh);
 			if (ret) {
 				mlog_errno(ret);
 				goto out;
@@ -457,8 +448,6 @@ static int ocfs2_find_victim_alloc_group(struct inode *inode,
 
 	ret = -EINVAL;
 out:
-	brelse(ac_bh);
-
 	/*
 	 * caller has to release the gd_bh properly.
 	 */
@@ -473,7 +462,8 @@ static int ocfs2_validate_and_adjust_move_goal(struct inode *inode,
 {
 	int ret, goal_bit = 0;
 
-	struct buffer_head *gd_bh = NULL;
+	struct inode *gb_inode;
+	struct buffer_head *gb_bh = NULL, *gd_bh = NULL;
 	struct ocfs2_group_desc *bg;
 	struct ocfs2_super *osb = OCFS2_SB(inode->i_sb);
 	int c_to_b = 1 << (osb->s_clustersize_bits -
@@ -484,13 +474,27 @@ static int ocfs2_validate_and_adjust_move_goal(struct inode *inode,
 	 */
 	range->me_goal = ocfs2_block_to_cluster_start(inode->i_sb,
 						      range->me_goal);
+
+	gb_inode = ocfs2_get_system_file_inode(osb, GLOBAL_BITMAP_SYSTEM_INODE,
+					       OCFS2_INVALID_SLOT);
+	if (!gb_inode) {
+		mlog(ML_ERROR, "unable to get global_bitmap inode\n");
+		return -EIO;
+	}
+
+	inode_lock(gb_inode);
+
+	ret = ocfs2_inode_lock(gb_inode, &gb_bh, 0);
+	if (ret) {
+		mlog_errno(ret);
+		goto out_unlock_gb_inode;
+	}
+
 	/*
 	 * validate goal sits within global_bitmap, and return the victim
 	 * group desc
 	 */
-	ret = ocfs2_find_victim_alloc_group(inode, range->me_goal,
-					    GLOBAL_BITMAP_SYSTEM_INODE,
-					    OCFS2_INVALID_SLOT,
+	ret = ocfs2_find_victim_alloc_group(gb_inode, gb_bh, range->me_goal,
 					    &goal_bit, &gd_bh);
 	if (ret)
 		goto out;
@@ -521,6 +525,11 @@ static int ocfs2_validate_and_adjust_move_goal(struct inode *inode,
 
 out:
 	brelse(gd_bh);
+	ocfs2_inode_unlock(gb_inode, 0);
+out_unlock_gb_inode:
+	inode_unlock(gb_inode);
+	brelse(gb_bh);
+	iput(gb_inode);
 
 	return ret;
 }
@@ -655,9 +664,7 @@ static int ocfs2_move_extent(struct ocfs2_move_extents_context *context,
 	}
 
 	new_phys_blkno = ocfs2_clusters_to_blocks(inode->i_sb, *new_phys_cpos);
-	ret = ocfs2_find_victim_alloc_group(inode, new_phys_blkno,
-					    GLOBAL_BITMAP_SYSTEM_INODE,
-					    OCFS2_INVALID_SLOT,
+	ret = ocfs2_find_victim_alloc_group(gb_inode, gb_bh, new_phys_blkno,
 					    &goal_bit, &gd_bh);
 	if (ret) {
 		mlog_errno(ret);

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-31-ff4d69aa9ee7

Best regards,
--  
Shahak Morag <smorag@akamai.com>

