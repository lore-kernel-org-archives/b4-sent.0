From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v2 0/2] libceph: fix OSD request re-targeting on PG merges
Date: Tue, 08 Dec 2026 05:52:05 +0100
Message-Id: <20261208-libceph-pg-merge-retarget-v2-0-7ea502e5aad4@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NTQ6CMBCFr0K6toZOxKIr72FYwHSAMUCbthIJ4
 e4WvICrly/vbxWBPFMQ92wVnmYObKcEcMoE9vXUkWSTWEAOV6VAy4EbJNdL18mRfPI9xTpplLq
 4lTnkrTZAIvWdp5Y/x/az+nF4Ny/CuA/uiZ5DtH45zme15/75mZVUEi6gdVGiMQofOCzBntGOo
 tq27Qtzwr9V1AAAAA==
X-Change-ID: 20261127-libceph-pg-merge-retarget-7598020f7d2e
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: =?utf-8?q?Niclas_M=C3=BCller?= <n.mueller@mueller-it.de>, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796705531; l=2545;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=GBmhoHShrde0Nxr9Gx2lk4OOpra/Hz4OH78/9iJl+gw=;
 b=zPN2q1A4CT+oZl7+NnpNS/J4DoU8oAAPIvUK/PYomVtE8bAQU9Lk0H2nzpuYnOuvSgvaLz9c6
 OOaQYnfh1byAxuFzXDe7j2uI78Xbrb7Tc3Su6gCSQ36LzuSGI64fJBL
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A kernel client never re-targets an in-flight OSD request after a PG
merge if the merge target has the same primary, so the request is
resent forever to a PG that no longer exists and the read hangs.

Alex pointed out a related gap: calc_target() checks the force resend
epoch of the base pool only.  When a request goes to a cache tier, a
pending merge in the tier, or the monitor backing it off, starts a new
interval without changing pg_num or the acting set.  A replica drops
the balanced or localized reads sent before it, and the client never
resends them, so they hang if the merge is cancelled.  Patch 1 also
checks the force resend epoch of the target tier; patch 2 is the merge
fix from v1.

Tested on a vstart cluster with a CephFS mount:

- data pool merged from 128 to 32 PGs while the mount was idle:
  before the series 2-3 of 200 reads hang (both when the client
  applies every incremental map and when it jumps to a full map),
  after it 200/200 complete.

- writeback cache tier over the data pool, read_from_replica=balance,
  16 reads of objects in the tier's merge source/target PGs held in
  flight while the tier's pg_num_pending went down and was backed off
  by the monitor:

                          reads done   stuck
    testing                  9/16      7, all on the replica
    merge patch only         7/16      9, all on the replica
    tier patch only         16/16      0
    both                    16/16      0

  With the tier merge completing instead, testing completes 2/16 and
  the merge patch alone or both 16/16.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v2:
- New patch 1: also check the force resend epoch of the target tier,
  so balanced/localized reads on a tier replica are resent across a
  pending or cancelled PG merge in the tier (Alex).
- Patch 2 (merge re-targeting) is unchanged.
- Link to v1: https://patch.msgid.link/20261127-libceph-pg-merge-retarget-v1-1-2427758cdd1c@clyso.com

---
Xiubo Li (2):
      libceph: check the target tier's force resend epoch
      libceph: re-target OSD requests on PG merges

 include/linux/ceph/osdmap.h |  4 ++++
 net/ceph/osd_client.c       | 46 ++++++++++++++++++++++++++++++++-------------
 net/ceph/osdmap.c           | 24 +++++++++++++++++++++++
 3 files changed, 61 insertions(+), 13 deletions(-)
---
base-commit: 3f90412e989cb381d4bf96260468f5c7b2d08655
change-id: 20261127-libceph-pg-merge-retarget-7598020f7d2e

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

