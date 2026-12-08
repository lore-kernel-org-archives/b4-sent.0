From: Christopher Lusk <clusk@northecho.dev>
Subject: [PATCH RFC v2 0/2] iomap, ext4: don't report a truncate's -EINTR
 as a filesystem error
Date: Mon, 07 Dec 2026 22:12:28 -0500
Message-Id: <20261207-b4-ext4-eintr-v2-0-5131ab55a302@northecho.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3XNsQqDMBCA4VcJN3uliVZjpkKhD9C1OKg5m1sSS
 UKwiO9ecO/8w/fvkCgyJTBih0iFEwcPRqhKwOxG/yFkC0aAuqpWSqVxapC23CCxzxGt7lrbL41
 WtxYqAWukhbfTe8Pr+YChEuA45RC/56PIM/3hikSJdq71ONW9ldTdfYjZ0ezCxVKB4TiOH7ous
 F+zAAAA
X-Change-ID: 20261128-b4-ext4-eintr-d876d9f48256
To: Christian Brauner <brauner@kernel.org>, Theodore Ts'o <tytso@mit.edu>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, linux-ext4@vger.kernel.org, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 linux-doc@vger.kernel.org, Christopher Lusk <clusk@northecho.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796699551; l=11875;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=NyrVsBsCs/I3GdcyjYAeEX/lTTdscrdflHOlJYB9mK0=;
 b=S/hURgCXuOOF3yhME2ilAQ1+pWcprdV9+lVsP8jkylAqEoMg5t6YA/xj3x+uk3NRz2UFJdCxq
 3M2SOzJcK+/DmiITUsI8H4Gfu/p5XX1yLUZS2CvCCGTNxNBEq26GuEb
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

v1 was an ext4 patch that hid the -EINTR in __ext4_std_error(), which
broke orphan cleanup and leaked orphan records, as Sashiko pointed out.
This version adds an iomap entry point instead, so the subject and the
recipients have changed; the ext4 people from v1 are still on Cc.

The -EINTR comes from the fatal-signal check in iomap_write_begin(),
which iomap_zero_range() goes through. ext4 with buffered_iomap zeroes
the tail of the EOF block that way, and ext4_setattr() reports any error
from a truncate through ext4_std_error(), so a truncate-up, a
truncate-down or an ftruncate() to the current size whose zeroing finds
a fatal signal pending marks the filesystem in error. A truncate-down
zeroes after it has recorded the new size (and, with a journal, the
orphan), where it can't back out. The other two zero before they record
a size, so they can still fail; by then an ftruncate() to the current
size has dropped the page cache past EOF.

Patch 1 adds iomap_zero_range_nosigcheck(), which zeroes a range within
one block as iomap_zero_range() does, but has iomap_write_begin() skip
its check for a pending fatal signal. The choice is passed down inside
iomap; filesystems don't see it. Patch 2 uses it in ext4_truncate(), for
a truncate-down and for the other callers (cleanup after a failed
extending write, eviction, orphan cleanup, and fs-verity setup and
cleanup; a filesystem with the verity feature doesn't enable
buffered_iomap). A truncate-up and an ftruncate() to the current size
keep the check; when their zeroing fails with -EINTR, the truncate
helpers tell ext4_setattr(), which returns it without reporting it.
ext4_truncate_up() now sets the times only after the zeroing succeeds,
so a truncate-up whose zeroing fails, for any reason, doesn't set them.
What ext4_setattr() did before the zeroing stays done: removing
privilege xattrs (which updates the ctime and the iversion) or, in the
same call, changing the owner and its quota; the inode's jbd2 inode also
stays attached. Every other caller of iomap_zero_range() and
iomap_truncate_page(), in ext4 and in other filesystems, keeps its
current behaviour.

The new entry point removes only the -EINTR from iomap_write_begin()'s
check. ->iomap_begin(), folio allocation (which can give up sooner for a
killed task), writeback and reads can still fail the zeroing, and
ext4_setattr() still reports those. A killed task still waits
uninterruptibly for the lock on the folio holding the block (which can
be larger than the block), for that folio's writeback and for a read of
the block; dirty throttling, as before, stops waiting for it. On a
truncate-down, if that folio was cached, truncate_pagecache() has
already waited for its lock and writeback the same way; if not, the
zeroing may allocate it and read the block. The one-block limit bounds
the bytes zeroed, not the time taken.

