From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 10:03:55 +0900
Subject: [PATCH 4/7] ext4: don't allocate a block twice in fast commit
 replay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ext4-fc-replay-blocks-v1-4-d7d9c0b6c54f@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074231; l=5908;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=gZLwE2gft5B1+mPzksmeBxiZyacsixae5q2ECcYMI2Y=;
 b=mPeRtQ4ctwyCx1HZOJWisAc31z98lnHnV4+jm8tFVFXdlot9Uc1llNf8XUmcmIWmWtbS2sXXX
 ntVG86rXQHdDYiXzfrEHeprsY2zaI9iL9NfuLjsM3ZNJahieMfuE+iK
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The replay allocator marks a block as used only in the block bitmap, and
the replay can clear that bit again while the block is in use:

- A split during a DEL_RANGE tag can use a block of the range, and
  ext4_ext_remove_space() then frees the whole range.

- With bigalloc, two ADD_RANGE tags can move blocks out of one cluster.
  The second tag frees the cluster again after a split used it.

The next allocation can then return the same block, and two extent tree
blocks overwrite each other.

Exclude each returned block until the replay frees it as metadata.
Blocks freed from an EA inode stay excluded, because a worker frees them
and the region list has no lock. Keep the regions of the tags, because a
second replay after a crash can need them. The second replay still does
not know which blocks the first one allocated. Use GFP_NOFS, because the
allocator runs with i_data_sem held.

Fixes: 8016e29f4362 ("ext4: fast commit recovery path")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/ext4/ext4.h         |  2 ++
 fs/ext4/fast_commit.c  | 23 ++++++++++++++++++++++-
 fs/ext4/fast_commit.h  | 10 +++++-----
 fs/ext4/mballoc-test.c |  1 +
 fs/ext4/mballoc.c      | 10 +++++++++-
 5 files changed, 39 insertions(+), 7 deletions(-)

diff --git a/fs/ext4/ext4.h b/fs/ext4/ext4.h
index dc2c181337..827635c154 100644
--- a/fs/ext4/ext4.h
+++ b/fs/ext4/ext4.h
@@ -3157,6 +3157,8 @@ void ext4_fc_track_inode(handle_t *handle, struct inode *inode);
 void ext4_fc_mark_ineligible(struct super_block *sb, int reason, handle_t *handle);
 void ext4_fc_del(struct inode *inode);
 bool ext4_fc_replay_check_excluded(struct super_block *sb, ext4_fsblk_t block);
+void ext4_fc_replay_forget_alloc(struct super_block *sb, ext4_fsblk_t block,
+				 unsigned long count);
 void ext4_fc_replay_cleanup(struct super_block *sb);
 int ext4_fc_commit(journal_t *journal, tid_t commit_tid);
 int __init ext4_fc_init_dentry_cache(void);
diff --git a/fs/ext4/fast_commit.c b/fs/ext4/fast_commit.c
index 14de6744c1..867bbe10ff 100644
--- a/fs/ext4/fast_commit.c
+++ b/fs/ext4/fast_commit.c
@@ -2131,7 +2131,7 @@ int ext4_fc_record_regions(struct super_block *sb, int ino,
 				      sizeof(struct ext4_fc_alloc_region) *
 				      (state->fc_regions_size +
 				       EXT4_FC_REPLAY_REALLOC_INCREMENT),
-				      GFP_KERNEL);
+				      GFP_NOFS);
 		if (!fc_regions)
 			return -ENOMEM;
 		state->fc_regions_size +=
@@ -2438,6 +2438,27 @@ bool ext4_fc_replay_check_excluded(struct super_block *sb, ext4_fsblk_t blk)
 	return false;
 }
 
