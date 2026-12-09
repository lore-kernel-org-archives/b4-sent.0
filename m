From: Christopher Lusk <clusk@northecho.dev>
Date: Wed, 09 Dec 2026 07:43:47 -0500
Subject: [PATCH RFC v3] iomap: don't stop zeroing for a fatal signal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-ext4-eintr-v3-1-9257e6d3c8ef@northecho.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3XNTQqDMBBA4auEWTslk/iTuioUeoBuSxfRjDUbU
 2IIFvHuBTcFoesH31th5uh5hlasEDn72YcJWqELAf1opxejd9AKUFLVRMpgVyIvqUT2U4roTFO
 781AaVdVQCHhHHvyyew+4367wLASMfk4hfvZHpj394TIhoeu1sZ0+O+LmMoWYRu7HcHKcdy2rn
 6BkcxQUSqxIk+2qymqpjsK2bV9P3z+v9QAAAA==
X-Change-ID: 20261128-b4-ext4-eintr-d876d9f48256
To: Christian Brauner <brauner@kernel.org>, Theodore Ts'o <tytso@mit.edu>
Cc: Christoph Hellwig <hch@infradead.org>, Michal Hocko <mhocko@suse.com>, 
 Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Carlos Maiolino <cem@kernel.org>, 
 Andreas Gruenbacher <agruenba@redhat.com>, 
 Konstantin Komarov <almaz.alexandrovich@paragon-software.com>, 
 Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 linux-ext4@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-fsdevel@vger.kernel.org, gfs2@lists.linux.dev, ntfs3@lists.linux.dev, 
 ntfs@lists.linux.dev, exfat@lists.linux.dev, 
 Christopher Lusk <clusk@northecho.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796820229; l=8550;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=Y8hIBnGt9LZNqDAl8X3CpQkRL0XMTUFW+0k5auYlYJ8=;
 b=h1fN97gFRBdZTiR5fioW18sBbWVUKGoBJN/4U3WwM6VlMvxd7JF0JaXwoGKtll3BPsIxZoBl9
 HEaIbiCsvAIASJYSTagofP1KpO+CZKyhYNfIS+EUp8axwNcluoUmOHl
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iomap_write_begin() returns -EINTR when a fatal signal is pending. The
check came with commit d1908f52557b ("fs: break out of
iomap_file_buffered_write on fatal signals"), so that an OOM victim
doing a large buffered write stops allocating page cache from the
memory reserves, but it also stops unsharing and zeroing.

Zeroing is usually one step of a larger operation, such as a truncate
or a hole punch, which may not be able to back out when the zeroing
fails. With buffered_iomap, ext4 zeroes the tail of the EOF block this
way, and a truncate-down does so after it has recorded the new size (and,
with a journal, added the inode to the orphan list). The -EINTR then
reaches ext4_setattr(), which reports it through ext4_std_error(): the
filesystem is marked in error and, with errors=remount-ro, remounted
read-only. A truncate-up or a truncate to the same size can get the
same report.

Skip the check when zeroing. Writes and unshares keep it. A killed task
now goes on with a zeroing it has started: for ext4's EOF zeroing that
is at most one block, but some callers zero much larger ranges, and
balance_dirty_pages() doesn't keep a killed task throttled.

Found by LLM-driven ext4 concurrency testing.

Suggested-by: Christoph Hellwig <hch@infradead.org>
Fixes: 68738d77ce86 ("ext4: implement partial block zero range path using iomap")
Signed-off-by: Christopher Lusk <clusk@northecho.dev>
---
v2 added a zeroing entry point that skipped iomap_write_begin()'s fatal
signal check, for ext4's truncate. Christoph suggested the reverse:
zeroing doesn't stop at that check, and writes and unshares keep it;
Zhang Yi agreed. This version does that. ext4 then needs no
change, so the ext4 patch and the new entry point are gone, and this is
a single iomap patch.

It changes every caller of iomap_zero_range() and iomap_truncate_page()
(exfat, ext4, gfs2, ntfs, ntfs3 and xfs): a killed task now goes on
with a zeroing it has started, where it used to fail with -EINTR at the
next folio it had to write (holes and unwritten extents with no dirty
folios are skipped either way), and then with whatever the caller does
next. A buffered write that zeroes first, past EOF or up to an
initialized size, now goes on with that zeroing and then stops at its
own check.

A question for Michal: commit d1908f52557b added the check so that an
OOM victim doing a large buffered write stops allocating page cache from
the memory reserves. Some zeroing is large too: ntfs3 zeroes from the
initialized size to the start of a write past it
(ntfs_extend_initialized_size()), holding i_rwsem, so the range is as
large as the gap the write leaves. With this patch a killed task goes on
with that zeroing, and balance_dirty_pages() doesn't keep a task with a
fatal signal pending throttled. I measured it on ntfs3 (2 GiB VM, a 640
MiB gap on a loop device, SIGKILL about 110 ms after starting the
writer, 3 runs each with no limit, memory.max and memory.high): without
the patch the writer exited within 8 ms of the kill, and 154 to 243 MiB
was written to the device; with it, the writer exited 205 to 440 ms
after the kill, and all 640 MiB was. With memory.max at 128 MiB,
memory.peak was 128 MiB either way, with no OOM kill. With memory.high
at 128 MiB, it was 128 MiB without the patch and 568 to 636 MiB with
it, since memory.high reclaim skips a dying task
(__mem_cgroup_handle_over_high()). Is that acceptable, or does a large
zeroing need some other way to stop? (Zhan Xusheng's "ntfs: trim the
sizes after a short write" (v12) zeroes from a workqueue when a fatal
signal is pending, to get around today's -EINTR.)

Reproducer: I'm posting an fstests test for this separately. It
suspends the dm device so that the EOF block's writeback stays in
flight, starts a shrinking truncate, waits until it blocks, and
SIGKILLs it there. On ext4 the truncate waits for that writeback in
truncate_pagecache(), before ext4_truncate() zeroes the tail, so the
signal is pending when the zeroing starts. On
the ext4 dev tree (aceadbccd428) with buffered_iomap it failed 10 of 10
runs ("EXT4-fs error ... in ext4_setattr: error 4", and fsck found the
filesystem inconsistent); with this patch it passed 10 of 10, also
under KASAN. Without buffered_iomap, and on xfs, it passed 10 of 10
with and without the patch.

Testing, in a 2-vCPU KVM lab on aceadbccd428 with THP, with and without
the patch, with a BPF kprobe sending SIGKILL as the zeroing starts or
just after iomap_write_begin()'s check:
- ext4 with buffered_iomap (4k with and without orphan_file, no
  journal, 1k): truncates that grow, keep or shrink an unaligned size,
  and a hole punch. Before, each truncate marked the filesystem in
  error; now all complete, the zeroed ranges read as zeros after a
  remount, and e2fsck -fn is clean. KASAN and PROVE_LOCKING runs
  reported nothing.
- xfs (4k and 1k): truncate, punch, zero range, and a write and a
  reflink past EOF: no XFS reports, data outside the ranges intact,
  xfs_repair -n clean. Killed as the zeroing starts, the truncates,
  punch and zero range now complete where they failed with -EINTR.
- gfs2 and ntfs: a killed shrink (gfs2) or punch (both) now completes
  where it failed with -EINTR. ntfs: after a killed write into a hole,
  a later write to that cluster no longer leaves 3584 of its 4096 bytes
  reading old disk contents. ntfs3: a killed write past the initialized
  size finishes the zeroing, then fails at its own check, leaving the
  file extended as before. exfat didn't zero through iomap here.
- A randomized stress on ext4 with buffered_iomap (truncates SIGKILLed
  half the time, against mmap writes, O_DIRECT and sync_file_range();
  12 runs): ext4 errors in every run before, none now; e2fsck -fn clean.
- xfstests (d07dca72d245): the truncate, fsx, punch and zero range lists
  used for v2 (192 tests on ext4 with and without buffered_iomap, and
  with it under KASAN; 323 on xfs) and the quick group without its
  dangerous tests (684 on ext4 with buffered_iomap, 1024 on xfs): the
  same failures, not-run tests and kernel messages as without the
  patch. generic/363 with buffered_iomap passed 100 of 100 runs, and 48
  of 48 under KASAN.
- Not tested: a crash part way through, an OOM victim, block sizes
  larger than PAGE_SIZE, and a signal arriving during a wait inside the
  zeroing.

The patch, the reproducers and the tests were drafted with LLM
assistance; I reviewed, tested and edited them.
---
Changes in v3:
- Drop iomap_zero_range_nosigcheck() and the ext4 patch: zeroing no
  longer stops at iomap_write_begin()'s fatal signal check, and writes
  and unshares keep it (Christoph Hellwig, Zhang Yi). Now a single
  iomap patch.
- An fstests reproducer, posted separately.
- Link to v2: https://lore.kernel.org/r/20261207-b4-ext4-eintr-v2-0-5131ab55a302@northecho.dev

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
 fs/iomap/buffered-io.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/fs/iomap/buffered-io.c b/fs/iomap/buffered-io.c
index 25915c0f5e1c..02d74e0256ea 100644
--- a/fs/iomap/buffered-io.c
+++ b/fs/iomap/buffered-io.c
@@ -1045,7 +1045,14 @@ static int iomap_write_begin(struct iomap_iter *iter,
 	*foliop = NULL;
 	*plen = 0;
 
-	if (fatal_signal_pending(current))
+	/*
+	 * A killed task stops a write or an unshare here, so that it doesn't
+	 * keep allocating page cache from the memory reserves an OOM victim
+	 * gets. Zeroing goes on: callers such as truncate and hole punch zero
+	 * as one step of a larger operation, which may not be able to back
+	 * out at that point.
+	 */
+	if (!(iter->flags & IOMAP_ZERO) && fatal_signal_pending(current))
 		return -EINTR;
 
 	folio = __iomap_get_folio(iter, write_ops, len);

---
base-commit: aceadbccd428fb8e6593b27a3091d961f80225d1
change-id: 20261128-b4-ext4-eintr-d876d9f48256

Best regards,
-- 
Christopher Lusk <clusk@northecho.dev>