What I tried first:
- Finishing the truncate without the zeroing leaves the old bytes past
  the new EOF on disk, and an O_DIRECT write that grows the file from a
  later block doesn't zero them (ext4_dio_write_checks() doesn't call
  ext4_block_zero_eof()), so read() returned them.
- Zeroing before the size is recorded, as I proposed in the v1 thread
  (the order xfs_vn_setattr_size() uses before truncate_setsize()): in
  my ext4 version, a writer that already had the EOF page (a writable
  mapping, a pinned page, or a DMA into a mapping of it while the folio
  is under writeback) could put the old bytes back before the new size
  was recorded. I only tried this in ext4; it says nothing about xfs's
  own sequence, which differs in what follows the zeroing
  (truncate_setsize() and a flush of the range). Covering those writers
  took redirtying the EOF folio after the commit and zeroing again if
  truncate_pagecache() dropped it, about 140 lines in ext4_setattr() and
  ext4_truncate_down(), and each round of review found another case it
  missed.
- Skipping the check in iomap_write_begin() whenever a zeroing has at
  most a block left, with no caller opting in. That changes other
  filesystems: xfs and gfs2 do their truncate zeroing before they change
  the size, and today a killed task fails there with the size unchanged;
  and a killed gfs2 punch hole would go on from its edge zeroing to
  punch the whole range.
- Using the new entry point for every truncate, including a truncate-up
  and an ftruncate() to the current size. Their zeroing fails before
  the truncate records a size, sets the times or the iversion, or
  touches the extents or the orphan list, so there was no reason to make
  a killed task finish them. What ext4_setattr() did before the zeroing
  stays done, as above.

Questions for the RFC:
- Is a separate entry point what you'd want, or a flags argument to
  iomap_zero_range() (which changes every caller), or a flag to
  iomap_truncate_page() (which ext4 would then use), or moving the check
  out of iomap_write_begin() into the buffered write and unshare paths,
  or something else? And the name: the function skips one check, and
  doesn't make the zeroing uninterruptible, so I named it for the check.
  Is the one-block limit worth having, given that it bounds the bytes
  zeroed but not the time taken?
- The truncate helpers tell ext4_setattr(), through an out-parameter,
  that their EOF zeroing failed with -EINTR before they recorded a size
  or the times, and only that error goes unreported. Today the only
  source of -EINTR on that path is iomap_write_begin()'s check, but
  iomap doesn't say where an error came from, so the helpers go by the
  errno. Is that how you'd want it, or would you rather the helpers
  reported their own errors after the commit point?
- Is it acceptable that a SIGKILLed truncate-down can wait without bound
  for a folio lock, writeback or a read, as truncate_pagecache() already
  can, and that it then goes on with the rest of the truncate? After the
  zeroing, it still starts a transaction, discards preallocations and
  removes every extent past the new size, which for a large file is a
  lot of work, as it is today when the signal comes just after the
  zeroing. I found no signal checks or killable waits there, but I
  haven't audited every wait in jbd2. Its ordinary failures, such as
  -ENOMEM when attaching the jbd2 inode just before the zeroing or when
  starting the transaction, are still reported.

