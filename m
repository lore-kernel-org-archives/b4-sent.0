From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH 0/7] ext4: fix block handling in fast commit replay
Date: Thu, 24 Dec 2026 10:03:51 +0900
Message-Id: <20261224-ext4-fc-replay-blocks-v1-0-d7d9c0b6c54f@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHdvLGsC/x3MQQqAIBBA0avErBtIsaSuEi3MxhqSCo0opLsnL
 d/i/wSRAlOErkgQ6OLI+5YhygLsYraZkKdskJVshJQK6T4VOouBDm8eHP1u14hWaBLOGO3aGnJ
 7BHJ8/99+eN8P/lJPf2cAAAA=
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074231; l=2481;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=nwgCB+s3GUfoNKU5Qhf5cxjJfFY2THx8SswqWMcn8c8=;
 b=WyRjwX6YW2UGXsiKCek4uP4Hzb9RAGYMU2DlrbFiFmH6ezAQ8TdobYU/xVNlRLCWd03wRtJQF
 aH+0C3SeninAfJZki/8QB+6jXdGMk8eYH1kI/me67SVe9hEWglDKyT8
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With bigalloc, fast commit replay mixes up blocks and clusters. After a
crash, a used cluster can be free in the block bitmap, or an extent tree
block can share a cluster with file data. Patches 1, 4 and 6 also fix
bugs without bigalloc. Patch 6 lets more replays succeed, so it comes
after the patches that keep such a replay from overwriting data.

With bigalloc on an almost full file system, the replay can now fail
with ENOSPC where it worked before, and then the mount fails. In my test
of this case, e2fsck -fy replayed the fast commit and repaired the file
system.

I ran 660 rounds of random file operations with clusters of 2 KiB to
1 MiB. Each round ended in fsync, a shutdown and a mount, and then other
files were written. Rounds with an error:

                                      before   after
  e2fsck: block bitmap differences       331       0
  e2fsck: multiply-claimed blocks         73       0
  fsynced data overwritten               203       0
  e2fsck: wrong i_blocks                 492     483

fstests generic/468 with -O bigalloc,fast_commit also shows the bitmap
errors. e2fsck found them in 5 of 5 runs before, and in none after. The
test still fails, because the wrong i_blocks changes the stat output.

The i_blocks errors need a separate fix. ext4_ext_replay_set_iblocks()
counts blocks, not clusters.

---
Daejun Park (7):
      ext4: respect cluster and group boundaries when freeing in replay
      ext4: exclude whole clusters from allocation in fast commit replay
      ext4: free only whole clusters early in fast commit replay
      ext4: don't allocate a block twice in fast commit replay
      ext4: fix lost cluster in fast commit replay with bigalloc
      ext4: search before the goal when allocating in fast commit replay
      ext4: test the fixes for block handling in fast commit replay

 fs/ext4/ext4.h             |   2 +
 fs/ext4/fast_commit-test.c |  74 +++++++++++++++++++++++++++
 fs/ext4/fast_commit.c      |  60 ++++++++++++++++++----
 fs/ext4/fast_commit.h      |  10 ++--
 fs/ext4/mballoc-test.c     | 122 +++++++++++++++++++++++++++++++++++++++++----
 fs/ext4/mballoc.c          |  48 ++++++++----------
 fs/ext4/mballoc.h          |   2 -
 7 files changed, 263 insertions(+), 55 deletions(-)
---
base-commit: aceadbccd428fb8e6593b27a3091d961f80225d1
change-id: 20261224-ext4-fc-replay-blocks-c17e1faa7f95

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

