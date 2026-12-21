From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v4 0/5] ceph: tell the MDS when a closed file no longer
 wants Fr or Fw
Date: Mon, 21 Dec 2026 09:16:18 +0100
Message-Id: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XOTQ6CMBAF4KuQrq2hUyjFlfcwLkoZpEYpaRElh
 LtbcOFPQly+5M33ZiQenUFPdtFIHPbGG9uEkGwiomvVnJCaMmQCMQjGIKMa25qWzrbUd+qC9K6
 aDkuaJKrQMUqegSThuHVYmccCH46v7G/FGXU3a3OjNr6zbliWezb3/o70jMY0E1xKkGmu02qvL
 4O3W22vZB7p4c1ALFcZCEzBJDKsUOWJ+GX4B8PEKsMDw0FUPM9Fkaqvb6ZpegJ4uUv4XAEAAA=
 =
X-Change-ID: 20261127-ceph-drop-stale-wanted-44abc0e83728
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>, 
 =?utf-8?q?PATRICK_B=C3=89GOU?= <patrick.begou@univ-grenoble-alpes.fr>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797841116; l=9916;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=/EgSIx8oO95k32+Tybn8BYvo3Y7ocxRb4bdbJcSyM/U=;
 b=HWJjWSAQDYAwoezSbDkcsVF5C78L8L0o61n/9mINHjI/W6+WjMYJWC2st8GTeERtQszhef4SS
 HaVlb8bFK/gALLwpRwlI7tHy5EsoRpfkSCJet3SFlJkC4yNe95oZb5G
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A single "tail" of a log file from one client can make the writer of
that file on another client over 1000 times slower, for as long as the
reader keeps the inode cached.  This was reported on ceph-users: a
simulation that runs in 38 s took about 15 minutes after one "tail" of
its log from the cluster front end.

