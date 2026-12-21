From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH v4 0/2] xfs: skip redundant fsync cache flushes
Date: Mon, 21 Dec 2026 15:51:31 +0900
Message-Id: <20261221-xfs-fsync-flush-seq-v4-0-15a31f3d54ba@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHPMKGsC/33PwQ6CMAyA4VcxO1uzFYfiyfcwHmBrZYmCUiEaw
 rs7OGEkHv8m/Zr2SqgJJOqw6lVDXZBQVzG265VyZV5dCIKPrVBjaoy28GIBlnflgK+tlCD0gH2
 SEzrmFNGquHlviMNrUk/n2GWQZ928pyOdGaf/vc6ABsyywrMl3LvkKPlN2uqycfVNjWKHM8WYZ
 QWjUlintUPrcZf+KslMwXRZScDEBzVb73cZ5/StDMPwAYsdQDxEAQAA
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: Christoph Hellwig <hch@lst.de>, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Brian Foster <bfoster@redhat.com>, 
 Amir Goldstein <amir73il@gmail.com>, 
 Pankaj Raghav <pankaj.raghav@linux.dev>, linux-kernel@vger.kernel.org, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797835891; l=1674;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=zf6FYb1JZ7MtCp1x/BoaLzpHH8qCPcS6gY/sokWlvlU=;
 b=4y+BEUm9aQ0F1WcxRwT+szYprE/AwQ7MtuKyDP5tsBcOsQqrRQ4azpCdWkWjTcW7+hjf2hrCf
 7j75l/FTzBRDYWm4qSBQHEw8LohfDC6vUShaassEL+YL1s2XLG7if7S
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patch 2 skips the fsync cache flush when a flush submitted after the
data writes has already completed. It needs patch 1, because the inodegc
throttle does not hold its waiters. On an 811 GiB file system, dbench
with 1024 clients drops from 5575 to 2984 MB/s with patch 2 alone, and
unlink() stalls for 27 s. With both patches it reaches 8947 MB/s.

On the setup from my last mail (80 GiB, 32 AGs, 1 GiB log, 32 vCPUs),
1024 clients go from 5708 to 19032 MB/s.

fstests -g quick with XFS_DEBUG, KASAN and lockdep shows no new failures
with the series.

Changes in v4:
- Add patch 1 for the inodegc throttle
- Number a flush only when the device has a volatile write cache
  (bdev_write_cache()), as Christoph suggested
- Reword the comment in xfs_file_fsync()
- Lead with dbench on an 811 GiB file system, and keep the 64 MiB log
  results below --- of patch 2 as the worst case
- Rebase onto the current for-next

---
Daejun Park (2):
      xfs: don't requeue inodegc work that is about to run
      xfs: skip the fsync flush when a later flush has completed

 fs/xfs/xfs_buf.c      | 40 ++++++++++++++++++++++++++++++++++++++++
 fs/xfs/xfs_buf.h      | 48 ++++++++++++++++++++++++++++++++++++++++++++++++
 fs/xfs/xfs_file.c     | 14 +++++++++++---
 fs/xfs/xfs_icache.c   | 45 +++++++++++++++++++++++++++++++++++++--------
 fs/xfs/xfs_log.c      | 29 ++++++++++++++++++++++-------
 fs/xfs/xfs_log_priv.h |  1 +
 6 files changed, 159 insertions(+), 18 deletions(-)
---
base-commit: 22d6f14a698a1c2d5cc96be523c466e928016272
change-id: 20261105-xfs-fsync-flush-seq-83ae2cff6225

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

