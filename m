From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v4 0/3] ceph: don't let a mapped write overwrite other
 clients' writes
Date: Thu, 17 Dec 2026 01:37:57 +0100
Message-Id: <20261217-ceph-mmap-no-overwrite-v4-0-a672de671598@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XNyw6CMBQE0F8xXVvT3vIQV/6HcdHHVWqEkharh
 PDvFtwQE+NykpkzIwnoLQZy2IzEY7TBujaFbLshupbtFak1KRNgUHBgGdXY1bRpZEdbR11E//S
 2R6oypS6GIxitSRp3Hi/2tcCn8yeHh7qh7mdtbtQ29M4Py3Pkc+/vSeSUUQGi2FdKVBKqo74Pw
 e20a8h8EmHN5D8ZSIzOSyz3SnFp+DcjVgxnPxmRGCiYEIUEJUuzZqZpegNJei0aXAEAAA==
X-Change-ID: 20261204-ceph-mmap-no-overwrite-b4bbfd1e2dcc
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797467882; l=8714;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=ScBSh5LYmj4xfy0Z8zFikI+2VhHvfHIK2CIDJ7i0fhs=;
 b=uhiSaZvYsXO7POGoDP9UJaKDeCiTW61tA/iENcMvxFieRDWiTZguooSqAVd+558PzOBrJUZAd
 gMVxae4Fi0eA3ETWkRzNZ5N+o+ZoF+/W08qiUQ/LehUCxeLWx3RHwFA
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Alex pointed out in his review of "ceph: only check the caps of a clean
file early after its last close" that a MAP_SHARED store on a client
holding Fw but neither Fb nor Fc (the file in MIX) dirties the whole
folio, so its writeback can overwrite a write another client has
completed.  This happens without that patch as well; this series fixes
it.

Patch 1 fixes writepages going past wbc->nr_to_write, which the per
object writeback of patch 3 made visible.  Patch 2 adds the CMPEXT OSD
op to libceph.  Patch 3 keeps a copy of a folio dirtied that way, and
writes back only the bytes this client changed: as WRITE ops of just
the changed ranges when they are few, or else as whole runs of folios
behind a CMPEXT of the copy, which falls back to the changed ranges
when another client wrote there meanwhile.

Testing, on a vstart cluster with three kernel mounts of one fs (A, B
and C), on KASAN + lockdep and release kernels, no splats:
- B stores through a shared mapping while C pwrite()s disjoint bytes of
  the same pages: before, C's bytes were lost; now none are.
- B and C store through shared mappings and A pwrite()s, each into its
  own 64-byte stripes, for 30s: every byte is its owner's last write.
- After B's own writeback, B's mapping shows what C wrote afterwards,
  and B's next store does not undo it.
- fsx with a second client holding the file open for writing.
- Fault injection: busy folios, allocation failures, refused and lost
  compares, a page pinned by O_DIRECT during writeback.

Only a client storing through a mapping while the file is in MIX pays
for it.

If the memory for the copy cannot be had at the write fault, or the
folio is already pinned by GUP then, that folio is written back whole,
as before this series, and may still overwrite disjoint changes of
other clients.

