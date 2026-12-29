From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:50:42 +0200
Subject: [PATCH] ocfs2: validate group descriptors read by the move extents
 ioctl
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-31-v1-1-2b53900cc62e@akamai.com>
X-B4-Tracking: v=1; b=H4sIAKGsM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdY0PdtDSTFDPLxETL1FRzJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAPHh6pdoAAAA
X-Change-ID: 20261228-p-31-ff4d69aa9ee7
To: Mark Fasheh <mark@fasheh.com>, Joel Becker <jlbec@evilplan.org>, 
 Joseph Qi <joseph.qi@linux.alibaba.com>, Heming Zhao <heming.zhao@suse.com>, 
 Tristan Ye <tristan.ye@oracle.com>
Cc: ocfs2-devel@lists.linux.dev, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548641; l=3136;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=Ov848r1CyqJEC6bgRmD6A1Z7az4N9qiSx1GtVvSOHbQ=;
 b=pmR2yFQydQjGBJuDbQGkxWdzqn5J7C4KaGnAsg91SSctciW/JfHxBwjELHqkKaGgqQf6YdYdL
 sdFsFBeZlqTAqqM/Z7Yte0OGWYc7x0rqOqT3zBBHB+25nkJIqFiOQWG
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ocfs2_find_victim_alloc_group(), used by the goal-directed
OCFS2_IOC_MOVE_EXT path, reads each global bitmap group descriptor
with ocfs2_read_blocks_sync(). That bypasses
ocfs2_validate_group_descriptor(), including the bitmap size check in
ocfs2_validate_gd_parent().

The descriptor's bg_bits then bounds the bitmap walk in
ocfs2_probe_alloc_group() and the bit updates and
ocfs2_find_max_contig_free_bits() walk in
ocfs2_block_group_set_bits(). A crafted descriptor claiming more bits
than fit in its block makes them read and write past the end of the
descriptor block.

Read the descriptors with ocfs2_read_group_descriptor() against the
allocator inode, like the other users of the cluster bitmap.

Found with an AI-assisted code review.

Fixes: 1c06b9126130 ("Ocfs2/move_extents: find the victim alloc group, where the given #blk fits.")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
A reproducer is available to the maintainers on request.
Tested on a KASAN kernel in QEMU with the crafted image (local mount, no cluster stack); not tested on real hardware.
---
 fs/ocfs2/move_extents.c | 16 +++++++++++++++-
 1 file changed, 15 insertions(+), 1 deletion(-)

diff --git a/fs/ocfs2/move_extents.c b/fs/ocfs2/move_extents.c
index 93b45531bf7d..62d9e592d786 100644
--- a/fs/ocfs2/move_extents.c
+++ b/fs/ocfs2/move_extents.c
@@ -375,6 +375,7 @@ static int ocfs2_find_victim_alloc_group(struct inode *inode,
 	char namebuf[40];
 
 	struct ocfs2_super *osb = OCFS2_SB(inode->i_sb);
+	struct inode *alloc_inode = NULL;
 	struct buffer_head *ac_bh = NULL, *gd_bh = NULL;
 	struct ocfs2_chain_list *cl;
 	struct ocfs2_chain_rec *rec;
@@ -395,6 +396,12 @@ static int ocfs2_find_victim_alloc_group(struct inode *inode,
 		goto out;
 	}
 
+	alloc_inode = ocfs2_get_system_file_inode(osb, type, slot);
+	if (!alloc_inode) {
+		ret = -EIO;
+		goto out;
+	}
+
 	ac_dinode = (struct ocfs2_dinode *)ac_bh->b_data;
 	cl = &(ac_dinode->id2.i_chain);
 	rec = &(cl->cl_recs[0]);
@@ -431,7 +438,13 @@ static int ocfs2_find_victim_alloc_group(struct inode *inode,
 				gd_bh = NULL;
 			}
 
-			ret = ocfs2_read_blocks_sync(osb, blkno, 1, &gd_bh);
+			/*
+			 * The descriptor's bg_bits bounds the bitmap probe and
+			 * the bit updates done by the caller, so it must go
+			 * through the group descriptor validator.
+			 */
+			ret = ocfs2_read_group_descriptor(alloc_inode, ac_dinode,
+							  blkno, &gd_bh);
 			if (ret) {
 				mlog_errno(ret);
 				goto out;
@@ -458,6 +471,7 @@ static int ocfs2_find_victim_alloc_group(struct inode *inode,
 	ret = -EINVAL;
 out:
 	brelse(ac_bh);
+	iput(alloc_inode);
 
 	/*
 	 * caller has to release the gd_bh properly.

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-31-ff4d69aa9ee7

Best regards,
--  
Shahak Morag <smorag@akamai.com>

