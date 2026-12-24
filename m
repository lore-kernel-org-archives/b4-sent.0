From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 10:03:54 +0900
Subject: [PATCH 3/7] ext4: free only whole clusters early in fast commit
 replay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ext4-fc-replay-blocks-v1-3-d7d9c0b6c54f@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074231; l=2431;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=Z2q+zSpKCtwS1lm25GENZpNpTYPYYgR0pco77jJkt1Y=;
 b=VAh/AQkKPPRIhH/xxmkUUiaXCl7wwl0dfEoRV1i7GftJ9Bl9+53UwAGXi4F8zKBeZT/yPNxBl
 eDSi7eGzXgzBdYXYBpDwKIk3nShIbX+A89psHSMYkdJO56Vk6zSV1Dn
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ext4_fc_replay_del_range() clears the bitmap bits of the whole range
before it calls ext4_ext_remove_space(). That function may have to split
an extent, and on a full file system the tree block for the split can
only come from the range.

With bigalloc, this also frees clusters that the blocks next to the
range still use. The split can put the tree block into such a cluster
and overwrite file data.

Clear only the bits of clusters that are completely inside the range.
This skips a partial cluster even if nothing else uses it. On a full
file system, the split can now fail with ENOSPC, and then the mount
fails.

A range that ends after the last logical block still fails with
-EFSCORRUPTED. Check it first now, because rounding up its start could
wrap around to block 0.

Fixes: 8016e29f4362 ("ext4: fast commit recovery path")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Not fixed here: the missing check for an inode without extents. Lingxing
Guo's "ext4: reject fast commits for non-extent inodes" v6 adds it.
---
 fs/ext4/fast_commit.c | 17 ++++++++++++++++-
 1 file changed, 16 insertions(+), 1 deletion(-)

diff --git a/fs/ext4/fast_commit.c b/fs/ext4/fast_commit.c
index a2049892c5..14de6744c1 100644
--- a/fs/ext4/fast_commit.c
+++ b/fs/ext4/fast_commit.c
@@ -2283,7 +2283,7 @@ ext4_fc_replay_del_range(struct super_block *sb, u8 *val)
 	struct inode *inode;
 	struct ext4_fc_del_range lrange;
 	struct ext4_map_blocks map;
-	ext4_lblk_t cur, remaining;
+	ext4_lblk_t cur, remaining, skip;
 	int ret;
 
 	memcpy(&lrange, val, sizeof(lrange));
@@ -2306,6 +2306,21 @@ ext4_fc_replay_del_range(struct super_block *sb, u8 *val)
 	ext4_debug("DEL_RANGE, inode %llu, lblk %d, len %d\n",
 			inode->i_ino, le32_to_cpu(lrange.fc_lblk),
 			le32_to_cpu(lrange.fc_len));
+
+	/* The logical block must not wrap around below. */
+	if (remaining > EXT_MAX_BLOCKS - cur) {
+		ret = -EFSCORRUPTED;
+		goto out;
+	}
+
+	/*
+	 * Free the whole clusters of the range first, so that a split in
+	 * ext4_ext_remove_space() can use them. Blocks next to the range can
+	 * still use the other clusters.
+	 */
+	skip = min(remaining, EXT4_LBLK_COFF(EXT4_SB(sb), -cur));
+	cur += skip;
+	remaining = EXT4_LBLK_CMASK(EXT4_SB(sb), remaining - skip);
 	while (remaining > 0) {
 		map.m_lblk = cur;
 		map.m_len = remaining;

-- 
2.43.0