After a file opened for reading is closed, we often keep the inode with
only Fr and shared caps issued.  These are all caps we retain, and since
commit fdac94fab799 ("ceph: skip updating 'wanted' caps if caps are
already issued") nothing tells the MDS that we no longer want Fr.  The
MDS counts us as a user of the file, chooses no loner, and keeps the
filelock in MIX; the writer has no Fb and every write() goes to the
OSDs synchronously.  Nothing in MIX revokes our Fr, so it never ends
until the inode is dropped.

Patch 3 sends the cap message when the MDS still has Fr or a write
cap in the 'wanted' mask of a regular file we no longer want and whose
Fc we don't hold.  Patch 4 checks such a closed file at
caps_wanted_delay_min, like a closed file holding write caps, instead
of at caps_wanted_delay_max.  The writer is back to full speed 60 s
after the "tail" with patch 3, and about 10 s after it with both.

Patches 1 and 2 fix older problems that patch 3 makes easier to hit,
found by Alex in review: an older cap message lowering 'wanted' could
override a newer one queued before it, a cap message that failed to
allocate was never sent again, and a newer cap message could pass an
older flush, so that fsync() returned before the MDS had the flushed
metadata.  Patch 5 orders the cap releases embedded in MDS requests
with the cap messages, the other way an older 'wanted' can reach the
MDS after a newer one.

The same bug is in libcephfs; its fix and a qa test that fails on both
clients without the fixes are in a ceph pull request.

Link: https://tracker.ceph.com/issues/83627
---
Changes in v4:
- Patch 1: queue the cap messages of an inode in the order
  __prep_cap() prepared them, with a ticket taken under i_ceph_lock,
  and not only once their message is allocated.  The send bit and
  the refresh of 'wanted' at send time are gone; the refresh could
  also send the 0 that a revoke stores in mds_wanted.  Waiters on
  i_cap_wq are woken also when the message could not be allocated.
  (Alex)
- Patch 2: mark a cap flush unsent until its message is queued, and
  hold back a newer message for the auth cap that would pass it, on
  the first send as during a kick: the kick sends the flushes in
  order, and the cap check after it sends the update.  (Alex)
- Patch 2: __kick_flushing_caps() stops at a flush that is still
  unsent, not when another task has set CEPH_I_KICK_FLUSH; a cap
  check kicks an inode with CEPH_I_KICK_FLUSH set and an unsent flush.
- Patch 2: a kicked flush that someone waits for carries
  CEPH_CLIENT_CAPS_SYNC, as its first send did.
- Patch 2: __cap_delay_requeue_retry() does nothing once the delayed
  work has stopped.
- Patch 1: take the session reference in __prep_cap() with
  refcount_inc(): a session that has caps is registered.
- Patch 2: a cap check that finds CEPH_I_KICK_FLUSH set again after
  its kick marks the cap for resending and queues the retry, instead
  of sending nothing.
- Patch 2: give the snap flushes behind an unsent flush their tid and
  list them at once, so that a sync waits for them; send a FLUSHSNAP
  that could not be allocated again from the kick (a sync waited for
  it forever).
- Patch 2: leave an inode on cap_unlink_delay_list also without
  CEPH_I_FLUSH.
- Patch 2: mark the flushes unsent when the session reconnects and
  when the auth cap is imported, so that no newer message passes them,
  and do not kick from a cap check, flush or snap flush while the
  session is restarting or reconnecting.
- Patch 3: keep the check of a closed file at caps_wanted_delay_min
  owed when the inode is queued elsewhere meanwhile (write-back of
  dirty caps, chmod or utime by path): 'wanted' was dropped only after
  62-66 s.
- Patch 4: look at each cap on its own, as ceph_check_caps() does.
- Patch 2: while the session is reconnecting, a cap check no longer
  marks the dirty caps flushing unless asked to flush: every write()
  in the reconnect window queued a cap flush of its own (about 126,000
  in 8 s of 1-byte writes, and fsync() had not returned after 15
  minutes).
- Patch 2: __cap_delay_requeue() leaves an inode that waits for the
  kick of an unsent flush on the retry list.
- Patch 2: a cap message sets CEPH_CLIENT_CAPS_PENDING_CAPSNAP while a
  snap flush is listed and its FLUSHSNAP not queued yet; the MDS drops
  a FLUSHSNAP that comes after a message releasing Fw without it.
- Patch 3: test S_ISREG, as the commit message says.
- Patch 4: also queue a closed file whose Fc was revoked after
  ceph_put_fmode() left it alone.
- New patch 5: order the cap releases embedded in MDS requests with
  the cap messages of the inode.
- Stable: patch 1 needs v6.13; patches 2 and 3 need v7.4 and commit
  c9726342d640 ("ceph: flush the caps ceph_write_inode() queues from
  the delayed work"), which is not in a release yet.  Patches 4 and 5
  are not for stable.
- Link to v3: https://patch.msgid.link/20261216-ceph-drop-stale-wanted-v3-0-326f3996b5af@clyso.com

Changes in v3:
- Patch 2: queue the inode whose cap message could not be allocated on
  a list of its own until the next run of the delayed work.  At the
  front of cap_delay_list the same run picked it again and again for
  as long as the allocation failed, up to 5 s per run, and kept the
  other inodes waiting (Alex).
- Patch 2: mark the cap that lost its message instead of setting
  CEPH_I_FLUSH_FORCE on the inode: with caps from two MDSs, a message
  sent to the other MDS cleared the flag and the lost one was never
  sent again.
- Patch 2: keep the inode queued for the retry while one of its caps
  is marked: CEPH_I_FLUSH alone did not keep __cap_delay_requeue() from
  moving it to the tail of cap_delay_list; the retry needs no
  CEPH_I_FLUSH.
- Patch 2: when ceph_put_fmode() leaves the inode queued for the
  retry, set CEPH_I_IDLE_CHECK_BIT and have ceph_check_caps() queue it
  on cap_idle_delay_list after sending the message, for when its last
  read or write is caps_wanted_delay_min old: a file closed while
  waiting for the retry was otherwise checked again only after
  caps_wanted_delay_max.  Set the flag too when the failure moves the
  inode off cap_idle_delay_list, for a file closed before the failure
  was handled.  Keep cap_idle_delay_list in expiry order, as such an
  inode can expire before the ones queued after its close.  Other
  checks queue the inode as before.
- Patch 2: leave an inode that was queued on cap_unlink_delay_list
  meanwhile where it is instead of moving it to the retry list.
- Patch 2: if the lost message carried a flush, kick the flushes
  before sending the message again: the MDS took the caps it reported
  as the acknowledgment of the revoke and handed them to another client
  without the dirty metadata, while fsync() waited forever for the
  flush.  Stop kicking at a flush that could not be sent, and kick at
  most once per ceph_check_caps() or try_flush_caps() call; after that,
  queue the dirty caps behind the unsent flush instead of sending
  anything newer, snap flushes included.  Look at the caps again after
  the kick, as it drops i_ceph_lock: the cap may be gone and the dirty
  caps flushed by then.  Flush the snaps in ceph_flush_snaps() as
  before while an async create is in flight, when the kick does
  nothing; otherwise queue the inode for the check that kicks.  Walk
  the cap flush list from its head again after each send in
  __kick_flushing_caps(): a flush ack that comes meanwhile can free
  the next entry.  Pass the oldest flush tid in these kicks, so that
  the MDS acks a flush sent twice instead of applying it twice.
- Patch 2: do not queue the inode if the cap was removed or replaced
  meanwhile; print the allocation error rate limited.
- Link to v2: https://patch.msgid.link/20261208-ceph-drop-stale-wanted-v2-0-b18e1efea946@clyso.com

Changes in v2:
- New patch 1: queue the cap messages of an inode one at a time and
  send the latest 'wanted', so an older message no longer overrides a
  newer one; hold a session reference while sending (Alex).
- New patch 2: force a cap message after failing to allocate one, as
  the requeued check found nothing to send, and run that check at the
  next run of the delayed work instead of after 60 s (Alex).
- Patch 3: skip caps holding Fc; the revoke of Fc tells the MDS what
  we want, and reading 2000 files cold no longer sends 2000 more cap
  messages.  Move the test into mds_wants_unused_file_caps().
- Patch 4: queue the early check only for the files patch 3 sends a
  message for, using the same helper.
- Link to v1: https://patch.msgid.link/20261127-ceph-drop-stale-wanted-v1-0-763882859c5f@clyso.com

---
Xiubo Li (5):
      ceph: don't let an older cap message lower 'wanted' after a newer one
      ceph: send a cap message again after failing to allocate one
      ceph: tell the MDS when a closed file no longer wants Fr or Fw
      ceph: check the caps of a closed file the MDS thinks we read sooner
      ceph: order the cap releases of a request with the cap messages

 fs/ceph/caps.c       | 875 ++++++++++++++++++++++++++++++++++++++++++++++-----
 fs/ceph/inode.c      |   2 +
 fs/ceph/mds_client.c |  23 +-
 fs/ceph/mds_client.h |   6 +-
 fs/ceph/super.h      |  35 ++-
 5 files changed, 858 insertions(+), 83 deletions(-)
---
base-commit: 52117d176e394dade7c2ef9d39db3d623f0d92cc
change-id: 20261127-ceph-drop-stale-wanted-44abc0e83728

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

