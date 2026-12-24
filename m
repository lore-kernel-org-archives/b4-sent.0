From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 10:03:56 +0900
Subject: [PATCH 5/7] ext4: fix lost cluster in fast commit replay with
 bigalloc
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ext4-fc-replay-blocks-v1-5-d7d9c0b6c54f@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074231; l=1416;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=Sa0S2z5IB6rkOrz7klg2w5zPwKAk1OVNDdBq/2QZ6vs=;
 b=7WsnaW1JbZIWrjlRzsM669LK59GPs2wq0SG0TPOKtVRvdSYIViVOWZvz3klGOzzeGhL2KSA/e
 wp0ZKIz/mxXB0nPZGOXoPfZSXU+MmLpeClPyWHpCh31WBVh/s7zeLPg
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ext4_mb_mark_bb() converts the length of a range to clusters, but
ignores where in its cluster the range starts. With bigalloc, a range of
two blocks that crosses a cluster boundary counts as one cluster.

The last cluster of an unaligned extent can therefore be free in the
bitmap after a fast commit replay. The allocator can give it to another
file, which overwrites fsynced data. When the replay clears the bits of
such an extent, its last cluster stays marked as used.

Round the start down to its cluster and add the offset to the length.
This also keeps the walk on cluster boundaries when the range crosses a
block group.

Fixes: 8016e29f4362 ("ext4: fast commit recovery path")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/ext4/mballoc.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/fs/ext4/mballoc.c b/fs/ext4/mballoc.c
index 3d825173d4..20466c0b6f 100644
--- a/fs/ext4/mballoc.c
+++ b/fs/ext4/mballoc.c
@@ -4271,6 +4271,10 @@ void ext4_mb_mark_bb(struct super_block *sb, ext4_fsblk_t block,
 
 	KUNIT_STATIC_STUB_REDIRECT(ext4_mb_mark_bb, sb, block, len, state);
 
+	/* Start at a cluster boundary, so that the last cluster is counted. */
+	len += EXT4_PBLK_COFF(sbi, block);
+	block = EXT4_PBLK_CMASK(sbi, block);
+
 	while (len > 0) {
 		ext4_get_group_no_and_offset(sb, block, &group, &blkoff);
 

-- 
2.43.0

