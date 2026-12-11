From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v4 0/6] ceph: serialize O_APPEND writes across clients
Date: Fri, 11 Dec 2026 07:49:47 +0100
Message-Id: <20261211-ceph-append-excl-v4-0-33158ce731d2@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33OQQ6DIBAF0Ks0rEsjoGC66j2aLhSGSmOVgCUa4
 90LdlHTmG4m+cmfNzMjD86AR+fDjBwE403fxZAfD0g2VXcHbFTMiGaUE0IJlmAbXFkLncIwyhb
 zXAKjTJEqy1Fcsw60GVfyevtk/6ofIIfkpEZj/NC7ab0ZSOr94QPBGS5KkTFRgIK6vMh28v1J9
 k+U+EC3AN8BaAQgAkKR+KYQvwD7AnHsACwCvNSqBs2YZnQLLMvyBl8TzflEAQAA
X-Change-ID: 20261121-ceph-append-excl-64ce323d1a04
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Anthony D'Atri <anthony.datri@gmail.com>, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796971794; l=7660;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=AylfL9XfsgaYJF1tQu8QM04mVQpB978htswv2oP4LTM=;
 b=WqB3jZxT/PxLgSpMThViGwKMY8W94WEVhG6f4zTX8t7eBmPWNjckgWa1syeCbrLVFQVxGenJ0
 bKt8Jk0+pH/DK77eXYPTKqIIjgOK4kuuLP+ThPULniZcGyEVKIbJ2jj
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When two clients append to one file, the filelock is in MIX and both
hold Fw, so each appends at the end of file it has cached and may
overwrite what the other one appended.  Commit d2a8d446a09c ("ceph:
revalidate ki_pos for O_APPEND writes after cap acquisition") does
not cover this case: neither client waits for caps, and the other
client's size only arrives after it flushed its caps.

The MDS side [1] lets O_APPEND writers take turns on Fx, in request
order, and sends the current size together with Fx.  It is enabled by
the new CEPHFS_FEATURE_APPEND_EXCL feature bit; with an MDS that does
not have it, the client behaves as before, also when the auth cap moves
to such an MDS while an O_APPEND write waits for its turn.

Patch 1 fixes an older problem that the turns of patch 4 make easy to
hit: folios that entered the page cache while the client held neither
Fc nor Fx (an mmap fault with Fr only) were never dropped, and a later
buffered write wrote them back stale over another client's data.

Patch 2 fixes a reordering of the cap messages of an inode that this
work exposed: a later cap update, or the cap release in a request,
could overtake the flush carrying the new size, the MDS then finished
its Fw gather early and gave Fx with the old size to the other client.

Patch 3 fixes the same kind of early gather after an MDS restart: the
reconnect reported only cap->issued, without the caps being revoked
that a write may still be using.

Patch 4 is the O_APPEND change itself.

Patch 5 keeps a store through a shared mapping from undoing that: its
dirty folio was written back, whole and stale, over the records that
the other clients appended in the meantime.

Patch 6 fixes a stall of up to 30 s that such a mapped write caused
with the turns: a revoke of Fc waited for the flusher threads to write
the dirty folios back.

Tested on a vstart cluster with [1], KASAN and lockdep enabled, two
mounts (noshare, or ceph-fuse + kernel), 4 writers on each, without
any file locking; a lost record means one append overwrote another:

  +--------------------------------------+--------+------------------+
  | case                                 | runs   | lost records     |
  |                                      |        | base / patched   |
  +--------------------------------------+--------+------------------+
  | buffered, kernel + kernel            | 4      | ~3300-4000 / 0   |
  | O_DIRECT, kernel + kernel            | 10     | ~4000 / 0        |
  | buffered/O_DIRECT, ceph-fuse+kernel  | 6      | - / 0            |
  | 2 active MDS, export every 3 s       | 4      | - / 0            |
  | MDS failover during the writes       | 2      | - / 0            |
  | mmap reader on one client            | 2      | 22, 7 (*) / 0    |
  | MAP_SHARED writer on one client      | 4      | 445-677 (**) / 0 |
  +--------------------------------------+--------+------------------+

(*) with patch 1 only refusing the readahead of a fault without Fc, as
in v3.
(**) of 3000 records, without patch 5.  Only O_APPEND writes are
serialized against such a mapped write: a pwrite() past EOF or a
client without the turns can still be overwritten by its writeback,
which the separate series "ceph: don't let a mapped write overwrite
other clients' writes" is about.

With an MDS without the feature the patched client loses records like
the base one, and does not hang.  xfstests -g quick shows the same 8
failures (ceph/006, fscrypt key tests) with and without the series.

[1] https://github.com/ceph/ceph/pull/70279

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v4:
- Patch 1: replace the readahead refusal of v3, which still left the
  faulting folio itself cached without Fc, by dropping the folios
  cached without Fc or Fx once before the page cache is trusted again
  (buffered write, read or fault under Fc, and page_mkwrite while
  holding Fc, Fx or LAZYIO; without them a fault would count a new
  generation each time and page_mkwrite would fault the folio in again
  for ever).
- Patch 2: keep the caps that a cap message not sent yet gives up in
  the cap release of a request, which could otherwise overtake the
  flush and let the MDS finish its gather with the old size (Alex
  Markuze).
- Patch 2: allocate every cap message with __GFP_NOFAIL (a lost revoke
  ack left the MDS waiting for good), and hold the session in
  try_flush_caps() across __send_cap().
- New patch 3: report cap->implemented and the caps given up by the
  messages not sent yet in a reconnect, not cap->issued alone.
- Patch 4: return an unused Fx at once when a write gives its turn up,
  ask for the turn, or give up a yielded one, before every sleep of a
  waiting write instead of only after it (the revoke was otherwise
  acked only when the 5 s wait timed out), clear the turn request when
  a waiter gives up and on reconnect, and check the quota again after
  moving to the new end of file.
- New patch 5: keep Fw while the inode has dirty folios and read a clean
  folio again before a mapped write dirties it without Fc or Fx: a
  store through a shared mapping wrote its stale folio back over the
  records appended in the next turns.
- New patch 6: queue the writeback when Fc is revoked and the inode
  has dirty folios; the revoke waited up to 30 s for them.
- Rebased onto the current testing branch.
- Link to v3: https://patch.msgid.link/20261202-ceph-append-excl-v3-0-68fdbef33f32@clyso.com

Changes in v3:
- New patch 1: do not read ahead on an mmap fault that holds no Fc;
  the folios read ahead were never invalidated and were written back
  stale on a later turn (found while testing the review comments).
- Patch 2: allocate a cap message that flushes dirty caps with
  __GFP_NOFAIL, so an allocation failure cannot let a later release
  overtake the size update (Alex Markuze).
- Patch 3: keep the reserved O_APPEND turn on the flush paths
  (try_flush_caps(), flush replay) too, unless the write yielded
  (Alex Markuze).
- Patch 3: check RLIMIT_FSIZE and s_maxbytes again after moving an
  O_APPEND write to the new end of file (Alex Markuze).
- Link to v2: https://patch.msgid.link/20261126-ceph-append-excl-v2-0-e8707d123d77@clyso.com

Changes in v2:
- Patch 2: fall back to the Fw-only path when the auth cap moves to an
  MDS without CEPHFS_FEATURE_APPEND_EXCL while an O_APPEND write waits
  for Fx; such an MDS may never send Fx, so the write hung (Alex Markuze).
- Link to v1: https://patch.msgid.link/20261121-ceph-append-excl-v1-0-5870375edeb8@clyso.com

---
Xiubo Li (6):
      ceph: drop the folios cached without Fc before using the page cache
      ceph: send the cap messages of an inode in the order they were prepared
      ceph: report the caps being revoked in a cap reconnect
      ceph: serialize O_APPEND writes across clients on Fx
      ceph: keep a mapped write from overwriting O_APPEND writes
      ceph: write the dirty folios back when Fc is revoked

 fs/ceph/addr.c               | 126 +++++++++++++-
 fs/ceph/caps.c               | 387 ++++++++++++++++++++++++++++++++++++++++++-
 fs/ceph/file.c               | 107 ++++++++++--
 fs/ceph/inode.c              |   8 +
 fs/ceph/mds_client.c         |   6 +-
 fs/ceph/mds_client.h         |   4 +-
 fs/ceph/super.h              |  35 ++++
 include/linux/ceph/ceph_fs.h |   1 +
 8 files changed, 649 insertions(+), 25 deletions(-)
---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261121-ceph-append-excl-64ce323d1a04

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

