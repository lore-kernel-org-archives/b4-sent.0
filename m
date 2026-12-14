From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v4 0/5] libceph: support pg_upmap_primary (the read
 balancer)
Date: Mon, 14 Dec 2026 13:18:08 +0100
Message-Id: <20261214-b4-libceph-upmap-primary-v4-0-a8a00522c8cd@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43OTQrCMBAF4KtI1kYyk7ZWV95DXORnYiPWhkSLR
 Xp3m7pQXIjLB2++Nw+WKHpKbLt4sEi9T767TKFYLphp1OVI3NspMxRYAUjBdcHPXhsKDb+FVgU
 eom9VHPjGmY3VStdViWw6D5Gcv8/0/vDK6aZPZK7Zy43Gp2sXh3m7h9z7Y6YHLjgWay2UtEggd
 +Y8pG5lupblmR7fEAr5A8IJqhWUFp1ZS6i/IfkBwa+PZIas0GQdVIV2n9A4jk9neVtkZAEAAA=
 =
X-Change-ID: 20261130-b4-libceph-upmap-primary-9fc9dbab8652
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797250693; l=5905;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=rCZBnwR5h9n/7M2Td+u0pWNxDcCtO0DowCLoBhyZXao=;
 b=Hu9HlUb3VYVu9l+eLx2BRQqHRAnP9vAHEUFPlAPqVVKFfa2txQv1MQH/+zH14n2HLZ2KV9LEm
 ufKyxlqtWjmBmSywRVV0cgaB514z7rQ90k6aVxZPZdENMRBK4oBoGsx
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since reef, the mgr read balancer ("ceph balancer mode read" or
"upmap-read") and "ceph osd pg-upmap-primary" choose the primary of
each PG explicitly, so that reads, which normally go to the primary,
are spread evenly over the OSDs.

Kernel clients cannot take part today.  libceph does not decode
pg_upmap_primary and does not advertise SERVER_REEF, the feature the
monitors require from every client once the OSDMap holds such an
entry.  So "ceph osd set-require-min-compat-client reef" is refused
while kernel clients are connected, and a kernel client can neither
mount CephFS nor map an rbd image on a cluster that already uses the
read balancer:

  libceph: RADOS feature set mismatch: server's required > my supported 0x2f018fb87aa4aafe, missing 0x80000000
  libceph: mon0 (2)127.0.0.1:17300 missing required protocol features

Patches 1 to 3 fix older libceph problems that a changing primary
makes easier to hit.  Patch 1 resends a balanced or localized read on
any new interval, as the replica drops it otherwise, also when only
the up set changes.  Patch 2 keeps osdmap_set_max_osd() from leaving
the OSD arrays shorter than max_osd on -ENOMEM.  Patch 3 asks for a
full map when an incremental fails to apply half way, instead of
routing requests with the half updated map or taking a pool missing
from it as deleted.  Patch 4 decodes the mappings from full and
incremental maps and applies them the way OSDMap::_apply_upmap() does.
Patch 5 advertises SERVER_REEF, which towards clients only selects the
OSDMap encodings that carry pg_upmap_primary.

Tested with the series applied to a 7.2-based tree, built as the
libceph, ceph and rbd modules, against a 3-OSD tentacle cluster:
CephFS mounts and rbd maps work with the read balancer on, the
kernel's pg_upmap_primary entries follow the cluster through full and
incremental maps, and all I/O of a PG goes to the chosen primary.
Without entries, krbd fio and an IO500 run show no difference from the
unpatched modules.  The read balancer numbers are in patch 5.

---
Changes in v4:
- Patch 1: also resend a replica read when only the peering
  constraints of a stretch pool change (Alex).  They are now decoded
  from pg_pool_t and compared in ceph_is_new_interval(); the monitor
  does not bump the force resend epoch on "ceph osd pool stretch set".
- Patch 3: ceph_osdc_wait_map_valid() keeps the result of the wait in
  a long (Alex).  In v3 ceph_wait_for_latest_osdmap() returned -1
  after a wait without a timeout, so rbd failed to break the lock of a
  dead client after blocklisting it.
- Patch 3: ceph_write_iter() no longer fails a write on the FULL
  flags of an invalid map (Alex).  If they say full, it waits for the
  full map, before taking the inode lock and for up to mount_timeout,
  and goes on without the check if none came;
  ceph_osdc_abort_requests() ends the wait.
- Patch 3: ceph_wait_for_latest_osdmap() waits for the full map only
  for what is left of its timeout.
- Patch 1: the new pg_pool_t fields are decoded within the pool's own
  length.
- Patch 4 only names an unused parameter __unused; patches 2 and 5 are
  unchanged.
- Link to v3: https://patch.msgid.link/20261210-b4-libceph-upmap-primary-v3-0-8d0bedf164bf@clyso.com

Changes in v3:
- New patch 2: osdmap_set_max_osd() allocates all four arrays before
  it changes the map, so that -ENOMEM does not leave them shorter than
  max_osd (found while reviewing patch 3, older than this series).
- Patch 3 (v2 patch 2): while the map is invalid, do not take a pool
  missing from it as deleted (Alex).  The pool checks wait for the
  full map, kick_requests() links a request whose pool is missing to
  the homeless OSD so it is scanned again,
  ceph_wait_for_latest_osdmap() waits for the full map, and
  calc_target() forgets the acting set of a target whose pool is
  missing.  Without this, I/O to an existing pool whose new_pools
  entry failed to decode got ENOENT: reads returned zeroes, writes
  failed and the rbd header watch was lost.
- Patch 3: also while the map is invalid, do not take an older full
  map, do not tell monc that the map is up to date, and do not fail
  writes with abort_on_full on FULL flags of the invalid map.
- Patches 4 and 5 are v2 patches 3 and 4, unchanged.
- Rebased onto the current testing branch.
- Link to v2: https://patch.msgid.link/20261203-b4-libceph-upmap-primary-v2-0-8a15d2fc7318@clyso.com

Changes in v2:
- New patch 1: resend replica reads on a new interval, also when the
  acting set does not change (Alex).
- New patch 2: get a full osdmap after failing to apply an
  incremental, instead of keeping a partially applied map (Alex).
- Patches 3 and 4 are v1 patches 1 and 2; patch 3 only tab-aligns a
  comment in osdmap.h.
- Link to v1: https://patch.msgid.link/20261130-b4-libceph-upmap-primary-v1-0-247b0a3d2e13@clyso.com

---
Xiubo Li (5):
      libceph: resend replica reads on a new interval
      libceph: don't leave the OSD arrays half resized on -ENOMEM
      libceph: get a full osdmap after failing to apply an incremental
      libceph: decode and apply pg_upmap_primary mappings
      libceph: advertise SERVER_REEF

 fs/ceph/file.c                     |  28 +++++-
 include/linux/ceph/ceph_features.h |   4 +-
 include/linux/ceph/osd_client.h    |   4 +
 include/linux/ceph/osdmap.h        |  18 ++++
 net/ceph/ceph_common.c             |  29 +++++-
 net/ceph/debugfs.c                 |  12 ++-
 net/ceph/osd_client.c              | 176 +++++++++++++++++++++++++++++++------
 net/ceph/osdmap.c                  | 175 +++++++++++++++++++++++++++++++++---
 8 files changed, 400 insertions(+), 46 deletions(-)
---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261130-b4-libceph-upmap-primary-9fc9dbab8652

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

