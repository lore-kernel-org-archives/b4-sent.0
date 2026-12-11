From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v9 00/18] ntfs: delayed allocation accounting and stale
 data fixes
Date: Fri, 11 Dec 2026 23:02:39 +0100
Message-Id: <20261211-b4-ntfs-delalloc-fixes-v9-0-989a44664d2d@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43QzU7DMAwH8FeZcibgfDRpOPEeiEMSO6xoa6emV
 EPT3p1kHKg6VXB0Yv/0ty8s09hRZs+7Cxtp7nI39KVwDzsW975/J95hqZkEaYSQkgfN+ylljnT
 wh8MQeerOlHkTvENNzqpGsTJ8Gun2UWZf337q/Bk+KE5Vqx3BZ+Jh9H3c16eKPt3kns5Tbdh3e
 RrGr1u0WVTozxSz4MDBSpMAI2lQL6dxmIb+8UisppjlktGbjCxMUk7HFoDiPaMWjIJNRhWmtRq
 V9iaJRGtG/zISxCajC0MNoknWgjB+zTRLZnuppjAiYmmzmGTENWOWTLvJmMI4QFTgWmeFWDP2f
 4ytacBqg6nxkO6WaheM2L5NWxgtSIaINoBzS+Z6vX4DnKEs5uACAAA=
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=18820;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=3mF+B43cqQ6iT7W0c3TeD9f2Dz7uu6+05KQfG6o/8bk=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyZYobMc49+nMr40O5Vd4vhtGize1jiHYEjvSdnl7935
 +qZd62ro5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABO5Z8nwP6vb42TJglSRD4Up
 pdZtayzqXgSfSo7ZqnuVi8fqvIhDLcM/G4f2p5IctTFtlmmsGWodX8+yTryTdvjrqr6CAycZm49
 wAQA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs did not give back its delayed allocation reservations
(vol->dirty_clusters) on several paths. Under a write, truncate and
punch-hole stress test on a 128 MiB volume, the free space statfs()
reports fell from 79 MB to zero in 80 seconds, and writes then failed
with ENOSPC, while $Bitmap stayed correct. The same paths let buffered
writes into holes show old disk contents.

What each patch does:

   1  iomap: pass each run of clean blocks to ->punch() in one call, so
      ntfs can release a cluster smaller than a folio
   2  iomap: add iomap_dirty_folio_range(), used by patch 10
   3  release the reservations that truncate cuts off
   4  do not consume reservations when fallocate(), direct I/O or
      page_mkwrite() fill a hole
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
patch 2 changes nothing. All patches are Cc stable. Patch 8 needs
patch 1 and patch 10 needs patch 2 in stable too.

Dependencies (each patch needs the ones to its left to apply and build):

  3 -> 6 -> 8 -> 9 -> 10   (8 also needs 1, 10 also needs 2)
  9 -> 11
  4 -> 5 -> 12
  5 -> 13
  10, 11 and 13 -> 14 -> 18
  12 and 14 -> 16
  7, 15 and 17 apply on their own.

The series applies to ntfs-next of
git://git.kernel.org/pub/scm/linux/kernel/git/linkinjeon/ntfs.git at
188f19c76d41 ("ntfs: reject invalid compression units in attribute
inodes"), not to master or linux-next. To get it:

  git fetch https://github.com/xerrni/linux.git ntfs-delalloc-fixes-v9
  git log --oneline 188f19c76d41..FETCH_HEAD

or run "b4 shazam" with this message's Message-ID on that ntfs-next
commit.

Patch 10 uses ntfs_zero_range_unkillable() from Zhan Xusheng's short
write fix [1], which is in ntfs-next.

Each bug has a reproducer that fails on ntfs-next and passes with this
series. The tests run in QEMU on Ubuntu 26.04, on a kernel with KASAN,
lockdep and UBSAN, with cluster sizes from 512 B to 64 KiB and ntfsck -n
after every case. With this series, 1149 of 1185 checks pass.
On ntfs-next, 968 of 1210 pass. Some tests report a different number
of checks when they fail, so the totals differ. The checks that still
fail with this series also fail on ntfs-next. The compressed write
fixes [2] and Zhan Xusheng's "ntfs: zero up to a page that a shared
mapping makes writable" [3] fix them (the latter fixes
the mkwrite_past_init test).

Zhan posted v6 [4] of that patch on 2026-12-11. It conflicts with
patch 17 in one iomap_zero_range() call, in the function
__ntfs_extend_initialized_size(). Zhan's v6 passes &did_zero instead
of NULL, and patch 17 makes the call also zero the rest of the cluster
that holds the old initialized size. If v6 lands first, I will rebase
this series on top of it.

