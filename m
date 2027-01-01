From: Alex Ainscow <aainscow@uk.ibm.com>
Subject: [PATCH 0/6] libceph: support CRUSH MSR rules
Date: Fri, 01 Jan 2027 23:40:24 +0000
Message-Id: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/1WPTW7DIBSEr2KxLhL/GF8lygIej5gmjl2wo0pR7
 l6StGm7HGnmm5krqVgyVjJ0V1Lwkmuez03wt47A6M8HpDk2TQQTlnHG6SkHwGWkULY60qkWKlW
 vQjRWSp5Iyy0FU/58MHf7p65beEdY76BvR8GPrZWtT9tv19C1JsMFd6+m4OE4p0S3czjNcKSL3
 yrSpJyW0gSF0g0XSf4O/oGw/gVBoDGXtoEW9LHSZZ5PdMqH4tf2mHoBQtsgLSg5XNRjpF9hfMA
 AeiORBTAsKGAsKY1eRyts1F4LYVzsPYD7n3JceRNT9EH1wqG3wWgZhbNOxJjAcSNYMpbfU8G3R
 zBPU16HLmljOPTCMyfJ/nb7ApRcgCekAQAA
X-Change-ID: 20270101-libceph-crush-msr-3484bd67331f
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Alejandro Pacheco <ale@alepacheco.dev>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798846836; l=9003;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=BfuF3xHySp3iQEGIlgDpX313avKj3H48uW9T4uS/JLY=;
 b=cbPWWK323N1aTmRRg+Os/55DhvoqEgocTdg1FNVyucGJtOZColiITI0wf5OdkeuUL5C780QCc
 5oJEM/bj6CvCKgUPzdOvrenLV8C7ZzCDt528Ww3F2AQEtiQVHSLvTHI
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CRUSH MSR (multi-step retry) rules, added in Squid, are used for example
by erasure-coded pools that put several shards in each failure domain
("crush-osds-per-failure-domain").  A map with an MSR rule needs
require_min_compat_client squid, which the monitors refuse while a
client without CRUSH_MSR is connected.  Forced, a connected libceph
client maps no PG of such a pool (the mapper doesn't know the CHOOSE_MSR
step, and crush_find_rule() doesn't find an MSR rule for a pool), and
one that connects later is refused.

This series adds them and advertises SERVER_SQUID and CRUSH_MSR, and
last SERVER_TENTACLE and SERVER_UMBRELLA, which require nothing more of
a client than Squid.  The monitors then let
"ceph osd set-require-min-compat-client" go up to umbrella with libceph
connected.

 1: libceph: define CRUSH MSR rule opcodes, types and map tunables
 2: libceph: decode CRUSH MSR tunables
 3: libceph: support CRUSH MSR rules
    A port of crush_msr_do_rule() from Ceph's src/crush/mapper.c, with
    three changes for the kernel, listed in the patch.
 4: libceph: find CRUSH MSR rules for replicated and erasure pools
 5: libceph: advertise SERVER_SQUID and CRUSH_MSR
 6: libceph: advertise SERVER_TENTACLE and SERVER_UMBRELLA

The series applies on top of:

 - v4 of "libceph: EC direct reads, pool migration and EC pools over
   zones", which defines the SERVER_REEF to SERVER_UMBRELLA bits and
   advertises the releases up to Quincy, and its prerequisite, v3 of
   "libceph: don't send a paused request when a backoff is lifted";
 - patches 4 and 5 of v5 of Xiubo's "libceph: support pg_upmap_primary
   (the read balancer)", which decode and apply pg_upmap_primary and
   advertise SERVER_REEF.  A client that advertises SERVER_SQUID must
   have both.  The other three patches of that series aren't needed
   here, and its patch 1 does the same as patches 2 and 4 of the series
   above.

The whole stack is at
https://github.com/aainscow/ceph-client/tree/b4/libceph-crush-msr

Testing
-------

Patch 3's mapper was checked against Ceph's userspace mapper on 800
random straw2 maps with MSR rules, with weight sets and with out and
partly weighted devices: 3.69 million mappings, all the same.  The two
mappers differ only where Ceph's hits BUG_ON() (an MSR rule without a
CHOOSE_MSR step, an empty bucket) and for an EMIT block of more than 16
CHOOSE_MSR steps, which patch 3 treats as malformed.

