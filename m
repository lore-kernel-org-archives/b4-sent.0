From: Alex Ainscow <aainscow@uk.ibm.com>
Subject: [PATCH v2 0/8] libceph: fix receiving a reply that is revoked or
 finished elsewhere
Date: Wed, 09 Dec 2026 09:32:39 +0000
Message-Id: <20261209-b4-libceph-revoke-fixes-v2-0-6708829b13db@uk.ibm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/4WNQQ6CMBBFr0Jm7ZC2QUBX3MOwaOsgI0JJC0RDu
 LsFD+Dy5b///wqBPFOAa7KCp4UDuyGCOiVgWz08CPkeGZRQuVSiQJPhi42lscXou46w4TcFPJM
 qDKlMlDqH2B49HUEs3+ofh9k8yU773G60HCbnP8f1Infv/8siUeBFN1Rqq5tcimruUjZ9al0P9
 bZtX1/2NjDRAAAA
X-Change-ID: 20261207-b4-libceph-revoke-fixes-5e27be2408a6
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Milind Changire <mchangir@redhat.com>, 
 Chris J Arges <carges@cloudflare.com>, 
 Andrew DeMaria <ademaria@cloudflare.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Yiming Zhu <zhuyiming@kuaishou.com>, 
 stable@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796816706; l=16030;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=Mgg4HY4XAnmfOFa52ze1h1a9iNNj8YvlbeQFClAPc4M=;
 b=lVCQ7ma1kkRxMhiEjGmwg67eOnrvIOBPfaCkeKl8OJlgD94PARwSSjDzkBNSQODGoJxWropXi
 t4Nrw5Ls09wALvmOjGzE/7O2TKKSqi2E7KGqavqpSf2P3sr802eCW3w
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These patches fix what libceph does when the message a connection is
receiving is revoked, because its request was cancelled by a killed
reader, aborted, timed out or sent elsewhere, and when an OSD session's
sparse read state is reset by someone other than the connection's
worker.

The worst of them are a read that completes with zeros and no error
(patch 6) and replies received into freed memory (patches 5 and 6).

 1: libceph: free the encrypted tail of a message revoked on msgr2 secure
    A message revoked while its encrypted tail is read leaves the tail's
    page vector set; the next message with a tail warns and leaks it.
    Since v5.17 (2ea88716369a).

 2: libceph: count each piece of a sparse read extent once on msgr2
    data_len_remain runs low by an extent less its first page, so a
    reply revoked inside a multi-page extent is skipped by too little.
    Also stops a WARN_ON in revoke_at_prepare_sparse_data() from firing
    on a revoke while the extent count, extents or data length are
    received, where the count is right.  Since v6.6 (ec3bc567eac1).

 3: libceph: don't carry a sparse read's chunk into the next message on msgr1
    A half-read extent count, extent or data length is finished from the
    next sparse reply, which misaligns that reply, and the piece may be
    in an extent array that has been freed since: the reply's data is
    then written into freed memory, several KiB of it for a large
    extent count.  Since v6.6 (d396f89db39a).

 4: libceph: skip only the rest of a revoked message on msgr1
    A message revoked after part of its front, middle or data has
    arrived is skipped by those bytes again: garbage tags, or a wait for
    bytes that never come until the session is reset.  Since v2.6.34
    (0d59ab81c3d3).  Builds on patch 3.

 5: libceph: don't receive a reply that was revoked as it was handed over
    ceph_con_in_msg_alloc() drops con->mutex while get_reply() picks the
    reply message.  A revoke in that window does nothing, and the reply
    is then received into the buffers of a finished request: a freed
    bio_vec array and unpinned user pages for an O_DIRECT read, a freed
    page vector for a sync read.  Since v2.6.37 (3d14c5d2b6e1).

 6: libceph: reset the sparse read state when a reply starts
    finish_request() and osd_fault() reset the session's sparse read
    state, and free its extent array, under a sparse reply that the
    worker is receiving for another request.  That read completes with
    zeros and no error, which CephFS returns to the reader, or the
    extent array is used after it is freed, or freed twice.  Since v6.6
    (f628d7999727).  Applies on top of patch 5.

 7: libceph: revoke a request's reply before unlinking it
    A request that leaves its session while its sparse reply is received
    makes the worker fail the connection with -EBADR, and every request
    on the session is sent again.  Since v6.6 (f628d7999727).  Builds on
    patch 6.

 8: libceph: don't reset the sparse read state on a keepalive timeout
    The same reset, in the keepalive timeout that 9d813c0e303e added.
    Builds on patch 6.

