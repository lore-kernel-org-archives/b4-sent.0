From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v3 0/2] ceph: handle a NULL oldest snap context in
 writeback
Date: Wed, 23 Dec 2026 09:55:39 +0100
Message-Id: <20261223-b4-ceph-fix-null-oldest-snapc-new-v3-0-40b4e2512a43@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42OQQ6CMBQFr0K69pu2Vtq68h7GBZSP1GBLKKCEc
 HcLxoQly0leZt5EArYWA7kkE2lxsMF6F+F0SIipMvdAsEVkwilPqeIScgEGmwpK+wHX1zX4usD
 QQXBZY8DhG1KpFOZSoKCMRE/TYhyvjdv9x6HPn2i6RbwsKhs6347riYEtu39P7egNDBgUBcWzZ
 FKXGq+mHoM/Gv8iS2/gW6PeY+RAQbIyF1kmtE7V1jjP8xeUCl4sNgEAAA==
X-Change-ID: 20260827-b4-ceph-fix-null-oldest-snapc-new-6788eb74e401
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>, Sage Weil <sage@newdream.net>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798016148; l=2961;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=e9y+h/Vh+U51NZmFRbYIlak4I9f5E6zfwbjmxZ2gwmA=;
 b=onO5K/f1lkEnBWp3Ozw6xfkEILOSvD+rE9PGHdO6s/iZVVQoe3Jvo3qLeEQUPX61jxfObUh26
 28ZRw4uGctTCduYLIn3Ad5lZmSuJrDPDk7yZ/krVw/iMD2Q/NVrJ9ZH
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A session loss makes ceph_purge_inode_cap() remove all cap_snaps of an
inode, while the dirty folios referencing their snap contexts stay in
the page cache and their refs stay in i_wrbuffer_ref.  Two places
cannot cope with such orphaned folios:

1/2: get_oldest_context() returns NULL once no cap_snap and no head
     ref is left, and ceph_find_incompatible() and
     write_folio_nounlock() dereference it.  A write into an orphaned
     folio oopses in ceph_find_incompatible().

2/2: the flush loop in __ceph_do_pending_vmtruncate() waits for refs
     that no flush can drain and spins forever holding
     i_truncate_mutex.

Not addressed here (pre-existing, unchanged by this series): orphaned
folios below the new size of a truncate stay dirty and keep Fb/Fc in
use until they are written over or the inode is evicted, since
ceph_writepages_start() never writes them back.

---
Changes in v3:
- [2/2] Keep flushing and retrying while any cap_snap still has dirty
  pages, and skip the flush only when none has (Alex).  v2 skipped as
  soon as the refs exceeded the cap_snaps' dirty pages, which drops the
  unwritten folios of a live cap_snap when orphaned refs are present:
  with test injection, v2 lost all 4 pages of the snapshot (0/16384
  bytes), v3 keeps them (16384/16384).
- [2/2] Fixes: a6d37ccdd240 ("ceph: remove the capsnaps when removing
  caps"), which made orphaned refs possible (was 355da1eb7a1f).
- [1/2] Fixes: a6d37ccdd240 as well (was 80e755fedebc): a NULL oldest
  context for a folio with a non-head snap context needs orphaned refs.
- [1/2] Read the truncate state under i_ceph_lock when filling the ctl
  for a NULL oldest context.
- Both: commit messages describe the removed WARN, the residual
  orphaned folios and the test results.
- Rebased onto the current testing branch.
- Link to v2: https://patch.msgid.link/20260829-b4-ceph-fix-null-oldest-snapc-new-v2-0-71fb4aa49968@clyso.com

Changes in v2:
- [1/2] Folded the missing-cap_snap tolerance in
  ceph_put_wrbuffer_cap_refs() into this patch.  The addr.c part is
  unchanged.
- [2/2] New patch: skip the vmtruncate flush when the dirty refs
  cannot be drained (reproduced under double-MDS-fail stress: a
  kworker looped for ~10 hours).
- Both patches carry Cc: stable.
- Link to v1: https://patch.msgid.link/20260828-b4-ceph-fix-null-oldest-snapc-new-v1-1-dd0e57179f9e@clyso.com

---
Xiubo Li (2):
      ceph: handle a NULL oldest snap context in writeback
      ceph: don't wait forever for undrainable dirty refs in vmtruncate

 fs/ceph/addr.c  | 21 +++++++++++++++++++--
 fs/ceph/caps.c  | 13 ++++++++++---
 fs/ceph/inode.c | 41 +++++++++++++++++++++++++++++++++++------
 3 files changed, 64 insertions(+), 11 deletions(-)
---
base-commit: 52117d176e394dade7c2ef9d39db3d623f0d92cc
change-id: 20260827-b4-ceph-fix-null-oldest-snapc-new-6788eb74e401

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

