From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v14 00/23] ntfs: delayed allocation accounting and stale
 data fixes
Date: Tue, 22 Dec 2026 17:40:25 +0100
Message-Id: <20261222-b4-ntfs-delalloc-fixes-v14-0-bd44bfa84fa7@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43TS27cMAwG4KsEXlcJKVGvrnqPIAs9qIyLqR3Y7
 iBFMHevNFnUteF2lpKoD6Tw66Obeep57r4+fHQTX/q5H4e6QPry0KVTGF5Z9LludBKkQZRSRBL
 DUmaR+RzO5zGJ0r/zLHQMPhN7q7Tq6uW3iW8H9e7zy+d6/hm/c1qa1ipimFnEKQzp1LYa+nSTB
 35fWsGpn5dx+nXr7YIN+m8XFxQgwEpTICcmUN/epnEZh8cf3LUuLnLN0CEjK1OUp+QAOO0ZtWI
 UHDKqMs5SVhRMwcJbhv4wEvCQocqwztkUawFN2DJ6zRwPpSuDKdcym4tMecuYNeMOGVMZDzkr8
 M5bxC1j72Ns6wYsmVx0gLIbyq0YPH4bVxlCljFlG8H7LePvY3wbyvlAZAxluXsbhLWjj/MHLYA
 5Jy0tBxvdDloFWcrjhrAlOZKlEqWWpdAOkndCLcsBHJuETmvehRDVGvrH12pprkjSXMgG+utTX
 K/X3zSzZmBMBAAA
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=6791;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=9BtnvjSYzaZoY0ovxRXUWKjLr2OQqJA4vBc69y3jBVI=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5b+OXnbn+3mH7Vr2fMHtyhO2u9+U3XOZ32zzCp83j
 5h/O5Vf7ShlYRDjYpAVU2Tp+H8jxCfk26dlcVp9MHNYmUCGMHBxCsBE5txi+MN9JMYwx9E2TUpA
 9jZLQHtmUdaxEn1TrXgNppsss5gbZzEybDhl3hjfJOi2fRvD7aKmi8u2LOVaLnSK1/nNRntt3ng
 tPgA=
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
  3-9, 13, 16, 19, 20,
  23                     reservations, delalloc runs and st_blocks
  10, 11, 14, 15, 17,
  18, 21, 22             old disk contents
  12                     a store through a mapping that a write loses

The series applies to ntfs-next 2b1076d0909:

  git fetch https://github.com/xerrni/linux.git ntfs-delalloc-fixes-v14

With KASAN, lockdep and UBSAN, 1345 of 1503 checks of the linux-ntfs
tests [4] pass [5]. The other failures also happen without this series,
56 of them in one readdir test. The compressed write fixes [1],
the page_mkwrite patch [2], the readdir fixes in [6], patch 1 of [3] and
a patch that I will send on top of this series address them. That patch
covers fallocated space: until a write reaches a cluster there, or a
direct write one that is only partly initialized, reads see its old
contents. Also still open: a direct read can meet a cluster that a write
fault has just allocated, before writeback fills it.

Writeback now allocates and zeroes one cluster at a time where a write
is still copying. Two benchmarks that start writeback after 1 or 4 MiB
of dirty data take 1.1 to 1.2 times as long.

Hongling Zeng's size handling series [7] should go in first. A read
mapping can reach past its run when initialized_size grows meanwhile.
Its patches 2 and 3 fix that, and patch 17 here lets page faults meet
it. It conflicts with this series in three files, Baolin Liu's large
folio v3 [3] in five. The compressed write series [1] and the readdir
series [6] conflict in one place each. Together with [1] this one does
not build, since each of the two replaces or renames a function that
the other calls. I will rebase on what lands first.

[1] https://lore.kernel.org/all/20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me/
[2] https://lore.kernel.org/all/20261214080449.2666374-1-zhanxusheng1024@gmail.com/
[3] https://lore.kernel.org/all/20261221100654.1774911-1-baolin.liu@linux.dev/
[4] https://github.com/xerrni/linux-ntfs
[5] https://github.com/xerrni/linux-ntfs/actions/runs/51100532016
[6] https://lore.kernel.org/all/20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me/
[7] https://lore.kernel.org/all/20261222060504.1385651-1-zenghongling@kylinos.cn/

---
Changes in v14:
- Patch 2: clear PG_reclaim, as folio_mark_dirty() does (Christoph).
- New patch 3: LCN -1 on disk is a hole, not a delalloc run. The later
  patches have moved by one.
- Patch 8: merge delalloc runs that a collapse brings together.
- Patch 9: do not read the whole runlist after a failed write, and drop
  whole runs without allocating memory.
- Patch 10: take the invalidate lock only for partial clusters.
- Patch 14: do not zero the last cluster on disk when the page has all
  of it.
- Patch 17: keep the part of a direct write past the end of the file
  direct, refuse misaligned buffers also over a hole, and raise i_size
  before zeroing when an append falls back to the page cache. Check
  the range of a NOWAIT write only once.
- Patch 15: half the size. Only keep writeback away from what the write
  in progress has not copied, instead of looking for dirty folios.
- Patch 18: zero less for small appends, and nothing for direct writes
  into an allocated cluster. Small direct writes into fallocated space
  were twice as slow in v13.
- Patch 21: smaller, and after a failed writeback only writes below
  the failed cluster still go to the disk twice.
- Patch 22: do not lose the clusters of a named stream when fallocate()
  fails halfway.
- Drop Baolin's Reviewed-by from 8 and 10, whose code changed.
- Link to v13: https://patch.msgid.link/20261222-b4-ntfs-delalloc-fixes-v13-0-6c1c5ef47a43@proton.me

---
Ernest Borowski (23):
      iomap: punch out a run of clean blocks in one call
      iomap: add a helper to mark a range of a folio dirty
      ntfs: do not take a run at LCN -1 on disk for a delalloc run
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

 fs/iomap/buffered-io.c | 103 +++++---
 fs/ntfs/aops.c         |  10 +-
 fs/ntfs/attrib.c       | 302 +++++++++++++++++++---
 fs/ntfs/attrib.h       |   5 +-
 fs/ntfs/file.c         | 227 +++++++++++++---
 fs/ntfs/inode.c        |  59 ++++-
 fs/ntfs/inode.h        |  16 +-
 fs/ntfs/iomap.c        | 690 +++++++++++++++++++++++++++++++++++++++----------
 fs/ntfs/iomap.h        |   3 +
 fs/ntfs/lcnalloc.c     |  92 +++++--
 fs/ntfs/mft.c          |   7 +-
 fs/ntfs/runlist.c      |  63 +++--
 fs/ntfs/runlist.h      |   5 +-
 fs/ntfs/super.c        |  51 ++--
 fs/ntfs/volume.h       |  42 ++-
 include/linux/iomap.h  |   1 +
 16 files changed, 1338 insertions(+), 338 deletions(-)
---
base-commit: 2b1076d090983d56320f6054f2b6c2141997429a
change-id: 20261122-b4-ntfs-delalloc-fixes-5ba9d4e97353

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

