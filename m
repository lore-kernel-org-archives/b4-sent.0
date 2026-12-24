From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH 0/3] ext4: fix the buddy cache of groups with a faulty
 block bitmap
Date: Thu, 24 Dec 2026 20:58:48 +0900
Message-Id: <20261224-mb-faulty-bitmap-v1-0-ef15dd836a4d@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPgILWsC/x3MSwqAMAwA0atI1gY0SCleRVykmmrAH62KIt7d4
 vItZh6IElQi1NkDQU6Nui4JZZ5BN/IyCGqfDFSQKYkqnB16Pqb9Rqf7zBuSZ8vG+YKsQMq2IF6
 vf9m07/sB7e839GIAAAA=
To: Theodore Ts'o <tytso@mit.edu>, 
 Andreas Dilger <adilger.kernel@dilger.ca>
Cc: Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Lukas Czerner <lukas@czerner.cz>, 
 linux-ext4@vger.kernel.org, linux-kernel@vger.kernel.org, pdaejun@gmail.com, 
 stable@vger.kernel.org, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798113528; l=1275;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=j2m9fRqMncUb+2ncJMXgK8QfvuZD6u/TKRRaLPLUaYU=;
 b=OsipNNFeoCHb8CH5kW4ffxaV/ZPL7tJQn99DxelJhZZiurin0XO9Y3SXxALoCoLrh0v3UN1fq
 XPRD3e1m7vaAVIMDvr+vRkYDvnRAwJY5knu49pI8tBXEjapj/IyN1NI
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A block bitmap that cannot be read or verified can expose stale memory
to user space, and can make valid groups next to it unusable. Patch 2
needs patch 1. Patch 3 adds KUnit tests.

In 2020, Jan Kara wrote that it looks like a bug that the folio becomes
uptodate after a failed read:
https://lore.kernel.org/20200417095019.GD12234@quack2.suse.cz
The series keeps that, because the valid groups in the folio and FITRIM
need it.

Tested with 1KiB and 4KiB blocks by failing the bitmap read and by
corrupting the bitmap on disk, also with KASAN and lockdep.

An older race in ext4_wait_block_bitmap(), which can return 0 for a
bitmap that is not verified yet, is not fixed here.

---
Daejun Park (3):
      ext4: don't expose stale data for a group with a faulty bitmap
      ext4: keep valid groups usable next to a faulty bitmap in the cache
      ext4: test the buddy cache of a group with a faulty bitmap

 fs/ext4/mballoc-test.c | 161 +++++++++++++++++++++++++++++++++++++++++++++++++
 fs/ext4/mballoc.c      |  17 +++++-
 2 files changed, 175 insertions(+), 3 deletions(-)
---
base-commit: aceadbccd428fb8e6593b27a3091d961f80225d1
change-id: 20261224-mb-faulty-bitmap-2fa8a6bf028e

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

