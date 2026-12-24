From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH 0/4] xfs: keep the log tail behind everything that recovery
 needs
Date: Thu, 24 Dec 2026 10:04:33 +0900
Message-Id: <20261224-xfs-log-tail-v1-0-4d020fec59b8@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKFvLGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyMT3Yq0Yt2c/HTdksTMHF1L02RTU0NDQ+PkJAMloJaCotS0zAqwcdG
 xtbUAptmpzl4AAAA=
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: Dave Chinner <dgc@kernel.org>, "Darrick J. Wong" <djwong@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Long Li <leo.lilong@huawei.com>, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798074273; l=1879;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=QQiwMX73i05ahJvdmmlkV02ftbeNczAL1d87y07CyMA=;
 b=LBHwyUQ+IKb09U3OU0IHw18owjhWJg3zGqIEE8xcW4wNkeYzn6nlurspWZbpzg8uDW/195yFX
 PKQyKs5InW7D1bKp2tNG1i9NrYb/iAx1zaKGa7mvEulzQRRnPHpxvK/
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a crash, recovery can start from a log tail that is too new and lose
fsynced changes or metadata. The space behind the tail can also be
overwritten too early, and the mount fails.

Patch 1 is from Long Li [1]. Patches 3 and 4 need the first two, and a
backport for kernels before 7.4. Before 6.11 all four need one.

Simulated power cuts that lose unflushed metadata writes damaged 54 of 234
states before and 0 of 124 after. Crashes on an idle log lost fsynced changes
in 22 of 90 runs before and 0 of 60 after. The fstests log group shows no new
failures with an internal log, an external log and a realtime device.

With a 16 MiB log, metadata workloads without fsync send 9 to 15% more cache
flushes and run about 1.5% slower on a 990 PRO (95% interval -3.6% to +0.6%).

Lost log writes 2 MiB or more behind the head, an iclog that overwrites its
own tail, and older bugs in skipping an overwritten tail can still fail a
mount. They need their own fixes.

[1] https://lore.kernel.org/20250523063046.564170-1-leo.lilong@huawei.com

---
Daejun Park (3):
      xfs: don't move the log tail past a checkpoint that is still being written
      xfs: flush before overwriting a log tail that recovery can still find
      xfs: don't log a tail lsn before its metadata is stable

Long Li (1):
      xfs: fix incorrect tail lsn tracking when AIL is empty

 fs/xfs/xfs_log.c         | 99 ++++++++++++++++++++++++++++++++++++++++++++++--
 fs/xfs/xfs_log_cil.c     | 31 ++++++++++++++-
 fs/xfs/xfs_log_priv.h    |  7 ++++
 fs/xfs/xfs_log_recover.c |  3 ++
 fs/xfs/xfs_trans_ail.c   |  2 +-
 fs/xfs/xfs_trans_priv.h  |  1 +
 6 files changed, 138 insertions(+), 5 deletions(-)
---
base-commit: 22d6f14a698a1c2d5cc96be523c466e928016272
change-id: 20261224-xfs-log-tail-95c551113cb0

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