The series is against the ceph-client testing branch.  Each patch builds
only on patches before it, in four groups.

msgr2 (patches 1 and 2).  Each stands alone.

msgr1 (patches 3 and 4).  Patch 4 builds on patch 3.

Reply hand-over and sparse read state (patches 5 to 7).  Patch 5 stands
alone.  Patch 6 needs patch 5 to apply, as it changes get_reply() next
to the line that patch 5 adds.  Patch 7 builds on patch 6.

Testing only (patch 8).  Patch 8 builds on patch 6.  It fixes
9d813c0e303e, which is only in the testing branch, so it is not for
stable and could be folded into that commit instead.

Stable.  Patches 1 to 7 are for stable.  Cherry-picked in order onto
linux-6.6.y, 6.12.y, 6.18.y and 7.3.y, they apply cleanly except patch
4, which conflicts on one context line: a lockdep_assert_held() that
49666e59f3e5 added in testing.  linux-6.1.y has no sparse reads: patch 1
applies cleanly there, and patches 4 and 5 would need backports.

How the bugs were reproduced
----------------------------

All local runs used KVM guests, each with a CephFS kernel mount from an
8-OSD cluster built from Ceph main.  The kernels were Linux 7.3 and the
ceph-client testing branch, debug builds with KASAN and lockdep, and
each run lasted 4 minutes.  The runs used an earlier order of the
series, in which patch 6 came before patch 5 and applied without it, and
patch 8 was still part of patch 6; the code is the same.  Patch numbers
below are this posting's.

Where a kernel without the fix carries other patches, they are there
because their bugs would otherwise crash the run (patch 6) or corrupt
the msgr1 reply stream (patch 3).

Each patch below names which of these techniques it needed:

  Kill trigger: eight readers read the same two files with O_DIRECT
  (dd), so that their replies queue on the same OSD connections, and one
  reader's dd is killed with SIGKILL every 30 ms.  The killed reader's
  request is cancelled from its own task (wait_request_timeout() ->
  cancel_request()), outside the connection's worker, while the worker
  may be receiving another reader's reply.  Every completed read is
  compared with its file, and the kernel log is checked for BUG, KASAN
  and WARNING lines.  Unless a patch says otherwise, the mount uses
  sparseread and the files are 4 MiB.

  Slow replies: for bugs that need a reply revoked while it is only
  part-way received.  Three things make that common.  The test files are
  written sparsely, with one write of 1, 64 or 512 bytes every 8 KiB, or
  of one byte every 512 bytes, so a 4 MiB sparse read of them returns
  512 or 8192 small data extents with holes between them, and each reply
  is many small pieces.  The guest's TCP receive buffer is capped at
  32 KiB (64 KiB in one pair of runs) with net.ipv4.tcp_rmem, so each
  reply arrives over many socket reads.  And the OSDs inject socket
  failures (ms_inject_socket_failures = 500), which reset connections in
  the middle of replies.  Together these gave 58 to 587 replies revoked
  part-way through per run.

  Delay: a test-only module parameter, not part of this series, that
  sleeps 1 ms between get_reply() and mutex_lock() in
  ceph_con_in_msg_alloc().

Patch 1 (msgr2 secure: encrypted tail)
  Kill trigger alone, secure.  Without it: the WARNING at the
    in_enc_pages check in prepare_read_tail_secure(), 137 times on Linux
    7.3 and 100 times on testing.  With it (testing with every patch but
    patch 5): none, in 7536 reads.
  Kill trigger with slow replies (512 one-byte extents per read, 32 KiB
    receive buffer), secure.  Without it (testing with patches 3 and 6):
    the same WARNING 327 times, in 9271 reads.  With it (testing with
    every patch but patch 5): none, in 9741 reads.
  Teuthology: the secure job of the reproducer below logged the same
    WARNING 29 times on unpatched testing.

