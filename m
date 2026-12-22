From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v13 00/22] ntfs: delayed allocation accounting and stale
 data fixes
Date: Tue, 22 Dec 2026 01:25:49 +0100
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43SS27cMAwG4KsEXlcpRb2zyj2CLiSR6riY2IHtD
 FIEc/dI00VdG0ZnKYn6QBL/Zzfz1PPcPT18dhNf+rkfh3qQ6ttDl09x+Mmip3rRIaCVElEkLYa
 lzIL4HM/nMYvSf/AsTIqBNAenjOrq57eJbw/178uPP+f5Pf3ivDStVaQ4s0hTHPKpXTX0+00e+
 GNpBad+Xsbp9623i2zQf7u4SAECHNoClFmDen6bxmUcHl+5a11ccM3oQwYrU1TQ2QNw3jNqxSg
 4ZFRlvNOkdLRFFt4y+i+DIA8ZXRk2RLY4B9LGLWPWzPFQpjIyUy1zVDDTlrFrxh8ytjIBiBQEH
 5yUW8bdx7jWDThtqZgIZTeUXzHyeDe+MloypkwuQQhbJtzHhDaUD1FrazXhbjcS1o45zh+0ABJ
 lg46jS34HrYKMeNyQbElO2umS0GApegfhnVDLcgTPNktvDP8Twuv1+gWi2PU2AwQAAA==
X-Change-ID: 20261122-b4-ntfs-delalloc-fixes-5ba9d4e97353
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: Christian Brauner <brauner@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 "Darrick J. Wong" <djwong@kernel.org>, ntfs@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=5187;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=EKqIz5ZCEvdLTlINi2Z2XFSsrrjam9sQMmZVKWwziGI=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzNw/0vAxqLK5T5pkh8Co2XuGCTa/y0SKOL4Wds+Noy4
 Ud3pqzpKGVhEONikBVTZOn4fyPEJ+Tbp2VxWn0wc1iZQIYwcHEKwEQashkZTm19vfi7hNLc4283
 r3X8FLMoVm35OoPwmD9nZ0842HJm9X2GX8xed68eOTBFYsWkDwcVXruFFKX8L/2lfyr++JxfJ+v
 rhFkB
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs does not give back its delayed allocation reservations
(vol->dirty_clusters) on several paths. Under a stress test on a 128 MiB
volume, the free space that statfs() reports falls from 79 MB to zero
in 80 seconds, and writes fail with ENOSPC while $Bitmap is correct.
Buffered writes, write faults, direct I/O and fallocate() into holes can
also show old disk contents.

  1-2                    iomap: let ->punch() take a run of blocks in one
                         call, and add iomap_dirty_folio_range()
  3-8, 12, 15, 18, 19,
  22                     reservations, delalloc runs and st_blocks
  9-11, 13, 14, 16, 17,
  20, 21                 old disk contents

The series applies to ntfs-next 2b1076d0909:

  git fetch https://github.com/xerrni/linux.git ntfs-delalloc-fixes-v13

With KASAN, lockdep and UBSAN, 1228 of 1285 checks of the linux-ntfs
tests [4] pass [5]. The other failures also happen without this series,
and the compressed write fixes [1], the page_mkwrite patch [2] and
the readdir fix in [6] address them. Baolin Liu's large folio v3 [3]
conflicts with this series in five files. I will rebase on whichever
lands first.

[1] https://lore.kernel.org/all/20261222-b4-ntfs-compress-fix-v6-0-3390e58438d8@proton.me/
[2] https://lore.kernel.org/all/20261214080449.2666374-1-zhanxusheng1024@gmail.com/
[3] https://lore.kernel.org/all/20261221100654.1774911-1-baolin.liu@linux.dev/
[4] https://github.com/xerrni/linux-ntfs
[5] https://github.com/xerrni/linux-ntfs/actions/runs/50895761763
[6] https://lore.kernel.org/all/20261221-ntfs-metadata-folio-nofs-v5-0-208eacbbb9fa@proton.me/

---
Changes in v13:
- Patch 16: a direct write that starts at or past the end of the file
  stays direct, and ->end_io() raises the sizes once the data
  is on disk. v12 sent such writes through the page cache, which made
  them 1.7 to 4 times slower. An unaligned direct write into a hole gets
  EINVAL again, as for allocated clusters.
- New patch 22: give back the reservation of the delalloc runs that
  a hole punch or a collapse takes out. New reproducer:
  tests/delalloc_falloc_leak.sh.
- Patch 18: do not count the clusters twice while a failed allocation
  is rolled back.
- Patch 14: do not look up a cluster in a runlist that a failed
  truncation dropped, and read the 64-bit sizes under size_lock.
- Patch 8: turn a whole delalloc run into a hole also when there
  is no memory to split the runlist.
- Patch 6: make ntfs_release_delalloc_from() static, and give back
  the remaining reservation when a failed truncation drops the runlist.
- Patch 1: do not overflow loff_t in a folio that ends at 2^63.
- Link to v12: https://patch.msgid.link/20261221-b4-ntfs-delalloc-fixes-v12-0-a08e6c1855ee@proton.me

---
Ernest Borowski (22):
      iomap: punch out a run of clean blocks in one call
      iomap: add a helper to mark a range of a folio dirty
      ntfs: release delalloc reservations cut off by truncate
      ntfs: do not consume delalloc reservations when filling holes
      ntfs: keep delalloc reservations when a cluster allocation fails
      ntfs: release the delalloc reservations of an evicted inode
      ntfs: do not shift the cluster number of a delalloc run on split
      ntfs: punch out the delalloc reservation of a failed buffered write
      ntfs: zero new delalloc clusters even when writeback allocates them
      ntfs: zero the rest of a new cluster after a short buffered write
      ntfs: revalidate a buffered write's mapping after its clusters were allocated
      ntfs: do not subtract allocated delalloc clusters twice
      ntfs: zero a write fault's new cluster before the runlist shows it
      ntfs: allocate delalloc clusters at writeback only for dirty folios
      ntfs: keep the allocation of a named stream on the stream inode
      ntfs: write through the page cache when direct I/O hits a hole
      ntfs: zero a partly initialized cluster before raising initialized_size
      ntfs: check and reserve free clusters in one step
      ntfs: count the delalloc clusters of every attribute extent
      ntfs: zero delalloc clusters that a failure left partly filled
      ntfs: zero the clusters fallocate() adds before the runlist shows them
      ntfs: release delalloc reservations of a punched or collapsed range

 fs/iomap/buffered-io.c | 100 ++++--
 fs/ntfs/aops.c         |  12 +-
 fs/ntfs/attrib.c       | 285 ++++++++++++++--
 fs/ntfs/attrib.h       |   5 +-
 fs/ntfs/file.c         | 162 +++++++--
 fs/ntfs/inode.c        |  28 +-
 fs/ntfs/inode.h        |  18 +
 fs/ntfs/iomap.c        | 891 ++++++++++++++++++++++++++++++++++++++++---------
 fs/ntfs/iomap.h        |  15 +
 fs/ntfs/lcnalloc.c     |  92 +++--
 fs/ntfs/mft.c          |   7 +-
 fs/ntfs/runlist.c      |  22 +-
 fs/ntfs/super.c        |  48 ++-
 fs/ntfs/volume.h       |  30 +-
 include/linux/iomap.h  |   1 +
 15 files changed, 1405 insertions(+), 311 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261122-b4-ntfs-delalloc-fixes-5ba9d4e97353

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