+/*
+ * Let the simple allocator return blocks again that it allocated and that the
+ * replay then freed as metadata. Keep the regions that tags recorded. Without
+ * them, a second replay after a crash can give a tree block in use to another
+ * file.
+ */
+void ext4_fc_replay_forget_alloc(struct super_block *sb, ext4_fsblk_t block,
+				 unsigned long count)
+{
+	struct ext4_fc_replay_state *state = &EXT4_SB(sb)->s_fc_replay_state;
+	struct ext4_fc_alloc_region *region;
+	int i;
+
+	for (i = 0; i < state->fc_regions_valid; i++) {
+		region = &state->fc_regions[i];
+		if (region->lblk == EXT_MAX_BLOCKS &&
+		    in_range(region->pblk, block, count))
+			region->len = 0;
+	}
+}
+
 /* Cleanup function called after replay */
 void ext4_fc_replay_cleanup(struct super_block *sb)
 {
diff --git a/fs/ext4/fast_commit.h b/fs/ext4/fast_commit.h
index 2f77a37fb1..e7e8ff3a6c 100644
--- a/fs/ext4/fast_commit.h
+++ b/fs/ext4/fast_commit.h
@@ -130,11 +130,11 @@ struct ext4_fc_stats {
 #define EXT4_FC_REPLAY_REALLOC_INCREMENT	4
 
 /*
- * Physical block regions added to different inodes due to fast commit
- * recovery. These are set during the SCAN phase. During the replay phase,
- * our allocator excludes these from its allocation. This ensures that
- * we don't accidentally allocating a block that is going to be used by
- * another inode.
+ * Physical block regions that the replay allocator must not return, because
+ * an inode uses them or is going to use them. The SCAN phase records the
+ * regions of the ADD_RANGE tags. The replay phase adds the old blocks of an
+ * inode when it replays an INODE tag, and each block that the allocator
+ * returns. The regions of the allocator have the lblk EXT_MAX_BLOCKS.
  */
 struct ext4_fc_alloc_region {
 	ext4_lblk_t lblk;
diff --git a/fs/ext4/mballoc-test.c b/fs/ext4/mballoc-test.c
index ecdbc692d8..3ea08e2f7a 100644
--- a/fs/ext4/mballoc-test.c
+++ b/fs/ext4/mballoc-test.c
@@ -204,6 +204,7 @@ static void mbt_ext4_free_super_block(struct super_block *sb)
 	struct ext4_sb_info *sbi = EXT4_SB(sb);
 
 	kfree(sbi->s_blockgroup_lock);
+	kfree(sbi->s_fc_replay_state.fc_regions);
 	deactivate_super(sb);
 	kfree(fsb);
 }
diff --git a/fs/ext4/mballoc.c b/fs/ext4/mballoc.c
index 322b4d42f1..3d825173d4 100644
--- a/fs/ext4/mballoc.c
+++ b/fs/ext4/mballoc.c
@@ -6220,10 +6220,14 @@ ext4_mb_new_blocks_simple(struct ext4_allocation_request *ar, int *errp)
 	}
 
 	block = ext4_group_first_block_no(sb, group) + EXT4_C2B(sbi, i);
+	/* Replay can clear this bit again. Keep the cluster excluded. */
+	*errp = ext4_fc_record_regions(sb, ar->inode->i_ino, EXT_MAX_BLOCKS,
+				       block, 1, 1);
+	if (*errp)
+		return 0;
 	ext4_mb_mark_bb(sb, block, 1, true);
 	ar->len = 1;
 
-	*errp = 0;
 	return block;
 }
 
@@ -6759,6 +6763,10 @@ void ext4_free_blocks(handle_t *handle, struct inode *inode,
 	}
 
 	if (sbi->s_mount_state & EXT4_FC_REPLAY) {
+		/* A worker frees EA inodes. The region list has no lock. */
+		if ((flags & EXT4_FREE_BLOCKS_METADATA) &&
+		    !ext4_test_inode_flag(inode, EXT4_INODE_EA_INODE))
+			ext4_fc_replay_forget_alloc(sb, block, count);
 		ext4_mb_mark_bb(sb, block, count, false);
 		return;
 	}

-- 
2.43.0

