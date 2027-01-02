From: Thomas Meng <txm20@cantab.ac.uk>
Subject: [PATCH 0/9] xfs: don't let I/O use the old blocks of a CoW after
 they are freed
Date: Sat, 02 Jan 2027 13:18:32 +0000
Message-Id: <20270102-xfs-cow-freed-blocks-v1-0-19cd3a306c5c@cantab.ac.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIACn5OGsC/yXMQQrCQAxG4auUrA1MR9TiVcSFmf7RqHRkUrVQe
 ndHXX6L92ZyFIPTvpmp4GVueahoVw2ly2k4g62vphjiLrQh8qTOKb9ZC9Cz3HO6Oeu2U1lLB9k
 I1fRRoDb9tofj3/6UK9L4fdGyfAA85hpieAAAAA==
X-Change-ID: 20270102-xfs-cow-freed-blocks-f68fb3b8eb5b
To: Carlos Maiolino <cem@kernel.org>
Cc: "Darrick J. Wong" <djwong@kernel.org>, Christoph Hellwig <hch@lst.de>, 
 John Garry <john.garry@linux.dev>, Eddie Susalla <ejsusalla@gmail.com>, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 Willy Tarreau <w@1wt.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798895917; l=9682;
 i=txm20@cantab.ac.uk; s=xfs-series; h=from:subject:message-id;
 bh=BqVTKU4Bc2CiWlK/VM8rxVpGw3HzYbV2B8BhIy3t458=;
 b=Y1zrny5nolXN5X45hej8FZCB0b6cqtmU+UMWM4K77kvOLk3PNbwp7boXNsPVVRsEH51Ar1dSn
 6qNo/ORpFNzDBWJc/8gveLvZAUuX7aYdqZkvctA+MvJsGGQKJlp8ZtW
X-Developer-Key: i=txm20@cantab.ac.uk; a=ed25519;
 pk=o3aPPy28tuG4WyITSANXyCc/wwDcWQ5hSlgPJwdntVk=
X-Endpoint-Received: by B4 Relay for txm20@cantab.ac.uk/xfs-series with auth_id=2094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

I/O looks up its blocks under the ILOCK, but uses them after it has
dropped the lock. That is why truncate, fallocate, reflink and
exchange-range keep everybody out and wait for i_dio_count before they
take blocks away from a file.

The end of a CoW doesn't. xfs_reflink_end_cow() remaps the new blocks and
drops the reference to the old ones. If there is no other reference, they
are freed, even if I/O that has looked them up is still in flight. By the
time it gets to the disk, the blocks can belong to another file.

xfs_reflink_end_cow() can't just wait for i_dio_count, because it runs in
the completion of direct I/O, and in writeback that direct I/O can wait
for. So this is what the series does:

Patch 1 is for a separate bug that turned up on the way: a buffered write
can bring back what was in a CoW block before it was allocated.

Patches 2 and 3 are about direct writes to reflink files. They only write
in place if the block isn't shared and the CoW fork has no extent for it.
So it is enough if nobody adds a staging extent over a block that isn't
shared while other direct I/O is in flight. Such staging extents come from
the CoW extent size hint (patch 3). Patch 2 fixes a case in which a direct
write goes past a staging extent without noticing it.

Patches 4 and 5 are about CoW-based atomic writes. They replace blocks even
if these aren't shared, and also in files without the reflink flag, where
other direct writes never look at the CoW fork. Now they keep out all
other I/O until they are done (patch 4), and writeback doesn't use what
they leave in the CoW fork of such files (patch 5).

Patches 6 and 7 are about reads of reflink files, direct ones and those for
the page cache. They also use shared blocks, and after a CoW the other
owner can free these or overwrite them in place at any time. So a CoW now
waits for the reads of its range that have been submitted, and the others
look up their blocks again.

Patch 8 is about CoW-based atomic writes again, but not about freed blocks.
If a page of their range is dirtied through a mapping in the meantime,
writeback can use some of the new blocks, and then only a part of the write
is done. So far, the next fsync() has noticed many of these cases. After
patch 4 it wouldn't any more, so now such a write is done again.

Patch 9 is about failed writeback. It frees the staging extents that it
used, even if a direct write is still writing to them.

Other patches on the list:

  - "xfs: protect direct-I/O mappings during CoW" by Eddie Susalla [1] is
    about the same problem with direct I/O. We found it independently. I
    had reported it to the maintainers in private on 1 January. Eddie's
    series makes the end of a CoW wait for all direct I/O to the file, on
    every file system with reflink=1. Apart from atomic writes, this one
    only waits for reads of the same range, and only in reflink files. It
    also covers reads for the page cache.
  - "xfs: fix stale data and lost mmap writes after a direct write beyond
    EOF" by Karim Al Houssam al Jobeily [2] conflicts with patch 4 in
    xfs_file.c. Be careful when merging the two: both take the MMAPLOCK in
    the completion of a direct write, so a CoW-based atomic write beyond
    EOF would take it twice.
  - "xfs: bounce direct reads up front if XFS can't verify the data" by
    James Sawyer conflicts with patch 6. It relies on direct reads only
    using ioends if the device needs stable pages, which isn't true any
    more after patch 6. The check would have to move to
    xfs_ioend_submit_read_bio().
  - "xfs: revalidate COW mappings before writing back the next folio" by
    Fedor Korotkov and Kyle Zeng is about writeback that uses a CoW mapping
    for too long. This series doesn't fix that, so both are needed. They
    apply together, and the tests that I ran with both of them pass.