Patch 6 of the compressed write fixes [2] replaces ntfs_rl_punch_hole(),
which patch 8 calls, with ntfs_rl_punch_hole_keep_dst(), which leaves
the old runlist to its caller. Whichever series lands second has
to update the ntfs_rl_punch_hole() call that patch 8 adds.
If the compressed write fixes land first, I will rebase this series.

  tests:                    https://github.com/xerrni/linux-ntfs
  ntfs-next:                https://github.com/xerrni/linux-ntfs/actions/runs/48853893974
  ntfs-next + this series:  https://github.com/xerrni/linux-ntfs/actions/runs/48853886121

[1] https://lore.kernel.org/all/20261127031053.3695758-1-zhanxusheng1024@gmail.com/
[2] https://lore.kernel.org/all/20261211-b4-ntfs-compress-fix-v2-0-58a968045aa7@proton.me/
[3] https://lore.kernel.org/all/20261208034021.349671-1-zhanxusheng1024@gmail.com/
[4] https://lore.kernel.org/all/20261211072853.1659836-1-zhanxusheng1024@gmail.com/

---
Changes in v9:
- Rebased onto ntfs-next 188f19c76d41, which now has the end-of-file
  folio zeroing, the slab cache name and the sparse compression unit
  fixes.
- Patch 8: only a mapping made out of a hole gets IOMAP_F_NEW, and
  the punch walks the runlist once instead of searching it from
  the start for every run.
- Patch 10: the zeroing of a new cluster's edges in ->iomap_begin() can
  no longer leave a delalloc cluster zeroed in part. A fatal signal
  no longer stops it, and when it still fails, for example with -ENOMEM,
  the zeroed folios are dropped so that the whole cluster is punched
  out. Before, a later write into that cluster left its unzeroed parts
  with old disk data. New test: delalloc_edge_zero_abort.
- Patch 11: the runlist lookup hint is read and stored with READ_ONCE()
  and WRITE_ONCE(). Baolin's Reviewed-by from v4 is dropped, since
  the patch has changed since then.
- Patch 15: i_blocks stays as it is when shrinking a sparse
  or compressed file frees no clusters.
- Patch 16: IOCB_DIRECT is set again after the buffered fallback,
  so the rollback of a failed write still writes back what it zeroes.
- Patch 18: the allocator counts the clusters it took once, after
  the bitmap search, instead of taking cluster_count_lock for each
  cluster. A reservation made during the search no longer counts those
  clusters as used twice.
- Left unchanged after the v8 review, as costs on uncommon paths rather
  than bugs: the runlist walk at eviction, the exclusive invalidate_lock
  in ->iomap_begin(), the zeroout under the runlist lock, the per-folio
  size_lock in ->put_folio() and the zeroing of sub-cluster appends (see
  v7).
- From the v8 review, the compressed write path that passes is_dealloc
  to ntfs_cluster_alloc() is fixed by patch 4 of [2].
- Link to v8: https://patch.msgid.link/20261211-b4-ntfs-delalloc-fixes-v8-0-41e2bcd7b099@proton.me

