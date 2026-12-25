From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH 00/10] xfs: fix log recovery when new writes have
 overwritten the tail
Date: Fri, 25 Dec 2026 16:23:10 +0900
Message-Id: <20261225-xfs-log-recovery-fixes-v1-0-7845129e2819@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAN4ZLmsC/x3L3QpAQBBA4VfRXJti/IRXkQvWYEpWM7WRvLvN5
 dfpPGCswgZd8oByEBN/RORpAm4bj5VR5migjOqcqMJrMdz9isrOB9YbF7nYsHFTS+VUU5ERxPl
 U/kN8++F9P+9zZMFoAAAA
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Brian Foster <bfoster@redhat.com>, 
 Ravi Singh <ravising@redhat.com>, Dave Chinner <dgc@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, "Darrick J. Wong" <djwong@kernel.org>, 
 eadavis@qq.com, alhouseenyousef@gmail.com, 
 syzbot+b7dfbed0c6c2b5e9fd34@syzkaller.appspotmail.com, pdaejun@gmail.com, 
 stable@vger.kernel.org, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798183391; l=2109;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=tmsuSvfTiQqlmWS5zBMahmMyCDtpnaqw0jqxt9R4i0Q=;
 b=sq4OrBK/LrA86Tuuyn2W2AN4ow2pQ3hbXjgcx79if1I1aeGeprfZa5dNSQ4HhWGiOaAv9W5JZ
 Sl8I/TW098VBU4Awo+rMg3nSJYwzihYdYdCqlFS6n/2QV8Dhr+AEzHA
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Log writes in flight at a crash can overwrite old records at the tail of
the log. When recovery then finds the wrong head or tail, the mount
fails, or it succeeds with fsynced changes lost or metadata corrupt. The
same happens if a crash tears a 4k log sector, or if the log has records
of different sizes.

Patches 1 to 3 refuse logs that recovery would get wrong. The others find
the right head and tail and clear the records past the head. Patches 8 to
10 belong together.

Patch 9 moves the tail check past the second xlog_check_unmount_rec()
call, which Brian Foster and Ravi Singh are discussing [1]. Patch 8 lets
a lost log write at any distance from the head drop the changes after it.

I tested crash states made with dm-log-writes, dm-delay, shutdown and
copies of a mounted device, also with crc=0 and 4k log sectors. The base
kernel does not mount many of them, or loses changes. With this series,
all recover except the logs from the text below patch 9.

fstests -g auto shows no new failure, except one EBUSY from umount in
xfs/217. It did not repeat in three runs.

[1] https://lore.kernel.org/r/ayPxqxMPIxFqAwrQ@bfoster

---
Daejun Park (10):
      xfs: never replay a log record that is newer than the head
      xfs: fail the mount if the tail of a dirty log is at its head
      xfs: fail the mount if the last log record contains its own tail
      xfs: fix clearing of an unaligned stale log block
      xfs: read all blocks of an unaligned log read
      xfs: factor out reading a log record header
      xfs: recover log records of different sizes
      xfs: handle more than eight unflushed iclogs in log recovery
      xfs: use cycle numbers to find an overwritten log tail
      xfs: clear all stale log blocks that recovery finds

 fs/xfs/xfs_log_recover.c | 674 +++++++++++++++++++++++++++--------------------
 1 file changed, 391 insertions(+), 283 deletions(-)
---
base-commit: 22d6f14a698a1c2d5cc96be523c466e928016272
change-id: 20261225-xfs-log-recovery-fixes-8cb924b62302

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

