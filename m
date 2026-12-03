From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v2 0/4] libceph: support pg_upmap_primary (the read
 balancer)
Date: Thu, 03 Dec 2026 14:24:19 +0100
Message-Id: <20261203-b4-libceph-upmap-primary-v2-0-8a15d2fc7318@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBBFr0Jm7Zi2IIor72FYtGWQMUCbFoiEc
 HcBL+DyJe+/v0CkwBThniwQaOLIrt9AnRKwje5fhFxtDEqoXMpUoMmwZWPJNzj6Tnv0gTsdZix
 qW1RGm1t+UbDNfaCaP0f6Wf44juZNdth7u9FwHFyYj+9J7t4fN5NEgSq7GqHTSpFMH7adoztb1
 0G5rusXYV6dW9IAAAA=
X-Change-ID: 20261130-b4-libceph-upmap-primary-9fc9dbab8652
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796304272; l=3184;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=LxQsw7BtH+rdtP+hPDg50eoy6C/iKmjTrZpK9DwbVAE=;
 b=tDURPSuFc5a9pvDN14VL2oOcHToYjlSPNyD5ymL4UkdyFP3X0uf2v3G7fTPdDWEctVV2gxDZK
 skFw9rJsPg+BjPuFq84CepHrF2WZwpgZqtXrO7o4MqQScca9m/prG6w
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

Patches 1 and 2 fix two older libceph problems that a changing primary
makes easier to hit.  Patch 1 resends a balanced or localized read on
any new interval, as the replica drops it otherwise, also when only
the up set changes.  Patch 2 asks for a full map when an incremental
fails to apply half way, instead of routing requests with the half
updated map.  Patch 3 decodes the mappings from full and incremental
maps and applies them the way OSDMap::_apply_upmap() does.  Patch 4
advertises SERVER_REEF, which towards clients only selects the OSDMap
encodings that carry pg_upmap_primary.

Tested with the series applied to a 7.2-based tree, built as the
libceph, ceph and rbd modules, against a 3-OSD tentacle cluster:
CephFS mounts and rbd maps work with the read balancer on, the
kernel's pg_upmap_primary entries follow the cluster through full and
incremental maps, and all I/O of a PG goes to the chosen primary.
Without entries, krbd fio and an IO500 run show no difference from the
unpatched modules.  The read balancer numbers are in patch 4.

---
Changes in v2:
- New patch 1: resend replica reads on a new interval, also when the
  acting set does not change (Alex).
- New patch 2: get a full osdmap after failing to apply an
  incremental, instead of keeping a partially applied map (Alex).
- Patches 3 and 4 are v1 patches 1 and 2; patch 3 only tab-aligns a
  comment in osdmap.h.
- Link to v1: https://patch.msgid.link/20261130-b4-libceph-upmap-primary-v1-0-247b0a3d2e13@clyso.com

---
Xiubo Li (4):
      libceph: resend replica reads on a new interval
      libceph: get a full osdmap after failing to apply an incremental
      libceph: decode and apply pg_upmap_primary mappings
      libceph: advertise SERVER_REEF

 include/linux/ceph/ceph_features.h |  4 +-
 include/linux/ceph/osd_client.h    |  1 +
 include/linux/ceph/osdmap.h        |  4 ++
 net/ceph/debugfs.c                 | 12 ++++-
 net/ceph/osd_client.c              | 71 +++++++++++++++++++++------
 net/ceph/osdmap.c                  | 99 +++++++++++++++++++++++++++++++++++++-
 6 files changed, 173 insertions(+), 18 deletions(-)
---
base-commit: 3f90412e989cb381d4bf96260468f5c7b2d08655
change-id: 20261130-b4-libceph-upmap-primary-9fc9dbab8652

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