In KVM guests with debug kernels (KASAN, lockdep), on the stack above,
against clusters built from Ceph Squid, Umbrella and main:

 - CRUSH MSR: a 12-OSD cluster with a second CRUSH root of four racks,
   and pools on MSR rules (EC 4+2 with and without EC optimizations,
   8+4, 2+2 across two datacenters, and an EC and a replicated pool
   moved from plain rules to MSR rules), under RBD I/O on a replicated
   and an EC image.  Meanwhile OSDs went out and in and down and up, a
   whole rack went down and up, weights, CRUSH weights and primary
   affinity changed, a pg-upmap-items entry was added, a pool went from
   64 to 128 PGs, a compat weight set was created and the MSR tunables
   were changed.  At every epoch each PG mapping libceph computed (read
   from a debugfs file kept on a test branch) was compared with
   osdmaptool's for that epoch's map.  All were the same (24,177
   mappings against Squid and Umbrella), except against main once the
   tunables changed (see below); no request failed or timed out and no
   data was wrong.  A kernel without the series was refused once the map
   had MSR rules.
 - Against main, the mappings differed after the tunables change,
   because of a Ceph bug, not in this series: main's monitors send
   libceph re-encoded maps, as libceph lacks SERVER_VAMPIRE (Vampire is
   not released yet), one of the bits of main's
   OSDMap::SIGNIFICANT_FEATURES, and the re-encoded CRUSH map has no MSR
   tunables (https://tracker.ceph.com/issues/84096).  So libceph maps
   MSR pools with the default msr_descents and msr_collision_tries:
   459 of 12,836 PG mappings differed from the cluster's, each one as
   the default tunables map it.  In earlier runs, which left the
   tunables changed, requests to some of those PGs timed out.  Squid,
   Tentacle and Umbrella send libceph the maps as they are.  On an
   earlier base, with CRUSH_MSR added to SIGNIFICANT_FEATURES in a test
   build of main, no mapping differed (12,498 over 35 epochs) and no
   request failed.
 - Long rules, against main: pools on MSR rules of 5, 15 and 16 choose
   steps map as on the server, and those of 17, 25 and 65 map to
   nothing, as patch 3 intends.
 - pg_upmap_primary, against Squid and Umbrella: "ceph osd
   pg-upmap-primary" on a random PG, 27 and 25 times, under the client's
   I/O: no request failed, and no OSD logged a misdirected op.
 - With the client connected, "ceph osd set-require-min-compat-client"
   went up to umbrella on an Umbrella cluster without
   --yes-i-really-mean-it.

On earlier bases, with our own pg_upmap_primary patches in place of
Xiubo's: the CRUSH MSR test against Tentacle, rolling upgrades from Reef
to main with EC pools moved to an MSR rule under I/O, and on the Ceph
lab's test nodes a new krbd/msr suite (RBD I/O on an optimized EC pool on
an msr_indep rule and a replicated pool on an msr_firstn rule, before and
after an OSD stops, over msgr2 and msgr1), 2 of 2.

Each patch builds without warnings with W=1 (gcc x86_64 and i386,
clang).

The patches were written with Claude Code, an AI coding assistant,
which also ran the tests above.

---
Alex Ainscow (6):
      libceph: define CRUSH MSR rule opcodes, types and map tunables
      libceph: decode CRUSH MSR tunables
      libceph: support CRUSH MSR rules
      libceph: find CRUSH MSR rules for replicated and erasure pools
      libceph: advertise SERVER_SQUID and CRUSH_MSR
      libceph: advertise SERVER_TENTACLE and SERVER_UMBRELLA

 include/linux/ceph/ceph_features.h |   8 +-
 include/linux/crush/crush.h        |  20 +-
 include/linux/crush/mapper.h       |   6 +-
 net/ceph/crush/mapper.c            | 889 ++++++++++++++++++++++++++++++++++++-
 net/ceph/osdmap.c                  |  12 +
 5 files changed, 910 insertions(+), 25 deletions(-)
