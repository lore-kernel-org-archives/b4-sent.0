From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 10:03:57 +0900
Subject: [PATCH 6/7] ext4: search before the goal when allocating in fast
 commit replay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ext4-fc-replay-blocks-v1-6-d7d9c0b6c54f@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074231; l=1612;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=ztK0WJEQWZASjk9Vj7C8OUDONC2+kfcbSw12Hnfu1g0=;
 b=DzPjG8GH2HGblZEKSxwARSLSUB83rE0E7ulCvhh6Ji+Oih7zGcZGAz2/HdiBy3n077ej7LPdK
 d+F1aFuCPSEA6VSplpzMssSv8KtdgvyvDA76ZRAUK68Fghcy+EF0OSU
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ext4_mb_new_blocks_simple() starts at the goal block. Commit
19a043bb1fd1 ("ext4: try all groups in ext4_mb_new_blocks_simple") made
it walk through all groups, but it never returns to the clusters before
the goal in the first group. If only those are free, it fails with
ENOSPC.

This makes the journal recovery fail, and the file system cannot be
mounted after a crash. It needs an almost full file system and a replay
that allocates a block. I triggered it with reserved_clusters set to 0.

Visit the first group once more at the end, from its first cluster.

Fixes: 8016e29f4362 ("ext4: fast commit recovery path")
Cc: stable@vger.kernel.org
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Not fixed here: if a corrupted bitmap has block 0 free, the allocator
can return block 0 without an error. A goal in a later group can already
do that without this patch.
---
 fs/ext4/mballoc.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/fs/ext4/mballoc.c b/fs/ext4/mballoc.c
index 20466c0b6f..05ba42aaad 100644
--- a/fs/ext4/mballoc.c
+++ b/fs/ext4/mballoc.c
@@ -6188,7 +6188,8 @@ ext4_mb_new_blocks_simple(struct ext4_allocation_request *ar, int *errp)
 
 	ar->len = 0;
 	ext4_get_group_no_and_offset(sb, goal, &group, &blkoff);
-	for (nr = ext4_get_groups_count(sb); nr > 0; nr--) {
+	/* The last round searches the clusters before the goal in its group. */
+	for (nr = ext4_get_groups_count(sb) + 1; nr > 0; nr--) {
 		bitmap_bh = ext4_read_block_bitmap(sb, group);
 		if (IS_ERR(bitmap_bh)) {
 			*errp = PTR_ERR(bitmap_bh);

-- 
2.43.0

