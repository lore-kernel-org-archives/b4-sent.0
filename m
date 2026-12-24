From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 10:03:52 +0900
Subject: [PATCH 1/7] ext4: respect cluster and group boundaries when
 freeing in replay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ext4-fc-replay-blocks-v1-1-d7d9c0b6c54f@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074231; l=6126;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=KvQA1Kf/y394JptP4Y817ua7EH/JvtzyAoiGj3hUUlc=;
 b=mUgkOSIcsYtyKhInM8hgteX4pS7iaI1UQD6iLwvji4bnunMo76nbOtVUbpGIV+IeZ9NZ8skD/
 hqTircYYmLNAHPYl4+quzS8lFS4rvKyjVJ5y9AWX+a6WXNSQTiDggcE
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

During fast commit replay, ext4_free_blocks() returns early through
ext4_free_blocks_simple(). That function ignores the flags that keep a
partial cluster, so with bigalloc it can free a cluster that the file
still uses. It also handles the range as one block group. If an extent
continues in the next group, it clears bits past the end of the bitmap
buffer.

Return after the cluster handling instead, and use ext4_mb_mark_bb(),
which splits the range at group boundaries. This also drops the buffer
head reference that the early return leaked.

The test of ext4_free_blocks_simple() now calls ext4_free_blocks().

Fixes: 8016e29f4362 ("ext4: fast commit recovery path")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/ext4/mballoc-test.c | 18 ++++++++++--------
 fs/ext4/mballoc.c      | 31 +++++--------------------------
 fs/ext4/mballoc.h      |  2 --
 3 files changed, 15 insertions(+), 36 deletions(-)

diff --git a/fs/ext4/mballoc-test.c b/fs/ext4/mballoc-test.c
index bd5dabf74b..ecdbc692d8 100644
--- a/fs/ext4/mballoc-test.c
+++ b/fs/ext4/mballoc-test.c
@@ -575,7 +575,7 @@ mbt_generate_test_ranges(struct super_block *sb, struct test_range *ranges,
 }
 
 static void
