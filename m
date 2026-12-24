From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 10:03:58 +0900
Subject: [PATCH 7/7] ext4: test the fixes for block handling in fast commit
 replay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ext4-fc-replay-blocks-v1-7-d7d9c0b6c54f@samsung.com>
References: <20261224-ext4-fc-replay-blocks-v1-0-d7d9c0b6c54f@samsung.com>
In-Reply-To: <20261224-ext4-fc-replay-blocks-v1-0-d7d9c0b6c54f@samsung.com>
To: Theodore Ts'o <tytso@mit.edu>, linux-ext4@vger.kernel.org
Cc: Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, 
 Harshad Shirwadkar <harshadshirwadkar@gmail.com>, 
 Daejun Park <pdaejun@gmail.com>, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074231; l=11579;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=0wde5pFBQ85w0c13ZlRTltcp0MhpNEs5qy+aNtptWlM=;
 b=CWUo8uYG0kP57ctvgDT/WBYgA3D0L0wQq2emzO6wVencliKgPKTcyv0345eLibeeFPH2vdF8T
 w9CmVnHtYGOBlLlDVaQDhbQPqjOfoyzM6Uh86H36KT9Y+s9Eu6dBj7E
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The tests of the replay helpers only use ranges that start and end on a
cluster boundary. Add unaligned ranges for ext4_mb_mark_bb(), the replay
case of ext4_free_blocks() and ext4_fc_replay_check_excluded().

Also check that:

- ext4_mb_new_blocks_simple() finds a free cluster before the goal in
  the goal group.
- it returns a block again only after the block was freed as metadata.
  Blocks of an EA inode and blocks that a tag recorded stay excluded.
- a DEL_RANGE tag frees only whole clusters before the extents are
  removed, and is refused if its range is too long.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/ext4/fast_commit-test.c |  74 ++++++++++++++++++++++++++++++++
 fs/ext4/mballoc-test.c     | 103 ++++++++++++++++++++++++++++++++++++++++++++-
 2 files changed, 176 insertions(+), 1 deletion(-)

diff --git a/fs/ext4/fast_commit-test.c b/fs/ext4/fast_commit-test.c
index 07cb9c043c..7bb62a9de5 100644
--- a/fs/ext4/fast_commit-test.c
+++ b/fs/ext4/fast_commit-test.c
@@ -2046,6 +2046,14 @@ static void test_fc_replay_regions_and_scan(struct kunit *test)
 	KUNIT_EXPECT_EQ(test, state->fc_regions_valid, 7);
 	KUNIT_EXPECT_TRUE(test, ext4_fc_replay_check_excluded(sb, 601));
 
