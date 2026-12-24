From: Daejun Park <daejun7.park@samsung.com>
Date: Thu, 24 Dec 2026 20:58:49 +0900
Subject: [PATCH 1/3] ext4: don't expose stale data for a group with a
 faulty bitmap
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-mb-faulty-bitmap-v1-1-ef15dd836a4d@samsung.com>
References: <20261224-mb-faulty-bitmap-v1-0-ef15dd836a4d@samsung.com>
In-Reply-To: <20261224-mb-faulty-bitmap-v1-0-ef15dd836a4d@samsung.com>
To: Theodore Ts'o <tytso@mit.edu>, 
 Andreas Dilger <adilger.kernel@dilger.ca>
Cc: Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Lukas Czerner <lukas@czerner.cz>, 
 linux-ext4@vger.kernel.org, linux-kernel@vger.kernel.org, pdaejun@gmail.com, 
 stable@vger.kernel.org, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798113528; l=2435;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=NBVfKBgF8sCbavTXFhE6q2PhEhAV/QLRQrYezH6iY20=;
 b=mn0QAslnct6E18ZOTPSJByYiZzCNMtZtSkwDZ17q1CyLKmv0rEJH1w2O0GeW56navzGrTp8M8
 L3ZSG0NKY1vDUfENp5NOkOQfKYBE1NdRm7JK9mO/z2pf3gy4YAoPbzr
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a block bitmap cannot be read or verified, ext4_mb_init_cache() can
skip its group and still mark the buddy cache folio uptodate. The blocks
of that group then hold stale data.

The allocator avoids the group, but FS_IOC_GETFSMAP reports the stale
bitmap as free space, and it needs no privilege.

Start with all blocks marked as used. Fail the first load of a group
that was never initialized, as later loads already do.

Keep the folio uptodate even without a valid group. With 4KiB blocks,
FITRIM needs that to get past an initialized group whose bitmap can no
longer be read.

Fixes: bbdc322f2c60 ("ext4: try to initialize all groups we can in case of failure on ppc64")
Cc: stable@vger.kernel.org # needs adjustments for <= 6.18
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/ext4/mballoc.c | 13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)

diff --git a/fs/ext4/mballoc.c b/fs/ext4/mballoc.c
index 81a4f45906..b78bf33f95 100644
--- a/fs/ext4/mballoc.c
+++ b/fs/ext4/mballoc.c
@@ -1405,6 +1405,13 @@ static int ext4_mb_init_cache(struct folio *folio, char *incore, gfp_t gfp)
 	} else
 		bh = &bhs;
 
+	/*
+	 * Groups with a faulty bitmap are skipped below, but the folio still
+	 * becomes uptodate. Start with all blocks used.
+	 */
+	if (!folio_test_uptodate(folio))
+		memset(folio_address(folio), 0xff, folio_size(folio));
+
 	/* read all groups the folio covers into the cache */
 	first_group = EXT4_PG_TO_LBLK(inode, folio->index) / 2;
 	for (i = 0, group = first_group; i < groups_per_folio; i++, group++) {
@@ -1416,7 +1423,8 @@ static int ext4_mb_init_cache(struct folio *folio, char *incore, gfp_t gfp)
 			continue;
 		/*
 		 * If folio is uptodate then we came here after online resize
-		 * which added some new uninitialized group info structs, so
+		 * which added some new uninitialized group info structs, or
+		 * after a group with a faulty bitmap was skipped, so
 		 * we must skip all initialized uptodate buddies on the folio,
 		 * which may be currently in use by an allocating task.
 		 */
@@ -1703,6 +1711,9 @@ ext4_mb_load_buddy_gfp(struct super_block *sb, ext4_group_t group,
 		ret = ext4_mb_init_group(sb, group, gfp);
 		if (ret)
 			return ret;
+		/* The folio is uptodate for others, but not for this group. */
+		if (EXT4_MB_GRP_NEED_INIT(grp))
+			return -EFSCORRUPTED;
 	}
 
 	/*

-- 
2.43.0

