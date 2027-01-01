From: Alex Ainscow <aainscow@uk.ibm.com>
Subject: [PATCH v3 0/2] libceph: don't send a paused request when a backoff
 is lifted
Date: Fri, 01 Jan 2027 18:08:15 +0000
Message-Id: <20270101-libceph-backoff-unblock-pause-v3-0-6e43c5bee322@uk.ibm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/4WOyw6CMBQFf4V07SV9QBFX/odx0dZbqTxKKBAN4
 d8FdKErlpOczJyJBOwcBnKKJtLh6ILzzQLiEBFTqOaO4G4LE065ZJzlUDltsC1AK1N6a2FodOV
 NCa0aAoJN8lQIqRMUOVkcbYfWPTf/5frhMOgHmn6VrovChd53r+3AyNbdt8XZTmtkwEBSK1FlR
 lGTnYcydrqOja/JGhv5ry7b03GgoGiKgkt9VDr9083z/AZkFOUPLAEAAA==
X-Change-ID: 20261219-libceph-backoff-unblock-pause-f495336b4e39
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798826909; l=3805;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=FS3Nph/pJoVKpJ3UkeGmZAh/TM70tAyUq+YkkTg8cWI=;
 b=NXxiEPHDY12OodYp1gNZMCmXL+pchSOgDL3vs+N73R+g/wGU3blMbkiw+6tya5i2ETU9FKmjX
 PE0PGNUkWgaB+cRzQs9sSXphUqHFrOZmyka18xte59qNAdiLBA7KQiE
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

Patch 1 now sends all the requests that rbd makes to a watched object on
a full pool: they add no data, and OSDs take them.  In v2 only the
RECONNECT was sent, and it could pass a lock request that was held for
space, for which an OSD with osd_debug_op_order set aborts.

Tested in a QEMU guest against a Ceph main cluster, with
osd_debug_op_order set for the full pool tests, on ceph-client testing
215765260c84, before the rebase:

- A lock request, and a RECONNECT behind it, wait for a backoff in each
  of eight images when the pool gets full, and the backoff is lifted
  (Xiubo's first case): no OSD aborts.  With v2 three do.  Two or three
  watches get -107 during the backoff, with v2 as well, and are
  registered again.
- The same with the backoff lifted by OSDs that come back: no watch is
  lost.  With v2 all eight are, with -110.
- Watches reconnect while the pool, then the cluster, is full: all are
  kept, also while each image takes the exclusive lock.
- "rbd unmap" of four images with the exclusive lock on a full pool: each
  takes a second at most.  Without the patches it hangs.
- "ceph osd set pause" with a write to a PG that has a backoff: the write
  completes only after "ceph osd unset pause".

Not tested there: Xiubo's second case, with both requests sent just
before the client learns that the pool is full, and break_lock and
set_cookie on a full pool.

---
Changes in v3:
- Patch 1: lock, unlock, break_lock and set_cookie don't wait for a full
  pool either (Xiubo Li).  Before, a RECONNECT could pass a lock request
  that was paused, or dropped by the OSD, after the RECONNECT had been
  created, and the watch was lost while a lock request was held.
- Patch 1: nor do a new watch and an unwatch.  With the lock calls sent
  and a new watch held, the unlock of "rbd unmap" could pass a watch
  that is registered again after an error.
- Patch 1: with that, no write to a watched object waits for space, so
  has_paused_write() is gone instead of being extended.
- "rbd unmap" of an image with the exclusive lock no longer hangs while
  the pool is full.
- Patch 2: the code is unchanged.
- Rebased on ceph-client testing f5661c82a093: the lock calls have a new
  argument there.
- Link to v2: https://lore.kernel.org/r/20261227-libceph-backoff-unblock-pause-v2-0-a05e326b8ab5@uk.ibm.com

Changes in v2:
- New patch 1: keep a watch while its pool is full (Xiubo Li).
- Patch 2: the code is unchanged; the description now covers watches.
- Rebased on ceph-client testing 053f1aedbe7b.
- Link to v1: https://patch.msgid.link/20261221-libceph-backoff-unblock-pause-v1-1-60f6ea7ca0c7@uk.ibm.com

---
Alex Ainscow (2):
      libceph: keep a watch while its pool is full
      libceph: don't send a paused request when a backoff is lifted

 net/ceph/cls_lock_client.c | 20 ++++++++++++--------
 net/ceph/osd_client.c      | 42 +++++++++++++++++++++++++++++++-----------
 2 files changed, 43 insertions(+), 19 deletions(-)
---
base-commit: f5661c82a09311edac82bf05f08d74b188e8fc2f
change-id: 20261219-libceph-backoff-unblock-pause-f495336b4e39

Best regards,
--  
Alex Ainscow <aainscow@uk.ibm.com>