Changes in v8:
- Rebased onto ntfs-next 4c99144c5e44 ("ntfs: fix mrec_lock recursion
  in resident buffered writes"). Non-resident buffered writes get their
  own ->iomap_end() again, ntfs_buffered_write_iomap_end(),
  for the reservation release and zeroing of patches 8, 10 and 14.
  Resident writes keep the locking in ->get_folio() and ->put_folio(),
  and ntfs_write_iomap_end() is unchanged. ntfs_file_buffered_write()
  selects the write operations of patch 14 for non-resident files, and
  the buffered fallback of patch 16 now calls
  ntfs_file_buffered_write().
- Patch 11: the delalloc read mapping that iomap_zero_range() uses now
  carries a validity cookie, so the zeroing is retried if writeback
  allocates the cluster and reclaim drops the folio in the meantime.
- Patch 14: within each ->writepages() call, writeback now remembers
  the end of the dirty folios it already scanned, so a file written into
  fragmented free space is not scanned again for each extent. Writeback
  of a file with 15104 extents took 2450 ms before and 650 ms after,
  the same as without the scan. The scan bound is now computed in u64.
  On 64-bit, min_t(loff_t, ..., ULONG_MAX) turned ULONG_MAX into -1,
  which became ULONG_MAX again in the pgoff_t it was stored in,
  so the scan had no bound.
- Patch 16: a NOWAIT direct write now returns -EAGAIN before it submits
  any I/O if part of its range is not allocated, instead of first
  writing up to the first hole. The buffered fallback invalidates
  the edge pages it wrote back.
- New patch 18: check free clusters and reserve them in one step, under
  a new spinlock, so that two writes cannot both reserve the same free
  clusters (reported by Baolin Liu). New reproducer:
  delalloc_reserve_race.
- The dependency list above was recomputed after the rebase. Patches 12
  and 13 now need patch 5, and patch 14 needs 10, 11 and 13.
- Link to v7: https://patch.msgid.link/20261208-b4-ntfs-delalloc-fixes-v7-0-10746df5a0fa@proton.me

Changes in v7:
- Patch 1: keep iomap_write_delalloc_ifs_punch() for the case with
  per-block state, using Christoph's rewrite. The commit messages
  of patches 1 and 2 no longer name the later patches that depend
  on them; the cover letter lists those instead (Christoph).
- Patch 10: the commit message no longer names later patches.
- Patch 12: also subtract the clusters from i_dealloc_clusters when
  an allocation can neither be written to the mapping pairs nor rolled
  back.
- Patch 14: only the copy step of a buffered write advances the start
  of its uncopied range, not the zeroing that ->iomap_begin() does
  before the copy. Previously, zeroing the first folio of a 64 KiB
  cluster emptied the range. As a result, writeback could allocate
  the cluster before its other folios were zeroed, and ->iomap_valid()
  skipped a cluster that a write fault had allocated. Also keep the page
  index of the dirty folio scan from wrapping on 32-bit systems.
- Patch 15: the Fixes tag now names 48996054b706, which added writes
  to named streams.
- Patch 16: the buffered fallback of a direct write now uses
  direct_write_fallback(). If the buffered fallback fails, the bytes
  direct I/O already wrote are still reported. The fallback also writes
  back the correct range, including the parts of the edge clusters that
  were zeroed in the page cache. A NOWAIT write gets -EAGAIN at a hole.
- New patch 17: when a write starts at or below the initialized size and
  ends past it, zero the rest of the cluster that contains the old
  initialized size. New reproducer: init_extend_stale.
- Link to v6: https://patch.msgid.link/20261208-b4-ntfs-delalloc-fixes-v6-0-90dd30989711@proton.me

Changes in v6:
- The three patches of the former part 2 join the series as 12, 15 and
  16.  v5's patches 12 and 13 are now 13 and 14.
- Patch 6: release the reservations at eviction without taking
  the runlist lock. Taking it there made lockdep report a circular
  dependency with memory reclaim. Dropped Baolin Liu's Reviewed-by.
- Patch 8: round the kept allocation size up to a cluster.
- Patch 8: when the rollback cannot zero the rest of the write
  or restore the initialized size, also punch out the write's delalloc
  clusters past the new initialized size. New reproducer:
  delalloc_rollback_failure.
- Patch 10: no signed overflow near the maximum file size.
- Patch 12 subtracts allocated clusters from i_dealloc_clusters only
  where the runlist is not recounted, so write faults (patch 13)
  no longer subtract them twice.
- Patch 14: a short copy that stops inside a cluster leaves
  the cluster's other blocks clean, and writeback allocated the cluster
  without zeroing it whenever the cluster was larger than a block
  (reported by Baolin Liu). Writeback now maps that cluster on its own
  and zeroes it on disk before the runlist shows it. It also stops
  a mapping before the cluster being copied into, at every cluster size.
  New reproducer: short_copy_wb_drop.
- Patch 14: check the uncopied range again under the runlist lock before
  allocating; map allocated runs whole again; computing the 16 MiB limit
  can no longer overflow; ->iomap_valid() ignores the clusters already
  copied; drop an unused include.
- Link to v5: https://patch.msgid.link/20261204-b4-ntfs-delalloc-fixes-v5-0-1cd0267df2cd@proton.me

Changes in v5:
- Patch 1: also leave the clean blocks at the end of the scanned part
  of a folio to the next punch. v4 split a clean 1 KiB cluster at EOF
  into two ->punch() calls, so a failed or short write next to EOF kept
  one cluster reserved. New reproducer: delalloc_leak_edges.
- Patch 8: when a failed write's rollback keeps the allocation
  for a FALLOC_FL_KEEP_SIZE preallocation, also punch out the write's
  delalloc clusters past the new size. New reproducer:
  delalloc_leak_edges.
- Patch 10: while the rest of the cluster is still delalloc, zero
  it instead of dirtying the cached folios as they are (Hyunchul).
- New patches 12 and 13, moved here from part 2. They close the stale
  data window that patch 10 leaves when writeback or a write fault
  allocates a cluster during a short copy. New reproducer:
  killed_short_write_wb.
- Patch 13 rather than Baolin Liu's "ntfs: limit writeback allocation
  to the dirty range" [2], which fixes the same bug: with 64 KiB
  clusters fsync() of 384 MiB takes 110-120 ms with patch 13 and
  242-260 ms with [2], 3 runs each [3].
- Dropped Baolin Liu's Reviewed-by from patches 1, 8 and 10, whose code
  changed.
- fstests on XFS and ext4 still give the same results with and without
  patches 1 and 2:
    https://github.com/xerrni/linux-ntfs/actions/runs/47041482649
    https://github.com/xerrni/linux-ntfs/actions/runs/47041496050
- Rebased onto ntfs-next 94ebffe9b5d7. ntfs-next was rebased after v4,
  so v4's base is gone from it (Christoph).
- Link to v4: https://patch.msgid.link/20261201-b4-ntfs-delalloc-fixes-v4-0-e5dd6f77016a@proton.me

Changes in v4:
- Patch 10: when zeroing the rest of the cluster fails, also record
  the error with mapping_set_error(), so that fsync() reports it (Baolin
  Liu). New reproducer: delalloc_tail_zero_failure.
- Patch 10: use ntfs_zero_range_unkillable() from [1] instead
  of a second copy of it, with the lockdep check of the invalidate lock
  that the copy had.
- Rebased onto ntfs-next 329758f9d73b, which adds [1], with
  no conflicts.
- Link to v3: https://patch.msgid.link/20261130-b4-ntfs-delalloc-fixes-v3-0-874d34a6f1fe@proton.me

Changes in v3:
- Patch 1: split an overlong line by storing the punch start in a local
  variable (Christoph).
- Patch 2: iomap_dirty_folio() now calls the same helper
  as iomap_dirty_folio_range() instead of duplicating its code;
  iomap_dirty_folio() still passes the mapping argument it receives,
  since ->dirty_folio can run without the folio lock (Christoph).
- Rebased onto ntfs-next 0d9dc4ba9089, which is based on v7.4-rc4, with
  no conflicts. The new base includes 6fe08320c3 ("iomap: don't punch
  delalloc under a dirty EOF block"), which touches the same function
  as patch 1; that commit does not affect ntfs, since ntfs's ->punch()
  keeps every partly punched cluster.
- The tests ran on ntfs-next 1975aab5bdb0, which differs from the new
  base only by f11d0178f3 ("ntfs: avoid lock inversion when stream base
  is the containing directory").
- fstests on XFS and ext4 (buffered_iomap) with 1k and 4k blocks give
  the same results with and without patches 1 and 2: XFS passes 156 (1k)
  and 158 (4k) tests, ext4 passes 97 (1k) and 99 (4k). The only failure
  is generic/223 on ext4 with both block sizes, which also fails without
  the patches.
- [1] now points to v12 of Zhan Xusheng's short write fix.
- Link to v2: https://patch.msgid.link/20261124-b4-ntfs-delalloc-fixes-v2-0-f394c800ec03@proton.me

Changes in v2:
- New patch 1 (iomap): one ->punch() call per run of clean blocks,
  so that 1 KiB and 2 KiB clusters of a dirty folio are released after
  a failed or short write (Hyunchul).
- New patch 2 (iomap) and patch 10 (was 7): after a short copy, dirty
  only the rest of the cluster, so the clusters the write did not reach
  in the same folio are still released.
- New patch 5, moved here from part 2: keep the reservations when
  a cluster allocation fails, instead of resetting every file's
  reservation or leaving a delalloc run with none (Hyunchul's question
  on v1 patch 1).
- New patch 11: revalidate the delalloc mapping when a write fault
  or writeback allocated its clusters during the copy, instead
  of zeroing data written through a shared mapping (Hyunchul).
- Patches 3-4 and 6-9 are v1 patches 1-6, unchanged.
- Cc the iomap maintainers and lists for patches 1 and 2.
- Link to v1: https://patch.msgid.link/20261122-b4-ntfs-delalloc-fixes-v1-0-0726f0dce403@proton.me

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

 fs/iomap/buffered-io.c |  97 ++++---
 fs/ntfs/aops.c         |  12 +-
 fs/ntfs/attrib.c       | 244 ++++++++++++++--
 fs/ntfs/attrib.h       |   6 +-
 fs/ntfs/file.c         |  94 ++++--
 fs/ntfs/inode.c        |  28 +-
 fs/ntfs/inode.h        |   9 +
 fs/ntfs/iomap.c        | 764 +++++++++++++++++++++++++++++++++++++++++--------
 fs/ntfs/iomap.h        |  15 +
 fs/ntfs/lcnalloc.c     |  47 ++-
 fs/ntfs/mft.c          |   7 +-
 fs/ntfs/runlist.c      |  13 +-
 fs/ntfs/super.c        |  48 +++-
 fs/ntfs/volume.h       |  43 ++-
 include/linux/iomap.h  |   1 +
 15 files changed, 1180 insertions(+), 248 deletions(-)
---
base-commit: 188f19c76d418eae9e2f6064ec24f91fbf9aa786
change-id: 20261122-b4-ntfs-delalloc-fixes-5ba9d4e97353

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