Patch 2 (msgr2 crc: sparse extent count)
  How: kill trigger with slow replies (512-extent files), crc.
  Without it (testing with patches 3 and 6): 4 WARNINGs in
    revoke_at_prepare_sparse_data().  With it: none.
  The miscount itself was not hit, as the test files' extents were a
    page or smaller; a KUnit test that revokes at each piece of a
    multi-page extent fails without the patch.

Patch 3 (msgr1: a sparse read's chunk carried into the next message)
  How: kill trigger with slow replies, legacy; files with 8192 one-byte
    extents (2 runs) or 512 extents of 64 or 512 bytes (2 runs).
  Without it (testing with patch 6): 10 to 108 invalid extent maps or
    data lengths per run, and up to 32 failed allocations with a
    WARNING, in 4 of 4 runs.
  With it: none, in 4 runs.  In these runs the pieces left half-read
    were the 4-byte count and length fields.  Xiubo Li's runs also left
    extent arrays half-read: KASAN reported writes of 5041 to 5912 bytes
    into the freed array in _copy_to_iter(), and none with the patch.

Patch 4 (msgr1: skip only the rest of a revoked message)
  How: kill trigger with slow replies (512-extent files), legacy.
  Without it (testing with patches 3 and 6): 252 garbage tags and 3
    reads that hung until the request timeout.
  With it: none; only the injected socket failures remain.

Patch 5 (a reply revoked as it is handed over)
  How: kill trigger with the delay, crc and legacy, without sparseread,
    512 KiB reads.  No slow replies.
  Without it (testing with every other patch): within seconds, KASAN
    slab-use-after-free in __ceph_msg_data_cursor_init() on the bio_vec
    array that the killed reader freed, then a general protection fault
    in the socket copy into a page taken from that array, and a panic.
  With it: no report in 20711 (crc) and 20805 (legacy) reads; 83 and 67
    replies were revoked as they were handed over.
  Without the delay, 30 minutes of the same workload (crc, 157202 reads,
    4580 kills) did not hit it.

Patch 6 (sparse read state reset under another reply)
  How: kill trigger only, crc and legacy.  Files of plain data show the
    wrong reads.  Sparse files, with data in every other 4 KiB block so
    that a 4 MiB read returns 512 extents, show what happens to memory.
  Without it: completed reads that returned 4 MiB of zeros with no
    error: on Linux 7.3, 9 of 296 (crc) and 489 of 6903 (legacy); on
    testing, 94 of 1361 (crc) and 569 of 9670 (legacy), with a KASAN
    slab-use-after-free in osd_sparse_read().  With 512 extents per
    read, 16 of 16 runs crashed the debug kernels, and Linux 7.3 built
    without KASAN and booted with slub_debug=FZP reported a double free
    of the extent array twice in each run.
  With it (testing with patch 6 only): no wrong data and no report, in
    2064 (crc) and 7137 (legacy) reads; with 512 extents per read, no
    crash in 8 runs (75741 reads).
  Teuthology: the reproducer below.

Patch 7 (revoke a request's reply before unlinking it)
  How: kill trigger with slow replies (512-extent files), legacy.
  Without it (testing with patches 3 and 6): 29 "socket error on read"
    faults in the run, each resetting the session and sending its
    requests again.  With it: none.

Patch 8 (the same reset on a keepalive timeout)
  Found by reading the code: the same reset as patch 6, in the keepalive
    timeout.  On test kernels carrying this change, the keepalive
    timeout fired 416 times in 18 runs (RBD workloads, no sparse reads);
    each time the session was reset and the run passed with no kernel
    report.  It never fired during a sparse reply, and the window needs
    the OSD to resume sending just as the timeout resets the session, so
    the bug was not reproduced.

KUnit tests, kept on a separate branch and not part of this series,
cover patches 1 to 5 and 7: the msgr2 tests fail on testing with the
WARNINGs of patches 1 and 2, a test that cancels a request between
get_reply() and the connection taking up its reply fails without patch
5, and each passes with the series.

Teuthology
----------

The reproducer for patch 6 is proposed for the Ceph QA suite in
https://github.com/ceph/ceph/pull/74898:
fs/bugs/kclient_sparse_read_cancel, one kernel-client job per ms_mode
running the kill trigger above, which fails if a completed read differs
from its file or the kernel logs a BUG, KASAN or WARNING line.  On the
Ceph lab's bare-metal test nodes (smithi) with the unpatched testing
kernel, the crc job had 2 of 277 reads return zeros, the secure job 1 of
9766 plus 29 of the WARNINGs that patch 1 fixes, and the legacy job
passed.  The crc job completed few reads because two OSD sessions
faulted early in the run and their requests then stalled until the
keepalive timeout reset the sessions at the end:
https://pulpito-ng.ceph.com/aainscow-2026-12-02_13:31:47-fs:bugs:kclient_sparse_read_cancel-main-distro-default-smithi/

With these fixes all three pass, with 10139 (crc), 9948 (legacy) and
9637 (secure) reads:
https://pulpito-ng.ceph.com/aainscow-2026-12-03_14:19:29-fs:bugs:kclient_sparse_read_cancel-main-wip-aainscow-kport-revoke-fixes-261203-default-smithi/

The same kernel (an earlier revision of these fixes that differs by one
brace) also ran the krbd suite (subset 0/4) and the kernel-client jobs
of fs:thrash and fs:fscrypt; every failure either also occurs in
baseline runs of the testing kernel or did not recur on a rerun.

Ongoing testing
---------------

One test will run regularly from the start: the teuthology reproducer
above (fs/bugs/kclient_sparse_read_cancel).  Once merged, it is part of
the Ceph fs suite and runs on the ceph-client testing kernel whenever
teuthology's scheduled fs runs include its jobs.  It fails if patch 6's
bug returns, and its secure job fails on patch 1's WARNING.

The slow replies, the delay and the keepalive timeout that the other
bugs need will not be part of regular teuthology runs.  Instead, KUnit
tests that reproduce each of the bugs will be posted as a separate
series.

The workloads and the delay patch are available on request.

The bugs were found with Claude Code, an AI coding assistant, while
reviewing libceph's message revoke and request teardown paths.  It also
wrote the patches, their descriptions and the test workloads, and ran
the tests above.

---
Changes in v2:
- Patch 5: keep the hand-over state in the connection (the pending
  message and a withdrawn flag, cleared in ceph_con_reset_protocol())
  instead of in the message, as Yiming Zhu suggested.  A request's reply
  message goes with it to another OSD session when the osdmap moves the
  request, so with the state in the message a second connection's
  hand-over could overwrite the first one's withdrawal, and a first
  connection that had been closed could clear the second one's
  hand-over.  Now each connection looks at and clears only its own.
  Retested on a KASAN kernel with a delay in the window while the
  primary affinities of the OSDs change: v1 receives into freed memory
  when the reply moves to another connection, v2 skips it.
- Patch 3: the changelog now says that a half-read extent array is
  written into after it is freed, with several KiB of the next reply's
  data, as Xiubo Li found under KASAN.  The account of patch 3 in this
  letter is corrected the same way.
- Patches 6 to 8: rebased on the new patch 5, no other change.
- Patches 1, 2 and 4: unchanged.
- Xiubo Li's Tested-by and Reviewed-by tags added to patches 1 to 4
  and 6 to 8.
- Link to v1: https://patch.msgid.link/20261207-b4-libceph-revoke-fixes-v1-0-9afe8acaf610@uk.ibm.com

---
Alex Ainscow (8):
      libceph: free the encrypted tail of a message revoked on msgr2 secure
      libceph: count each piece of a sparse read extent once on msgr2
      libceph: don't carry a sparse read's chunk into the next message on msgr1
      libceph: skip only the rest of a revoked message on msgr1
      libceph: don't receive a reply that was revoked as it was handed over
      libceph: reset the sparse read state when a reply starts
      libceph: revoke a request's reply before unlinking it
      libceph: don't reset the sparse read state on a keepalive timeout

 include/linux/ceph/messenger.h |  5 +++++
 net/ceph/messenger.c           | 33 +++++++++++++++++++++++++++++++++
 net/ceph/messenger_v1.c        | 39 ++++++++++++++++++++++++++++++---------
 net/ceph/messenger_v2.c        | 15 +++++++++++++--
 net/ceph/osd_client.c          | 37 +++++++++++++++++++++++++------------
 5 files changed, 106 insertions(+), 23 deletions(-)
---
base-commit: 3f90412e989cb381d4bf96260468f5c7b2d08655
change-id: 20261207-b4-libceph-revoke-fixes-5e27be2408a6

Best regards,
--  
Alex Ainscow <aainscow@uk.ibm.com>