Testing, in a 2-vCPU KVM lab on the ext4 dev tree (aceadbccd428) with
CONFIG_TRANSPARENT_HUGEPAGE=y, ext4 4k with buffered_iomap and
errors=remount-ro unless noted:
- Deterministic: a BPF kprobe on the zeroing function sends SIGKILL to a
  test process as its ftruncate() starts zeroing, for a grow (100 to
  8192 bytes), an ftruncate() to the current size (100 bytes) and a
  shrink (8192 to 100, with the old data fsynced); kretprobes record
  what the zeroing and ext4_setattr() returned. The signal is pending
  for the whole zeroing; this doesn't test one arriving during a wait
  inside it, an allocation failure or an error from ->iomap_begin().
  Base: all three give an ext4 error and a read-only remount. Patched,
  with orphan_file, with ^orphan_file, without a journal, and with 1k
  blocks: the process dies in every case, with no ext4 error and
  e2fsck -fn clean on the unmounted image. The grow and the ftruncate()
  to the current size fail with -EINTR and leave the size (and, for the
  latter, the data below EOF) unchanged. The shrink completes:
  ext4_setattr() returns 0, the size is the new one, and the old tail
  reads as zeros on disk and, after an O_DIRECT write from a later block
  (which doesn't zero it) grows the file again, in the page cache.
  Growing it by truncate, write or fallocate also reads zeros, but those
  zero the tail themselves.
- A hole punch (4096 bytes at offset 100 in an 8192-byte file) killed
  while zeroing its edge: on base and patched, iomap_zero_range()
  returns -EINTR and the process dies, with no ext4 error, the data
  outside the hole intact and e2fsck -fn clean.
- The tests I wrote for the ext4 reordering, with a writer on the EOF
  page during the truncate (a writable mapping, a pinned page, and an
  O_DIRECT read into a mapping of it while dm-delay holds up its
  writeback, for 8 KiB and 64 KiB files; for 64 KiB, the traces show
  the EOF block in an order-4 folio during the truncate): no old bytes
  past EOF on disk or after an O_DIRECT grow, in 3 runs each. These
  patches don't change that ordering, so here they only check for
  regressions.
- A randomized stress: truncates that are SIGKILLed half the time,
  against threads writing through mappings, O_DIRECT reads into
  mappings and sync_file_range(), checking the on-disk tail of the EOF
  block every 200 ms, with errors=continue: 8 runs of 30 seconds with
  4k blocks and 4 with 1k blocks. Base: ext4 errors in every run (65
  logged per run, which is ext4's rate limit of 10 per 5 seconds), and
  e2fsck -fn on the unmounted image found the orphan file not clean
  after every run.
  Patched: no ext4 errors, and e2fsck -fn was clean after every run.
  (The tail check also stayed clean on earlier versions of the
  reordering that I know to be wrong, so it isn't sensitive to those
  races.)
- xfstests (d07dca72d245) on ext4: the 192 auto-group generic and ext4
  tests that exercise truncate, fsx, punch or zero range, with and
  without buffered_iomap: the same failures, not-run tests and kernel
  messages as base. generic/363 (fsx -e 1) 100 times with
  buffered_iomap: all passed.
- xfstests on xfs (4k, CONFIG_XFS_WARN=y): the 185 generic tests above
  and the 138 auto-group xfs tests that exercise truncate, fsx, punch or
  zero range: the same failures, not-run tests and kernel messages as
  base.
- With KASAN and PROVE_LOCKING: the deterministic tests (orphan_file
  and no journal), two of the writer tests and the buffered_iomap
  xfstests list, with no KASAN or lockdep reports and the same xfstests
  results as base; generic/363 passed the 47 runs that fit in the time
  limit.
- Not tested: a crash part way through a truncate (every e2fsck check
  above follows a clean unmount; unless something fails, a killed
  truncate-down now goes through the same steps on disk, in the same
  order, as one that isn't killed), fault injection after the zeroing,
  block sizes larger than PAGE_SIZE, and the new function's checks for
  an invalid range.

The patches, the reproducers and the tests were drafted with LLM
assistance; I reviewed, tested and edited them.

---
Changes in v2:
- Add iomap_zero_range_nosigcheck() and use it for ext4's EOF zeroing
  after a truncate-down has committed, instead of hiding the error in
  __ext4_std_error() (Sashiko review); a truncate-up or same-size
  truncate that gets the -EINTR now returns it without reporting it. Now
  a two-patch series with new recipients.
- v1 described the interrupted path as truncate-up; a truncate in any
  direction whose EOF isn't block-aligned is affected.
- Link to v1: https://lore.kernel.org/r/20261128-b4-ext4-eintr-v1-1-dc38ab39d1e7@northecho.dev

---
Christopher Lusk (2):
      iomap: add iomap_zero_range_nosigcheck()
      ext4: don't report a truncate's -EINTR as a filesystem error

 Documentation/filesystems/iomap/operations.rst |   7 ++
 fs/ext4/inode.c                                | 100 +++++++++++++++++++------
 fs/iomap/buffered-io.c                         |  59 ++++++++++++---
 include/linux/iomap.h                          |   3 +
 4 files changed, 136 insertions(+), 33 deletions(-)
---
base-commit: aceadbccd428fb8e6593b27a3091d961f80225d1
change-id: 20261128-b4-ext4-eintr-d876d9f48256

Best regards,
-- 
Christopher Lusk <clusk@northecho.dev>

