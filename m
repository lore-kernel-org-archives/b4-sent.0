From: Alex Ainscow <aainscow@uk.ibm.com>
Subject: [PATCH v2 0/2] libceph: don't send a paused request when a backoff
 is lifted
Date: Sun, 27 Dec 2026 21:59:19 +0000
Message-Id: <20261227-libceph-backoff-unblock-pause-v2-0-a05e326b8ab5@uk.ibm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/4WOyw6CMBBFf4V07RBasARX/odh0dapjDxKWko0h
 H8X0L3Lk9yccxcW0BMGdkkW5nGmQG7YQJwSZho1PBDovjETmZBc8Ao60gbHBrQyrbMW4qA7Z1o
 YVQwItqjOeS51gXnFNsfo0dLr8N/qL4eon2imXbovGgqT8+/jwMz33a8l+J/WzIGDzKxEVRqVm
 fIa25R0nxrXs3pd1w91WtCX3QAAAA==
X-Change-ID: 20261219-libceph-backoff-unblock-pause-f495336b4e39
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798408772; l=2350;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=ttTqTIeW5FNloktsjw6dEzsbDaPDiBQLqC192PEzpWM=;
 b=/4KOVzVKBEakP+gLah2qKPgnN+OhTaz9RjmU/E6DWCJjRlm/0otaY/AnzH6qpE+p9diKBzvs3
 BzMGMivfypgBQoilZQkXvFJnSmM4yRjMfFYANmXe+JyTUDQe4i4yoQE
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an OSD lifts a backoff, handle_backoff_unblock() sends the requests
in the backoff's range even when they are paused, for example by "ceph
osd set pause".  Alex Markuze found this in review of the EC direct
reads and pool migration series.  Patch 2 fixes it.

Xiubo Li pointed out that a paused RECONNECT of a watch must not be left
unsent while its pool is full, because the pings still go out and the
watch is lost.  That already happens without patch 2, whenever a watch
has to reconnect while its pool is full.  Patch 1 fixes it, so that
patch 2 doesn't add another way to lose the watch.

One case remains: while an older write to the watched object, such as
rbd's request for the exclusive lock, waits for space, the RECONNECT
waits behind it and the watch can still be lost, as before.  OSDs expect
a client's writes to an object in order.

Tested in a QEMU guest against a Ceph main cluster, with
osd_debug_op_order set for the full pool tests:

- Watches of rbd images reconnect while the pool, then the cluster, is
  full: with the patches all watches are kept.
- The same on a full pool, with a request for the exclusive lock held in
  each of four images: the lock requests complete once there is space
  and no OSD aborts.  The watches are lost with -110, with and without
  the patches: this is the case that remains.
- "ceph osd set pause" with a write to a PG that has a backoff: with the
  patches the write completes only after "ceph osd unset pause".
  Without patch 2 it completes as soon as the OSD lifts the backoff.

---
Changes in v2:
- New patch 1: keep a watch while its pool is full (Xiubo Li).
- Patch 2: the code is unchanged; the description now covers watches.
- Rebased on ceph-client testing 053f1aedbe7b.
- Link to v1: https://patch.msgid.link/20261221-libceph-backoff-unblock-pause-v1-1-60f6ea7ca0c7@uk.ibm.com

---
Alex Ainscow (2):
      libceph: keep a watch while its pool is full
      libceph: don't send a paused request when a backoff is lifted

 net/ceph/osd_client.c | 73 ++++++++++++++++++++++++++++++++++++++++++++-------
 1 file changed, 64 insertions(+), 9 deletions(-)
---
base-commit: 053f1aedbe7bf7282c963c8cf9061a2c72a53682
change-id: 20261219-libceph-backoff-unblock-pause-f495336b4e39

Best regards,
--  
Alex Ainscow <aainscow@uk.ibm.com>