+	/* With bigalloc the whole cluster [592, 608) is excluded */
+	KUNIT_EXPECT_FALSE(test, ext4_fc_replay_check_excluded(sb, 592));
+	sbi->s_cluster_bits = 4;
+	KUNIT_EXPECT_TRUE(test, ext4_fc_replay_check_excluded(sb, 592));
+	KUNIT_EXPECT_FALSE(test, ext4_fc_replay_check_excluded(sb, 576));
+	KUNIT_EXPECT_FALSE(test, ext4_fc_replay_check_excluded(sb, 608));
+	sbi->s_cluster_bits = 0;
+
 	/* 2) ext4_fc_record_modified_inode deduplication and krealloc growth */
 	for (i = 0; i < 6; i++) {
 		KUNIT_EXPECT_EQ(test,
@@ -2616,6 +2624,7 @@ static void test_fc_replay_ranges_and_end_to_end(struct kunit *test)
 		struct ext4_fc_add_range add_arg;
 		struct ext4_extent *ex = (struct ext4_extent *)add_arg.fc_ex;
 		u32 crc = 0;
+		int i;
 
 		/* DEL_RANGE: ext4_iget failure returns 0; ext4_map_blocks failure returns -EIO */
 		sbi->s_fc_bh = NULL;
@@ -2645,6 +2654,71 @@ static void test_fc_replay_ranges_and_end_to_end(struct kunit *test)
 				-EIO);
 		ctx->fail_map_blocks = 0;
 
+		/*
+		 * DEL_RANGE with 2 blocks per cluster: only the whole cluster
+		 * in [1, 3] and in [6, 8] is freed before the extents are
+		 * removed.
+		 */
+		sbi->s_cluster_bits = 1;
+		sbi->s_cluster_ratio = 2;
+		for (i = 0; i < 2; i++) {
+			sbi->s_fc_bh = NULL;
+			sbi->s_fc_bytes = 0;
+			ctx->journal.j_fc_off = 0;
+			del_arg.fc_lblk = cpu_to_le32(i ? 6 : 1);
+			del_arg.fc_len = cpu_to_le32(3);
+			KUNIT_ASSERT_TRUE(test,
+					  ext4_fc_add_tlv_test(sb, EXT4_FC_TAG_DEL_RANGE,
+							       sizeof(del_arg),
+							       (u8 *)&del_arg, &crc));
+
+			sbi->s_fc_replay_state.fc_replay_num_tags = 1;
+			ctx->nr_bb_marks = 0;
+			KUNIT_EXPECT_EQ(test,
+					ext4_fc_replay_test(&ctx->journal,
+							    &ctx->fc_bhs[0],
+							    PASS_REPLAY, 0, 10),
+					0);
+			KUNIT_ASSERT_GT(test, ctx->nr_bb_marks, 0U);
+			KUNIT_EXPECT_FALSE(test, ctx->bb_marks[0].state);
+			KUNIT_EXPECT_EQ(test, ctx->bb_marks[0].block, i ? 310 : 302);
+			KUNIT_EXPECT_EQ(test, ctx->bb_marks[0].len, 2);
+		}
+
+		/*
+		 * With 4 blocks per cluster, a range that is too long is
+		 * refused before it is mapped, and a range inside of one
+		 * cluster frees nothing.
+		 */
+		sbi->s_cluster_bits = 2;
+		sbi->s_cluster_ratio = 4;
+		for (i = 0; i < 2; i++) {
+			unsigned int j;
+
+			sbi->s_fc_bh = NULL;
+			sbi->s_fc_bytes = 0;
+			ctx->journal.j_fc_off = 0;
+			del_arg.fc_lblk = cpu_to_le32(i ? 1 : EXT_MAX_BLOCKS);
+			del_arg.fc_len = cpu_to_le32(i ? 2 : 3);
+			KUNIT_ASSERT_TRUE(test,
+					  ext4_fc_add_tlv_test(sb, EXT4_FC_TAG_DEL_RANGE,
+							       sizeof(del_arg),
+							       (u8 *)&del_arg, &crc));
+
+			sbi->s_fc_replay_state.fc_replay_num_tags = 1;
+			ctx->nr_bb_marks = 0;
+			ctx->fail_map_blocks = i ? 0 : -EIO;
+			KUNIT_EXPECT_EQ(test,
+					ext4_fc_replay_test(&ctx->journal,
+							    &ctx->fc_bhs[0],
+							    PASS_REPLAY, 0, 10),
+					i ? 0 : -EFSCORRUPTED);
+			for (j = 0; j < min(ctx->nr_bb_marks, ARRAY_SIZE(ctx->bb_marks)); j++)
+				KUNIT_EXPECT_TRUE(test, ctx->bb_marks[j].state);
+		}
+		sbi->s_cluster_bits = 0;
+		sbi->s_cluster_ratio = 1;
+
 		/* ADD_RANGE on unmapped range [20, 21]: test map_blocks, find_extent, insert_extent failures */
 		sbi->s_fc_bh = NULL;
 		sbi->s_fc_bytes = 0;
diff --git a/fs/ext4/mballoc-test.c b/fs/ext4/mballoc-test.c
index 3ea08e2f7a..21348f1635 100644
--- a/fs/ext4/mballoc-test.c
+++ b/fs/ext4/mballoc-test.c
@@ -522,6 +522,38 @@ static void test_new_blocks_simple(struct kunit *test)
 		"failed to alloc block after goal in goal group, expected %llu found %llu",
 		ar.goal + 1, found);
 
