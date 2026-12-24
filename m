From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 10:03:53 +0900
Subject: [PATCH 2/7] ext4: exclude whole clusters from allocation in fast
 commit replay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ext4-fc-replay-blocks-v1-2-d7d9c0b6c54f@samsung.com>
References: <20261224-ext4-fc-replay-blocks-v1-0-d7d9c0b6c54f@samsung.com>
In-Reply-To: <20261224-ext4-fc-replay-blocks-v1-0-d7d9c0b6c54f@samsung.com>
To: Theodore Ts'o <tytso@mit.edu>, linux-ext4@vger.kernel.org
Cc: Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, 
 Harshad Shirwadkar <harshadshirwadkar@gmail.com>, 
 Daejun Park <pdaejun@gmail.com>, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074231; l=2317;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=46zb240QCf4iRTwudGedp4h+v8U1MteOgmgqAcrDZqY=;
 b=gO46nNOQ+9m12Eitr2gLeawUMod70Q7wnavDWivwxEFO9PYczYh38ERQCxyebgNX/MxBbvCGk
 e+COSkM3WIWAItWJFocX1u7K7GvSVHNHYBLD1kpzN4nS4LdGrfD3Now
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The replay allocator must not use blocks that the fast commit assigned
to a file. For each free cluster it calls
ext4_fc_replay_check_excluded(), but only with the first block of the
cluster. With bigalloc, an extent that starts later in the cluster is
not found, and the cluster becomes an extent tree block. File data and
the extent tree then share the cluster.

Compare clusters instead of blocks. On an almost full file system, the
replay can now fail with ENOSPC where it used such a cluster before, and
then the mount fails.

Fixes: 8016e29f4362 ("ext4: fast commit recovery path")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/ext4/fast_commit.c | 20 +++++++++++---------
 1 file changed, 11 insertions(+), 9 deletions(-)

diff --git a/fs/ext4/fast_commit.c b/fs/ext4/fast_commit.c
index 9beb423b20..a2049892c5 100644
--- a/fs/ext4/fast_commit.c
+++ b/fs/ext4/fast_commit.c
@@ -2400,22 +2400,24 @@ static int ext4_fc_set_bitmaps_and_counters(struct super_block *sb)
 }
 
 /*
- * Check if block is in excluded regions for block allocation. The simple
- * allocator that runs during replay phase is calls this function to see
- * if it is okay to use a block.
+ * Check if the cluster of a block overlaps a region that is excluded from block
+ * allocation. The simple allocator, which runs during the replay phase, calls
+ * this function to see if it is okay to use a cluster.
  */
 bool ext4_fc_replay_check_excluded(struct super_block *sb, ext4_fsblk_t blk)
 {
+	struct ext4_sb_info *sbi = EXT4_SB(sb);
+	struct ext4_fc_replay_state *state = &sbi->s_fc_replay_state;
+	ext4_fsblk_t cluster = EXT4_B2C(sbi, blk);
+	struct ext4_fc_alloc_region *region;
 	int i;
-	struct ext4_fc_replay_state *state;
 
-	state = &EXT4_SB(sb)->s_fc_replay_state;
 	for (i = 0; i < state->fc_regions_valid; i++) {
-		if (state->fc_regions[i].ino == 0 ||
-			state->fc_regions[i].len == 0)
+		region = &state->fc_regions[i];
+		if (region->ino == 0 || region->len == 0)
 			continue;
-		if (in_range(blk, state->fc_regions[i].pblk,
-					state->fc_regions[i].len))
+		if (cluster >= EXT4_B2C(sbi, region->pblk) &&
+		    cluster <= EXT4_B2C(sbi, region->pblk + region->len - 1))
 			return true;
 	}
 	return false;

-- 
2.43.0