-validate_free_blocks_simple(struct kunit *test, struct super_block *sb,
+validate_free_blocks_replay(struct kunit *test, struct super_block *sb,
 			    ext4_group_t goal_group, ext4_grpblk_t start,
 			    ext4_grpblk_t len)
 {
@@ -602,7 +602,7 @@ validate_free_blocks_simple(struct kunit *test, struct super_block *sb,
 }
 
 static void
-test_free_blocks_simple_range(struct kunit *test, ext4_group_t goal_group,
+test_free_blocks_replay_range(struct kunit *test, ext4_group_t goal_group,
 			      ext4_grpblk_t start, ext4_grpblk_t len)
 {
 	struct super_block *sb = (struct super_block *)test->priv;
@@ -617,12 +617,14 @@ test_free_blocks_simple_range(struct kunit *test, ext4_group_t goal_group,
 
 	block = ext4_group_first_block_no(sb, goal_group) +
 		EXT4_C2B(sbi, start);
-	ext4_free_blocks_simple_test(inode, block, len);
-	validate_free_blocks_simple(test, sb, goal_group, start, len);
+	sbi->s_mount_state |= EXT4_FC_REPLAY;
+	ext4_free_blocks(NULL, inode, NULL, block, EXT4_C2B(sbi, len), 0);
+	sbi->s_mount_state &= ~EXT4_FC_REPLAY;
+	validate_free_blocks_replay(test, sb, goal_group, start, len);
 	mbt_ctx_mark_used(sb, goal_group, 0, EXT4_CLUSTERS_PER_GROUP(sb));
 }
 
-static void test_free_blocks_simple(struct kunit *test)
+static void test_free_blocks_replay(struct kunit *test)
 {
 	struct super_block *sb = (struct super_block *)test->priv;
 	ext4_grpblk_t max = EXT4_CLUSTERS_PER_GROUP(sb);
@@ -634,8 +636,8 @@ static void test_free_blocks_simple(struct kunit *test)
 
 	mbt_generate_test_ranges(sb, ranges, TEST_RANGE_COUNT);
 	for (i = 0; i < TEST_RANGE_COUNT; i++)
-		test_free_blocks_simple_range(test, TEST_GOAL_GROUP,
-			ranges[i].start, ranges[i].len);
+		test_free_blocks_replay_range(test, TEST_GOAL_GROUP,
+					      ranges[i].start, ranges[i].len);
 }
 
 static void
@@ -2871,7 +2873,7 @@ KUNIT_ARRAY_PARAM(mbt_layouts, mbt_test_layouts, mbt_show_layout);
 
 static struct kunit_case mbt_test_cases[] = {
 	KUNIT_CASE_PARAM(test_new_blocks_simple, mbt_layouts_gen_params),
-	KUNIT_CASE_PARAM(test_free_blocks_simple, mbt_layouts_gen_params),
+	KUNIT_CASE_PARAM(test_free_blocks_replay, mbt_layouts_gen_params),
 	KUNIT_CASE_PARAM(test_mb_generate_buddy, mbt_layouts_gen_params),
 	KUNIT_CASE_PARAM(test_mb_mark_used, mbt_layouts_gen_params),
 	KUNIT_CASE_PARAM(test_mb_free_blocks, mbt_layouts_gen_params),
diff --git a/fs/ext4/mballoc.c b/fs/ext4/mballoc.c
index 81a4f45906..322b4d42f1 100644
--- a/fs/ext4/mballoc.c
+++ b/fs/ext4/mballoc.c
@@ -6512,20 +6512,6 @@ ext4_mb_free_metadata(handle_t *handle, struct ext4_buddy *e4b,
 	spin_unlock(&sbi->s_md_lock);
 }
 
-static void ext4_free_blocks_simple(struct inode *inode, ext4_fsblk_t block,
-					unsigned long count)
-{
-	struct super_block *sb = inode->i_sb;
-	ext4_group_t group;
-	ext4_grpblk_t blkoff;
-
-	ext4_get_group_no_and_offset(sb, block, &group, &blkoff);
-	ext4_mb_mark_context(NULL, sb, false, group, blkoff, count,
-			     EXT4_MB_BITMAP_MARKED_CHECK |
-			     EXT4_MB_SYNC_UPDATE,
-			     NULL);
-}
-
 /**
  * ext4_mb_clear_bb() -- helper function for freeing blocks.
  *			Used by ext4_free_blocks()
@@ -6716,11 +6702,6 @@ void ext4_free_blocks(handle_t *handle, struct inode *inode,
 			block = bh->b_blocknr;
 	}
 
-	if (sbi->s_mount_state & EXT4_FC_REPLAY) {
-		ext4_free_blocks_simple(inode, block, EXT4_NUM_B2C(sbi, count));
-		return;
-	}
-
 	might_sleep();
 
 	if (!(flags & EXT4_FREE_BLOCKS_VALIDATED) &&
@@ -6777,6 +6758,11 @@ void ext4_free_blocks(handle_t *handle, struct inode *inode,
 		flags &= ~EXT4_FREE_BLOCKS_VALIDATED;
 	}
 
+	if (sbi->s_mount_state & EXT4_FC_REPLAY) {
+		ext4_mb_mark_bb(sb, block, count, false);
+		return;
+	}
+
 	if (!bh && (flags & EXT4_FREE_BLOCKS_FORGET)) {
 		int i;
 		int is_metadata = flags & EXT4_FREE_BLOCKS_METADATA;
@@ -7276,13 +7262,6 @@ void mb_free_blocks_test(struct inode *inode, struct ext4_buddy *e4b,
 }
 EXPORT_SYMBOL_FOR_EXT4_TEST(mb_free_blocks_test);
 
-void ext4_free_blocks_simple_test(struct inode *inode, ext4_fsblk_t block,
-				  unsigned long count)
-{
-	return ext4_free_blocks_simple(inode, block, count);
-}
-EXPORT_SYMBOL_FOR_EXT4_TEST(ext4_free_blocks_simple_test);
-
 void mb_set_bit_test(int bit, void *addr)
 {
 	mb_set_bit(bit, addr);
diff --git a/fs/ext4/mballoc.h b/fs/ext4/mballoc.h
index f332a23d66..345fbd045c 100644
--- a/fs/ext4/mballoc.h
+++ b/fs/ext4/mballoc.h
@@ -337,7 +337,5 @@ extern int ext4_mb_load_buddy_test(struct super_block *sb,
 extern void ext4_mb_unload_buddy_test(struct ext4_buddy *e4b);
 extern void mb_free_blocks_test(struct inode *inode,
 		struct ext4_buddy *e4b, int first, int count);
-extern void ext4_free_blocks_simple_test(struct inode *inode,
-		ext4_fsblk_t block, unsigned long count);
 #endif
 #endif

-- 
2.43.0