+	/* skip blocks that were allocated before, even if they are free again */
+	sbi->s_mount_state |= EXT4_FC_REPLAY;
+	ext4_free_blocks(NULL, inode, NULL, ar.goal, EXT4_C2B(sbi, 2), 0);
+	sbi->s_mount_state &= ~EXT4_FC_REPLAY;
+	found = ext4_mb_new_blocks_simple_test(&ar, &err);
+	KUNIT_ASSERT_EQ(test, found, ar.goal + EXT4_C2B(sbi, 2));
+
+	/* get the same block again after replay freed it as metadata */
+	sbi->s_mount_state |= EXT4_FC_REPLAY;
+	ext4_free_blocks(NULL, inode, NULL, found, 1, EXT4_FREE_BLOCKS_METADATA);
+	sbi->s_mount_state &= ~EXT4_FC_REPLAY;
+	found = ext4_mb_new_blocks_simple_test(&ar, &err);
+	KUNIT_ASSERT_EQ(test, found, ar.goal + EXT4_C2B(sbi, 2));
+
+	/* skip it if the inode was an EA inode, which a worker frees */
+	ext4_set_inode_flag(inode, EXT4_INODE_EA_INODE);
+	sbi->s_mount_state |= EXT4_FC_REPLAY;
+	ext4_free_blocks(NULL, inode, NULL, found, 1, EXT4_FREE_BLOCKS_METADATA);
+	sbi->s_mount_state &= ~EXT4_FC_REPLAY;
+	ext4_clear_inode_flag(inode, EXT4_INODE_EA_INODE);
+	found = ext4_mb_new_blocks_simple_test(&ar, &err);
+	KUNIT_ASSERT_EQ(test, found, ar.goal + EXT4_C2B(sbi, 3));
+
+	/* skip it if an INODE tag recorded it too */
+	err = ext4_fc_record_regions(sb, inode->i_ino, 0, found, 1, 1);
+	KUNIT_ASSERT_EQ(test, err, 0);
+	sbi->s_mount_state |= EXT4_FC_REPLAY;
+	ext4_free_blocks(NULL, inode, NULL, found, 1, EXT4_FREE_BLOCKS_METADATA);
+	sbi->s_mount_state &= ~EXT4_FC_REPLAY;
+	found = ext4_mb_new_blocks_simple_test(&ar, &err);
+	KUNIT_ASSERT_EQ(test, found, ar.goal + EXT4_C2B(sbi, 4));
+
 	/* get block after goal group */
 	mbt_ctx_mark_used(sb, goal_group, 0, EXT4_CLUSTERS_PER_GROUP(sb));
 	ar.goal = ext4_group_first_block_no(sb, goal_group);
@@ -541,6 +573,14 @@ static void test_new_blocks_simple(struct kunit *test)
 		"failed to alloc block before goal group, expected %llu found %llu",
 		ext4_group_first_block_no(sb, 0 + EXT4_C2B(sbi, 1)), found);
 
+	/* get block before goal in goal group */
+	for (i = 0; i < ext4_get_groups_count(sb); i++)
+		mbt_ctx_mark_used(sb, i, 0, EXT4_CLUSTERS_PER_GROUP(sb));
+	mb_clear_bits_test(mbt_ctx_bitmap(sb, goal_group), 7, 1);
+	ar.goal = ext4_group_first_block_no(sb, goal_group) + EXT4_C2B(sbi, 8);
+	found = ext4_mb_new_blocks_simple_test(&ar, &err);
+	KUNIT_ASSERT_EQ(test, found, ar.goal - EXT4_C2B(sbi, 1));
+
 	/* no block available, fail to allocate block */
 	for (i = 0; i < ext4_get_groups_count(sb); i++)
 		mbt_ctx_mark_used(sb, i, 0, EXT4_CLUSTERS_PER_GROUP(sb));
@@ -2437,7 +2477,8 @@ static void test_mb_mark_context_and_mark_bb(struct kunit *test)
 	struct ext4_group_desc *gdp1, *gdp2;
 	ext4_grpblk_t max = EXT4_CLUSTERS_PER_GROUP(sb);
 	ext4_grpblk_t changed = 0;
-	ext4_fsblk_t boundary_blk;
+	ext4_group_t last = ext4_get_groups_count(sb) - 1;
+	ext4_fsblk_t boundary_blk, blk;
 	__u32 free_before;
 	int ret;
 
@@ -2488,6 +2529,42 @@ static void test_mb_mark_context_and_mark_bb(struct kunit *test)
 	ext4_mb_mark_bb(sb, boundary_blk, EXT4_C2B(sbi, 5), false);
 	KUNIT_EXPECT_EQ(test, mb_test_bit_test(max - 2, mbt_ctx_bitmap(sb, 1)), 0);
 	KUNIT_EXPECT_EQ(test, mb_test_bit_test(0, mbt_ctx_bitmap(sb, 2)), 0);
