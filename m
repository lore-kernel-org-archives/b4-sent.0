From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH 0/3] f2fs: fix lost flushes in atomic commit and strict
 fsync
Date: Thu, 24 Dec 2026 19:48:34 +0900
Message-Id: <20261224-f2fs-flush-devices-v1-0-f3429df74774@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAIL4LGsC/x2M0QpAQBAAf0X7bOtsh/gVedDZdVtCt5GSf3d5n
 JqZB4yTskFfPJD4UtN9y1CVBYQ4bQujzpmBHDUVkUchMZT1tIhz9gMbtp6kE1d3gQLk8Egsev/
 TYXzfD6Tp93tkAAAA
To: Jaegeuk Kim <jaegeuk@kernel.org>, Chao Yu <chao@kernel.org>
Cc: Jingbo Fan <fanjingbo1@gmail.com>, Daeho Jeong <daeho43@gmail.com>, 
 linux-f2fs-devel@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798109314; l=1195;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=P/zHpS5/D/HSWjtAbRTLVmJf0J0Xzkcr3ZBH4MlO/rk=;
 b=fMnG1ECHLnEZKBRga6HYesVWZ9hMkoz19yKoIqZS9hmT7SUnwnR2KoGXWjn5BVorG6/0kwulA
 yqXQ7DerVcnDmk4zTFwrzOvrv5wTjLk76EwvgRGSGucpmRaaejrSqsp
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An atomic commit, and fsync() of new blocks with fsync_mode=strict, rely
on the REQ_PREFLUSH | REQ_FUA of their last node block. That flush can
miss a device or get lost, and a power cut then loses data.

Patch 3 has to come last. Without the first two, it makes node blocks
durable whose data is still in the cache of another device.

Tested with power cuts on null_blk with a volatile cache, on one and two
devices, and on a kernel with KASAN and lockdep.

fstests in the default mode, with mode=lfs and with fsync_mode=strict show
no new failure. They ran with my other pending f2fs fixes applied.

---
Daejun Park (3):
      f2fs: flush all devices before an atomic commit
      f2fs: flush all devices before a strict fsync of new blocks
      f2fs: keep PREFLUSH and FUA when merging node writes

 fs/f2fs/data.c    |  3 +++
 fs/f2fs/file.c    | 36 ++++++++++++++++++++++++++++++------
 fs/f2fs/segment.c | 28 +++++++++++++++++++++-------
 3 files changed, 54 insertions(+), 13 deletions(-)
---
base-commit: 7b9e3243d8c3b553e14c283d111f274308f8975a
change-id: 20261224-f2fs-flush-devices-742f9f059c2c

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