Link to the patch Alex reviewed: https://patch.msgid.link/20261201-ceph-cap-idle-release-clean-only-v1-1-f4bb68a744db@clyso.com

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v4:
- Rebased on testing, which zeroes all r_ops of a new request ("libceph:
  zero r_ops slots on request allocation"): the CMPEXT+WRITE request is
  built from op 1, and on v3's base a failed message allocation released
  the stale op 0 of an earlier request (a double kfree of its
  sparse_ext with sparseread).
- Patch 3, from Alex's review:
  - the length sent of the last kept folio of a head writeback comes
    from i_size read under the folio lock (the frozen size for a
    snapshot): a write that moved EOF into the folio after the pass
    began lost its tail, as the whole folio was cleaned;
  - a pinned folio is compared, sent and taken into the copy from one
    image of it: the WRITE sent live pages, so a store through the pin
    that was undone before the next writeback left the OSD with the
    intermediate bytes;
  - a folio under writeback is waited for and then locked and looked at
    again, not skipped: a pinned kept folio is redirtied before its
    writeback ends, and fdatasync() returned without what was stored in
    it after the first request read it;
  - a pinned kept folio whose data in an older snap context is out moves
    to the context a folio dirtied now gets, so the snapshot completes;
    ceph_find_incompatible() no longer loops with the folio locked on
    it (a write fault spun forever, and the unpin, which needs the
    folio lock, hung);
  - the allocation hint (compression_hint) goes with both kinds of kept
    request, with room for it in the op budget;
  - write metrics of the kept requests are recorded per subvolume too,
    as ordinary writeback does.
- Patch 3, found reviewing v4 before posting:
  - bytes write() puts into a kept folio are noted outside the copy and
    always sent: they were marked by changing the copy, which a store of
    the opposite value then made look unchanged; a write() apart from
    those writes the folio back first, so that no stale bytes between
    count as written;
  - runs a failed diff request left unsent are retried, not failed with
    the error of another request, also when that request had runs of
    the same object, and after a lost compare; but not if no request
    wrote, or a lasting error (blocklisted) was retried forever;
  - a pinned kept folio keeps its copy after a write error;
  - a folio already pinned at the write fault gets no copy;
  - a kept folio wholly past i_size (truncated meanwhile) is dropped,
    not sent;
  - ->writepages holds its own inode reference and never puts the last
    one itself: evict() of an unlinked file waited for that writeback;
  - ceph_kept_move_snapc() copes with a NULL snap realm;
  - fsync(), and each caller that writes back a range and waits for it
    (direct I/O, copy_file_range(), truncation), writes again if a kept
    folio under writeback got dirty again for a retry, and sync() waits
    for kept folios under writeback first: such a folio was neither
    written nor waited for, and fdatasync() returned without it;
  - a writeback does not loop back over a pinned kept folio of an older
    snap context that failed: it fails again each time;
  - a write of another folio that fails with -ENOMEM is an error again,
    as before this series; a pinned kept folio written back clears the
    write error state like any other.
- Link to v3: https://patch.msgid.link/20261210-ceph-mmap-no-overwrite-v3-0-260336a2ba7d@clyso.com

Changes in v3:
- New patch 1: stop writepages once nr_to_write is used up, which
  ceph_process_folio_batch() broke; with per-object writeback one
  flusher call otherwise wrote a whole 64 MiB mapping.
- Patch 3, from Alex's review:
  - a folio busy while kept folios are gathered is waited for after
    those are sent, not skipped, so fdatasync() no longer returns with
    it dirty;
  - -ENOMEM (and -ERESTARTSYS) of the kept folios' writeback, which
    redirties them, is returned from ->writepages, so a WB_SYNC_ALL
    writeback retries them;
  - clear ->base of a lazy I/O dirty range;
  - a kept folio written back on its own is dropped from the page cache
    without Fc too, and a write fault that wrote back a folio of an older
    snap context faults the current data in again.
- Patch 3: zero the kept copy where a punched hole or a truncate zeroes
  the folio, or those zeros went over another client's later write.
- Patch 3: take what a request wrote into the copy, so a folio whose
  changes are all out is done even if another request failed, and a
  retry resends only what is not out.
- Patch 3: a page pinned by GUP (O_DIRECT read into the mapping) may be
  written without the folio lock: the copy takes only what was sent,
  and such a folio stays dirty with its copy until it is unpinned;
  before, the DMA'd bytes were lost, or the folio went out whole.
- Patch 3: gather kept folios across folio batches and objects (up to
  4 MiB), the requests of all objects in flight at once: v2 wrote a
  large mapping back about 20 times slower than without the patch, and
  random stores over 64 objects are now 2.5 times faster than with one
  object per round trip.
- Patch 3: charge the kept copies to the memory cgroup.
- Patch 3: a -ENOMEM in the write fault is VM_FAULT_OOM, not SIGBUS.
- Link to v2: https://patch.msgid.link/20261205-ceph-mmap-no-overwrite-v2-0-c57e78bb1ad1@clyso.com

Changes in v2:
- Patch 2: move the diff run arrays of ceph_write_kept() off the stack,
  into a scratch buffer embedded in the heap-allocated merge batch (or
  allocated for a lone folio), fixing a -Wframe-larger-than warning on
  32-bit arm (1456 -> 568 bytes with KASAN), reported by the kernel test
  robot: https://lore.kernel.org/oe-kbuild-all/20261204215859.a5U1Zloy-lkp@intel.com/
- Link to v1: https://patch.msgid.link/20261204-ceph-mmap-no-overwrite-v1-0-323689b39a29@clyso.com

---
Xiubo Li (3):
      ceph: stop writepages once nr_to_write is used up again
      libceph: add the CMPEXT OSD op
      ceph: don't let a mapped write overwrite other clients' writes

 fs/ceph/addr.c             | 1517 ++++++++++++++++++++++++++++++++++++++++++--
 fs/ceph/caps.c             |    2 +-
 fs/ceph/file.c             |   13 +-
 fs/ceph/inode.c            |    9 +-
 fs/ceph/io.c               |    2 +-
 fs/ceph/super.h            |    7 +
 include/linux/ceph/rados.h |    1 +
 net/ceph/osd_client.c      |   10 +-
 8 files changed, 1482 insertions(+), 79 deletions(-)
---
base-commit: 52117d176e394dade7c2ef9d39db3d623f0d92cc
change-id: 20261204-ceph-mmap-no-overwrite-b4bbfd1e2dcc

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