---
base-commit: f5661c82a09311edac82bf05f08d74b188e8fc2f
change-id: 20270101-libceph-crush-msr-3484bd67331f
prerequisite-change-id: 20261219-libceph-backoff-unblock-pause-f495336b4e39:v3
prerequisite-patch-id: 9af9dc43252d00b8ed6ff113b536bee043577f92
prerequisite-patch-id: 3758d5b63d74abfa4d62e6271810ece610ca5f43
prerequisite-change-id: 20261208-libceph-ec-direct-reads-pool-migration-a2c257b37c43:v4
prerequisite-patch-id: 9af9dc43252d00b8ed6ff113b536bee043577f92
prerequisite-patch-id: 3758d5b63d74abfa4d62e6271810ece610ca5f43
prerequisite-patch-id: d52c80c17e0947242c92c4a5bace7eebc03ceb45
prerequisite-patch-id: e73f7236ce8525440111e99f65ae295bfa451bcb
prerequisite-patch-id: 6ba23fdc608308d51379457a4be6806f17d6a6d1
prerequisite-patch-id: 33ca5cebdb170c3f83260a8f7eb919788c924cc3
prerequisite-patch-id: db0d13aa845e24ec60a1dff3b0534d078a000642
prerequisite-patch-id: 0c850ff5e8a0835c392c12d4600bf365e6647c01
prerequisite-patch-id: e69db7caac5b1414e1f94dee2f6f606d278cbf6f
prerequisite-patch-id: 741063377a6bc5b7efe30f6976308fa25fc50cf6
prerequisite-patch-id: 7e1a52361e894315f0b3e8f13b9b6ba177dde902
prerequisite-patch-id: 2944582b6ecc363a1896f550ce18ba755f06357f
prerequisite-patch-id: a6a5f1b1c62ac233dbdfb4f6095d7a46bde1501c
prerequisite-patch-id: 50f51c7e22a6aee538013fdf75d9b82d5e3d704e
prerequisite-patch-id: 533e1a27b0d7ee3628138d48b9613e549d288768
prerequisite-patch-id: 82821278a2317f7f919cf70eaa1a0f38931bd3f8
prerequisite-patch-id: 1651405529edec30f93e059e713ea0ae0cc320c2
prerequisite-patch-id: a50976c15c9b52a6c35e4aa086878cb122ec944d
prerequisite-patch-id: 834348e25d874b8b81d26f33de7f2cf93a7ab0f3
prerequisite-patch-id: d3ca41adae15d6febd4880a9109b7271d4653c5c
prerequisite-patch-id: bbe6c8f1f129afe5fc2e43c3a4d8bfa2dba186d1
prerequisite-patch-id: 557251b370cf95c4b156d26c218954bf0e4a85c7
prerequisite-patch-id: dd6d807c9136a7fecfecc93f29d7db91dde50ea6
prerequisite-patch-id: c209926daba866e2d3b3b5b2a76ac77ecbf0ee92
prerequisite-patch-id: 87c4dd37d71f04938a7e5327feefaeb165cd0933
prerequisite-patch-id: 0116c51865f9ab38c49c0b52b05122c38c54d805
prerequisite-patch-id: dee8767756ea6d8f8cbda50ec400b6f6302f0df5
prerequisite-patch-id: 9afa160c95c4b4d2e05306d340492673d60e9f04
prerequisite-patch-id: 14f398907cc39ac33a6d052dd2353f55bbdb967e
prerequisite-patch-id: 1ea5b4797ee6b19a7b98c6bb2e05eb9f7a449de0
prerequisite-patch-id: ce5494fbbb559be2fc1a0848678a3909b6f86802
prerequisite-patch-id: 9dece51c10ca6c9210a56b527b8f4cd5d06b50a3
prerequisite-patch-id: cc863e0bc60b4c00f45ea5d727d5a52269d8acc9
prerequisite-patch-id: 914a6dfdab4829ea7b653d29792ddfc91620f671

Best regards,
--  
Alex Ainscow <aainscow@uk.ibm.com>

