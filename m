From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH 00/12] xfs: fix failure and size handling in realtime
 growfs
Date: Fri, 25 Dec 2026 09:17:30 +0900
Message-Id: <20261225-xfs-growfs-rt-fixes-v1-0-57918f3ac3bc@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABq2LWsC/x2LSQqAMAwAvyI5G7DF1uUr4kE0ai4qiWhB/LvB0
 zAM84CSMCm02QNCFyvvm4nLMxjXYVsIeTIHX/jovA+YZsVF9tsgJ86cSLGppoqiC7EOJdh5CP3
 Bxq5/3w+UOHUzZQAAAA==
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157850; l=2460;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=r/xbpAUJUm/MZQ0bPMy46gf53AWF4MzF6F5YvmgohGA=;
 b=QfUbppVUCUeFOT1ZOcbvDjM9LBqrLEXOYDOts57Go7o+mu/yAbQiBoiSAvO6E2B4d1nwXtXco
 jwPNR9L13pUCTvPsgjY8folimpc+UFa+y9pCVUoIavw2/Q2225t4qDq
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes problems in growfs of the realtime section with an
unusual size, a full data device, a failure, a crash right after growfs,
a parallel allocation, or two growfs calls at once.

Please take it after patches 1 to 8 of Dave Chinner's log recovery
series [1]. With patch 7, recovery sees every finished growfs, and the
first mount then has the old realtime geometry. After the first growfs,
that mount fails, or realtime writes fail without reflink. Without
rtgroups, xfs_scrub reports the summary. A second mount works. With
Dave's patches none of this happens.

Patch 3 builds on patch 2, and patch 9 on patches 7 and 8.

All problems reproduce on the base, and none with the series. Patches 2
and 9 needed fault injection, patch 11 a realtime thread that preempts a
caller, and patch 12 a patched mkfs.

No new failures in fstests -g auto, without a realtime device and with
rtgroups, or in the growfs tests without rtgroups. xfs/609 fails there
(known recovery bug).

If growfs fails in a new rtgroup, xfs_repair can report its inodes. With
reflink, adding the first rtgroup can keep failing after a remount, like
on the base.

[1] https://lore.kernel.org/r/20261116231707.3625263-1-dgc@kernel.org

---
Daejun Park (12):
      xfs: check the rtgroup size when growfs sets the rt extent size
      xfs: keep the new rt summary cache when growfs fails
      xfs: size the rt summary cache for the whole bitmap in growfs
      xfs: grow the realtime section by whole rt extents
      xfs: raise rtg_extents under the bitmap lock in growfs
      xfs: keep an rtgroup that the superblock counts when growfs fails
      xfs: force the log before rt growfs updates the secondary superblocks
      xfs: keep the metadata btree reservation if it can't be resized
      xfs: update the secondary superblocks when rt growfs fails
      xfs: check the new rtgroup count in 64 bits in growfs
      xfs: read the rtgroup count under m_growlock in growfs
      xfs: compute the rt bitmap inode size in 64 bits in growfs

 fs/xfs/libxfs/xfs_metafile.c |  17 ++++--
 fs/xfs/libxfs/xfs_rtbitmap.c |   2 +-
 fs/xfs/xfs_rtalloc.c         | 127 +++++++++++++++++++++++++++----------------
 3 files changed, 92 insertions(+), 54 deletions(-)
---
base-commit: 22d6f14a698a1c2d5cc96be523c466e928016272
change-id: 20261225-xfs-growfs-rt-fixes-97d7e6156854

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

