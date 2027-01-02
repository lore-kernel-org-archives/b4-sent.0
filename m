From: Artur Serhieiev <as211303@gmail.com>
Subject: [PATCH 7.3.y 00/11] exfat: fix data loss in mmap, buffered and
 direct writes
Date: Sat, 02 Jan 2027 15:30:45 +0000
Message-Id: <20270102-exfat-data-loss-7-3-y-v1-0-8acfe1496b50@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QrCMAwAf2Xk2Yy0Q6L+iuyhrqlGZJOmysbYv
 1v18Q7uVjDJKganZoUsbzWdxgpu18BwC+NVUGNl8OSZHHmUOYWCMZSAj8kMGTtcMCZmd9yT0MF
 DbZ9Zks6/7xm47doF+r+21+UuQ/k+Yds+mGkqeoAAAAA=
X-Change-ID: 20270102-exfat-data-loss-7-3-y-df771950e082
To: stable@vger.kernel.org, Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Sasha Levin <sashal@kernel.org>, Namjae Jeon <linkinjeon@kernel.org>
Cc: Chi Zhiling <chizhiling@kylinos.cn>, 
 Youling Tang <tangyouling@kylinos.cn>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 Christian Brauner <brauner@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, exfat@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Petr Vorel <pvorel@suse.cz>, 
 Artur Serhieiev <as211303@gmail.com>, Christoph Hellwig <hch@lst.de>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798903848; l=2611;
 i=as211303@gmail.com; s=20261221; h=from:subject:message-id;
 bh=mP2lPZAIsF3MRoqPeKAz+2QrToKLRbi+s1YzYdOrJ6A=;
 b=Z922bSvB18jGSBjEhbygstRI0pVn+KQ+buhAe1e55RQAZDkLIg+nZT/cjkG6u+RVZlq4zOW9L
 CmgmqjAgAnOA9p7sQSGObpUuMuQGpgiq7srjWxn1hYpCRjq2gpnT9u8
X-Developer-Key: i=as211303@gmail.com; a=ed25519;
 pk=oseO+TYUSXnekPutnatxoBBHJQJtL3v6MiPDrEoNTVc=
X-Endpoint-Received: by B4 Relay for as211303@gmail.com/20261221 with auth_id=1955
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hello,

This is the 7.3.y version of the series "exfat: fix data loss in mmap,
buffered and direct writes" for 7.4.y. The problem is described there,
together with the test program.

Pages lost in three runs of that program, QEMU, 4 CPUs:

  7.3.11                      74, 1127, 634
  7.3.11 with this series      0,    0,   0

15 of my 32 tests fail on 7.3.11. With the series all pass, with 4K,
32K and 128K clusters and with KASAN and lockdep.

How it differs from the mainline commits:

- Patch 1 is already in 7.4. Patch 9 changes the function it adds.
  Sasha posted the same patch for 7.3 on 21 December.
- Patches 8, 9 and 11 pass struct iomap_ops, because 7.3 does not have
  9e8fc16dc6b4 ("iomap: pass iomap_iter_next_fn directly instead of
  struct iomap_ops").
- The rest differ only in context.

Please take it only together with the 7.4.y series. fs/iomap and
fs/exfat build after each patch. Patches 3, 8, 9 and 11 are over the
100 line limit.

I used an AI assistant (Claude Code) to adapt patches 8, 9 and 11, to
write the tests and to draft this letter. The numbers are from real
runs.

---
Chi Zhiling (4):
      iomap: export iomap_bio_read_folio_range_sync()
      exfat: drain dirty pages after forced shutdown
      exfat: increase VDL before unlocking initialized folios
      exfat: zero invalid VDL tails in buffered and direct reads

Christian Brauner (2):
      exfat: keep the current mount options on remount
      exfat: don't set SB_RDONLY after filesystem errors

Namjae Jeon (3):
      exfat: map allocated extents for swap activation
      exfat: serialize file expansion with mmap write faults
      exfat: coordinate direct writes with mmap faults

Youling Tang (2):
      exfat: fix iomap mapping when writeback races with truncate
      exfat: don't map EXFAT_EOF_CLUSTER as a physical cluster

 fs/exfat/exfat_fs.h   |  21 ++-
 fs/exfat/fatent.c     |   6 +-
 fs/exfat/file.c       | 481 ++++++++++++++++++++++++++++++++++++++------------
 fs/exfat/inode.c      |  43 +++--
 fs/exfat/iomap.c      | 419 ++++++++++++++++++++++++++++++-------------
 fs/exfat/iomap.h      |  12 +-
 fs/exfat/misc.c       |  20 ++-
 fs/exfat/namei.c      |  27 +--
 fs/exfat/super.c      |  41 +++--
 fs/iomap/bio.c        |   1 +
 fs/iomap/internal.h   |  12 --
 include/linux/iomap.h |   9 +
 12 files changed, 784 insertions(+), 308 deletions(-)
---
base-commit: 5e357b17c0c27529e0b1b9f1cf9abac3050b4d6f
change-id: 20270102-exfat-data-loss-7-3-y-df771950e082

Best regards,
--  
Artur Serhieiev <as211303@gmail.com>

