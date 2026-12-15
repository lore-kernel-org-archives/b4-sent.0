From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v10 00/18] ntfs: delayed allocation accounting and stale
 data fixes
Date: Tue, 15 Dec 2026 02:13:06 +0100
Message-Id: <20261215-b4-ntfs-delalloc-fixes-v10-0-0ddc527ea7b8@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43QzU7DMAwH8FdBORNwPpo0nHgPxCGJHVY02qkp1
 dC0dycZB0qnih3j2D/97RPLNHaU2dPdiY00d7kb+vIQcH/H4s73b8Q7LAUmQRohpORB835KmSP
 t/X4/RJ66I2XeBO9Qk7OqUawMH0a6fJTZl9efd/4M7xSnqtWO4DPxMPo+7mqpoo8XuafjVBt2X
 Z6G8euSbRYV+jfFLDhwsNIkwEga1PNhHKahf/ggVlPMcsnoTUYWJimnYwtA8ZpRC0bBJqMK01q
 NSnuTRKI1o38ZCWKT0YWhBtEka0EYv2aaJbO9VFMYEbG0WUwy4poxS6bdZExhHCAqcK2zQqwZe
 xtjaxqw2mBqPKSrpdoFI7Zv0xZGC5Ihog3g3JpxtzGuLtU6r7UxGuWf25zP52+5Ogz2KAMAAA=
 =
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=6767;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=oxWvr9YE3SdU91mA0Lq1Z52cMzCZeeXaZTUnCL7Oh24=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyFKcr/Ekot38hEFcs8u/D0/7eSNWvTjj7dWulab3tXf
 naLe5ZXRykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACay9wnDb5YNm17PuccqLnBd
 IupVRP7bqZ8CPDZkNbxevPyTQcH6jAKG/65ueg0r2gv9NDfWeb8RO5DZaPQiX/Bn9NxjL9+vrXe
 8wgsA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs does not give back its delayed allocation reservations
(vol->dirty_clusters) on several paths. Under a write, truncate and
punch-hole stress test on a 128 MiB volume, the free space that statfs()
reports falls from 79 MB to zero in 80 seconds, and writes then fail
with ENOSPC while $Bitmap is correct. Buffered writes, write faults and
direct I/O into holes can also show old disk contents.

What each patch does:

   1  iomap: pass each run of clean blocks to ->punch() in one call, so
      ntfs can release a cluster smaller than a folio
   2  iomap: add iomap_dirty_folio_range(), used by patch 10
   3  release the reservations that truncate cuts off
   4  do not consume reservations when fallocate(), direct I/O or
      page_mkwrite() fills a hole
   5  keep the reservations when a cluster allocation fails
   6  release the reservations of an evicted inode or removed stream
   7  do not turn a delalloc run into real clusters when it is split
   8  punch out the clusters a failed buffered write did not use
   9  keep zeroing a new cluster's edges when writeback allocates it
  10  zero the rest of a new cluster after a short copy
  11  read, do not zero, blocks whose cluster a write fault or
      writeback allocated during the copy
  12  do not subtract allocated delalloc clusters from st_blocks twice
  13  zero a write fault's new cluster before the runlist shows it
  14  at writeback, allocate only the clusters of dirty folios, and zero
      a cluster that a short copy left partly written
  15  keep the allocation of a named stream on the stream inode
  16  write through the page cache when direct I/O hits a hole
  17  zero a partly initialized cluster before a write raises
      initialized_size over it
  18  check and reserve free clusters in one step, so that two writes
      cannot both reserve the same free clusters

For XFS and ext4, patch 1 only means fewer ->punch() calls, and
patch 2 changes nothing. All patches are Cc stable, where patch 8 also
needs patch 1 and patch 10 needs patch 2. Patches 7, 15 and 17 apply
on their own; the other ntfs patches need earlier ones.

The series applies to ntfs-next b327e561ac1e:

  git fetch https://github.com/xerrni/linux.git ntfs-delalloc-fixes-v10

Each bug has a reproducer in linux-ntfs that fails on ntfs-next and
passes with this series, run in QEMU with KASAN, lockdep and UBSAN,
clusters from 512 B to 64 KiB and ntfsck after every case.
1153 of 1187 checks pass, against 968 of 1210 on ntfs-next 188f19c76d41,
two commits before the base (some tests stop early when they fail,
so the totals differ). The rest fail on ntfs-next too and are fixed
by the compressed write fixes [1] and Zhan Xusheng's page_mkwrite patch
[2].

Three series overlap with this one. Zhan's v8 [2] changes the same
iomap_zero_range() call in __ntfs_extend_initialized_size() as patch 17,
and patch 8 of [1] removes ntfs_rl_punch_hole(), which patch 8 here
calls. Baolin Liu's large folio v2 [3] changes the cluster accounting
of patches 5 and 18. I will rebase on whichever lands first.

  tests:                    https://github.com/xerrni/linux-ntfs
  ntfs-next:                https://github.com/xerrni/linux-ntfs/actions/runs/48853893974
  ntfs-next + this series:  https://github.com/xerrni/linux-ntfs/actions/runs/49188022589

[1] https://lore.kernel.org/all/20261215-b4-ntfs-compress-fix-v4-0-e1a889d07151@proton.me/
[2] https://lore.kernel.org/all/20261214080449.2666374-1-zhanxusheng1024@gmail.com/
[3] https://lore.kernel.org/all/20261214072818.1026045-1-baolin.liu@linux.dev/

---
Changes in v10:
- Rebased onto ntfs-next b327e561ac1e, with no conflicts.
- Patch 10: when zeroing the edge of a new cluster fails
  in ->iomap_begin(), drop only the folios of that cluster, and only
  when the failure is below the initialized size. v9 dropped the folios
  of the whole mapping. Writeback could have allocated another cluster
  of the mapping by then, and the dropped dirty folios were the only
  copy of that cluster's zeroes.
- Patch 16: return -ENOTBLK at a hole without checking IOMAP_NOWAIT
  again. A NOWAIT write has already returned -EAGAIN there (Baolin Liu).
- Patch 18: one helper, ntfs_take_reserved_clusters(), instead of two
  nearly identical ones (Baolin Liu). It never lets dirty_clusters
  go below zero.
- The other patches are unchanged.
- fallocate() also maps new clusters before it zeroes them (Baolin Liu).
  A separate patch on top of this series will fix that.
- Link to v9: https://patch.msgid.link/20261211-b4-ntfs-delalloc-fixes-v9-0-989a44664d2d@proton.me

---
Ernest Borowski (18):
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

 fs/iomap/buffered-io.c |  97 +++---
 fs/ntfs/aops.c         |  12 +-
 fs/ntfs/attrib.c       | 244 +++++++++++++--
 fs/ntfs/attrib.h       |   6 +-
 fs/ntfs/file.c         |  94 ++++--
 fs/ntfs/inode.c        |  28 +-
 fs/ntfs/inode.h        |   9 +
 fs/ntfs/iomap.c        | 815 ++++++++++++++++++++++++++++++++++++++++---------
 fs/ntfs/iomap.h        |  15 +
 fs/ntfs/lcnalloc.c     |  45 ++-
 fs/ntfs/mft.c          |   7 +-
 fs/ntfs/runlist.c      |  13 +-
 fs/ntfs/super.c        |  48 ++-
 fs/ntfs/volume.h       |  30 +-
 include/linux/iomap.h  |   1 +
 15 files changed, 1193 insertions(+), 271 deletions(-)
---
base-commit: b327e561ac1e6a63d6a718ea05534089d68a1534
change-id: 20261122-b4-ntfs-delalloc-fixes-5ba9d4e97353

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