+
+	/*
+	 * 5. A range that starts at the last block of a cluster: 2 blocks are
+	 * in 2 clusters.
+	 */
+	blk = ext4_group_first_block_no(sb, 1) + EXT4_C2B(sbi, 31) - 1;
+	ext4_mb_mark_bb(sb, blk, 2, true);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(29, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_NE(test, mb_test_bit_test(30, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_NE(test, mb_test_bit_test(31, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(32, mbt_ctx_bitmap(sb, 1)), 0);
+
+	ext4_mb_mark_bb(sb, blk, 2, false);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(30, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(31, mbt_ctx_bitmap(sb, 1)), 0);
+
+	/*
+	 * 6. The same at the end of group 1: a length of one cluster ends in
+	 * the first cluster of group 2.
+	 */
+	blk = ext4_group_first_block_no(sb, 2) - 1;
+	ext4_mb_mark_bb(sb, blk, EXT4_C2B(sbi, 1), true);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(max - 2, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_NE(test, mb_test_bit_test(max - 1, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_NE(test, mb_test_bit_test(0, mbt_ctx_bitmap(sb, 2)), 0);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(1, mbt_ctx_bitmap(sb, 2)), 0);
+
+	ext4_mb_mark_bb(sb, blk, EXT4_C2B(sbi, 1), false);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(max - 1, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(0, mbt_ctx_bitmap(sb, 2)), 0);
+
+	/* 7. An unaligned range up to the last block of the file system. */
+	blk = ext4_blocks_count(sbi->s_es) - EXT4_C2B(sbi, 1) - 1;
+	ext4_mb_mark_bb(sb, blk, EXT4_C2B(sbi, 1) + 1, true);
+	KUNIT_EXPECT_NE(test, mb_test_bit_test(max - 2, mbt_ctx_bitmap(sb, last)), 0);
+	KUNIT_EXPECT_NE(test, mb_test_bit_test(max - 1, mbt_ctx_bitmap(sb, last)), 0);
 }
 
 static void test_ext4_free_blocks_flags_and_cross_group(struct kunit *test)
@@ -2563,6 +2640,30 @@ static void test_ext4_free_blocks_flags_and_cross_group(struct kunit *test)
 	KUNIT_EXPECT_EQ(test, mb_test_bit_test(max - 1, mbt_ctx_bitmap(sb, 1)), 0);
 	KUNIT_EXPECT_EQ(test, mb_test_bit_test(0, mbt_ctx_bitmap(sb, 2)), 0);
 	KUNIT_EXPECT_EQ(test, mb_test_bit_test(2, mbt_ctx_bitmap(sb, 2)), 0);
+
+	/* 4. Fast commit replay: the same ranges as in 1 and 3 */
+	mbt_ctx_mark_used(sb, 1, 10, 3);
+	mbt_ctx_mark_used(sb, 1, max - 2, 2);
+	mbt_ctx_mark_used(sb, 2, 0, 4);
+	sbi->s_mount_state |= EXT4_FC_REPLAY;
+	ext4_free_blocks(NULL, inode, NULL,
+			 grp1_first + EXT4_C2B(sbi, 10) + 2,
+			 EXT4_C2B(sbi, 2) - 2 + 3,
+			 EXT4_FREE_BLOCKS_NOFREE_FIRST_CLUSTER |
+			 EXT4_FREE_BLOCKS_NOFREE_LAST_CLUSTER);
+	ext4_free_blocks(NULL, inode, NULL,
+			 grp2_first - EXT4_C2B(sbi, 2),
+			 EXT4_C2B(sbi, 5), 0);
+	sbi->s_mount_state &= ~EXT4_FC_REPLAY;
+
+	KUNIT_EXPECT_NE(test, mb_test_bit_test(10, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(11, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_NE(test, mb_test_bit_test(12, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(max - 2, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(max - 1, mbt_ctx_bitmap(sb, 1)), 0);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(0, mbt_ctx_bitmap(sb, 2)), 0);
+	KUNIT_EXPECT_EQ(test, mb_test_bit_test(2, mbt_ctx_bitmap(sb, 2)), 0);
+	KUNIT_EXPECT_NE(test, mb_test_bit_test(3, mbt_ctx_bitmap(sb, 2)), 0);
 }
 
 static void test_mb_free_metadata_and_process_freed_data(struct kunit *test)

-- 
2.43.0