I can rebase if any of these goes in first.

Costs. The numbers are I/Os per second in an emulated VM with one CPU and
a disk that takes 100 us for each request and can't do atomic writes by
itself. So please only look at the differences:

                                                      before   after
  File that was never cloned:
    16 KB writes, 16 in flight                         40594   40600
    atomic 16 KB writes, one at a time                  2656    2650
      16 in flight                                      3672    2686
      8 threads                                         3074    2382
      one at a time, next to 4 KB reads                 1532    1309
        these reads, 16 in flight                      43080   27482
      one at a time, next to other 16 KB writes         1558    1872
        these other writes, 16 in flight               22318    3231
  Clone that shares its blocks:
    4 KB writes, 16 in flight                           2699    2624
    4 KB reads, one at a time                           8835    8743
      16 in flight                                     78510   70108
      io_uring, in batches of 16                       91106   78730
    1 MB reads, 16 in flight                            1250    1249

  - CoW-based atomic writes now run one at a time, and all other reads and
    writes of the same file wait for them. Atomic writes that the disk can
    do by itself (stx_atomic_write_unit_max_opt) can still run in parallel.
  - Reads of reflink files take i_ioend_lock twice, don't use the fast path
    for small reads, and aren't plugged or polled.
  - A CoW has to wait for reads of the same range that are in flight.
  - The CoW extent size hint doesn't cover holes and blocks that aren't
    shared any more while there is direct I/O in flight, so some files end
    up with more extents. The worst case I measured is a 32 MB clone in
    which every second 64 KB is a hole. After rewriting it in random 4 KB
    steps with direct I/O it has 4401 extents instead of 860. If all of it
    is shared, there is no difference.

Not covered:

  - Zoned devices and DAX. They need their own solution.
  - Atomic writes that the disk can do by itself can still be torn in the
    way that patch 8 is about, if the blocks are shared.
  - Stable kernels that don't use ioends for reads yet need a different
    version of patches 6 and 7. I can prepare one if this is the right
    direction.

The series is based on mainline f69035c81d74. fs/xfs and fs/iomap are still
the same in 4282ca8931bb. The for-next branch of XFS doesn't have the iomap
changes yet that patches 6 and 7 build on.

Testing, all in emulated x86-64 VMs:

  - The problem that each patch is about was reproduced on f69035c81d74,
    and is gone with the series. The maintainers have a reproducer. I also
    have two tests for fstests, which I'll post when fixed kernels are out.
  - Each patch builds without warnings.

Patch 9 is the newest one. These tests were done before it was added, so
only with patches 1 to 8:

  - The same reproducers with XFS_DEBUG, KASAN and lockdep, which report
    nothing.
  - fstests with XFS_DEBUG: 166 tests for CoW, direct and asynchronous I/O
    and atomic writes. 161 pass, and 5 can't run in these VMs. The atomic
    write tests ran on a normal virtual disk and on a simulated SCSI disk
    that does atomic writes by itself.
  - Power cut under load: no synced data is lost, no atomic write is torn,
    and xfs_repair finds nothing.
  - Builds with W=1, as a module, and for 32-bit x86.

Not tested: real hardware. Zoned devices and DAX only with a stress test,
realtime devices only with that and some of the reproducers.

AI assistance: A Claude model (Anthropic) wrote the patches, the tests and
this text, with human assistance. It was asked to produce the patches, to
reproduce the problems in VMs, and to run the tests. Separate sessions of
it reviewed the patches. I have read the patches and this text, and I ran
the reproducer on a kernel without the fix and on one with it.

[1] https://lore.kernel.org/linux-xfs/20270102052739.343755-1-ejsusalla@gmail.com/
[2] https://lore.kernel.org/linux-xfs/20270102101244.533969-1-karimjobeily@gmail.com/

---
Thomas Meng (9):
      xfs: zero the rest of blocks that only exist in the CoW fork
      xfs: don't write over CoW fork extents in place beyond EOF
      xfs: don't preallocate CoW blocks over blocks that direct I/O writes to
      xfs: keep out other direct I/O during a CoW-based atomic write
      xfs: don't use the CoW fork for writeback to non-reflink files
      xfs: wait for direct reads before CoW replaces their blocks
      xfs: wait for page cache reads before CoW replaces their blocks
      xfs: redo CoW-based atomic writes if writeback has used their blocks
      xfs: don't cancel CoW extents that direct I/O might be writing to

 fs/xfs/libxfs/xfs_bmap.c |   4 +-
 fs/xfs/libxfs/xfs_bmap.h |   6 +-
 fs/xfs/xfs_aops.c        |  24 +++-
 fs/xfs/xfs_file.c        | 103 ++++++++++++----
 fs/xfs/xfs_icache.c      |   2 +
 fs/xfs/xfs_inode.h       |   7 ++
 fs/xfs/xfs_ioend.c       | 286 +++++++++++++++++++++++++++++++++++++++++++-
 fs/xfs/xfs_ioend.h       |   4 +-
 fs/xfs/xfs_iomap.c       |  65 +++++++++-
 fs/xfs/xfs_reflink.c     | 300 ++++++++++++++++++++++++++++++++++++++++++++++-
 fs/xfs/xfs_reflink.h     |  21 ++++
 fs/xfs/xfs_rtalloc.c     |   2 +-
 12 files changed, 781 insertions(+), 43 deletions(-)
---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20270102-xfs-cow-freed-blocks-f68fb3b8eb5b

Best regards,
--  
Thomas Meng <txm20@cantab.ac.uk>

