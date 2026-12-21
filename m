From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v2 0/6] ceph: fixes for session teardown and request resend
Date: Mon, 21 Dec 2026 12:05:36 +0100
Message-Id: <20261221-ceph-session-reset-fixes-v2-0-1e25b17ed818@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBBFr0Jm7RimCgRX3sOwKGWQGqWkU4mEc
 HdbvIDLl//+/ysIe8sCl2wFz7MV68YI6pCBGfR4Z7RdZFC5KkkRoeFpQGFJInoWDtjbDwtWui/
 O3BW6rzuI9cnzHsT2rfmxvNsHm5D2kjFYCc4v+/dMyfvjZibMsTwZ3Wriqqbqap6LuKNxL2i2b
 fsCLMDzsNIAAAA=
X-Change-ID: 20261211-ceph-session-reset-fixes-7af54ed5af9d
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797851142; l=5362;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=rRF0jdY5Xt9SGmKw+0/Azh00w9rspszmjPdrfnwvZwk=;
 b=VvYuUohWMSGwqf6Hv0oOuZigf/cwR3ixNp+VchSNy2QAy50v5MTUblXVRURNnI9dOkrHOUpUz
 r2aOVWVg2qjA1hUs8PcRRp3CxHOhG0ILWj9JApi251kYjM2vT+Ib+9i
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These fix problems found by stress testing the kernel client against
two active MDSs, with MDS failovers, dir pin flips, manual session
resets and fsstress.

Patch 1 keeps cap messages and replies from adding a cap to, or
queueing a cap release on, a session that another thread tore down
while they waited for its s_mutex.  The cap was leaked, or, when the
session was freed first, used after free.

Patch 2 encodes num_retry from a count of attempts that is never
reset, so that the MDS answers a resent request from its completed
requests instead of running it a second time.

Patch 3 keeps a reply or forward that comes on a new session before
its open, and handles it once the session is open, instead of
decoding it without the session features and failing the request with
-EIO.

Patch 4 resends a request to the MDS it was sent to after a session
reset, so that it does not end up running on two ranks at once and
never complete.

Patch 5 drops a session message or reply for a session that was torn
down after mds_dispatch() found it registered: a CLOSE then hit the
BUG_ON() in __unregister_session(), and an unsafe reply left its
request on the torn down session, where sync(2) waited for it forever.

Patch 6 takes the MDS's message count from the OPEN on the first open
of a session that the MDS kept, so that the MDS does not drop our next
close of the session.

The series is tested on top of "ceph: remove a closed session's caps
before unregistering it" [1]; without that patch the same stress run
hits the BUG_ON() it fixes within minutes.  Testing was done on a
KASAN + lockdep kernel with 8 minute runs (two mounts, two active MDSs
and a standby, MDS failovers, dir pin flips, manual session resets,
flock interrupts and fsstress), and for patch 1 also with bursts of
manual resets, max_mds 2 -> 1 -> 2 shrinks and a delay injected before
s_mutex is taken.  Without patch 1 that run shows caps added to and
cap releases queued on unregistered sessions and a KASAN
slab-use-after-free in __ceph_remove_cap(); with it, none, and no
ceph_cap left at rmmod.

Not addressed here: a manual reset can tear down a session whose MDS
is in up:replay or up:resolve, or gets there while the reset drains;
the MDS then gets no reconnect from the client and evicts it.  This
was seen twice in these runs.

Also not addressed: if the close that a reset sends is lost while
max_mds shrinks, the stopping rank keeps our open session and drops
the open of the new one ("currently open, dropping this req"), so that
session stays OPENING.  We send no cap releases on a session that is
not open, so the rank waits for our answer to a revoke for good and
never stops.  This happens without this series too.

Patches 2 and 4 need two MDS fixes, for requests that the MDS gets
again as retries:
- "mds: run a retried client request once its aborted attempt is gone"
- "mds: don't assert on a retried create that opened an existing file"
An MDS without the second asserts when patch 2 resends an open with
O_CREAT of a file that existed, after a reset whose close the MDS did
not process.

[1] https://lore.kernel.org/ceph-devel/20261210-b4-ceph-capfix-session-close-v1-1-d7b52853cf3e@clyso.com/

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v2:
- Patch 3: log a forward for a request that has moved to another
  session under mdsc->mutex (Alex).
- Patch 3: set the session's cap ttl before handling the kept replies;
  unregister a waiting request that a kept forward aborts.
- Patch 4: resend to the same rank after a reset, also when a stopping
  rank answers our close, but not when a stopping rank closes the
  session by itself; drop an older hint for a rejected session or a
  stopping rank.  Name the MDS fix it depends on (Alex).
- Patch 1: also check the export target's session in
  handle_cap_export(), and purge the exported cap when it is closed;
  mark the session CLOSED under s_mutex in the manual reset too; in
  check_new_map(), don't mark a session that was torn down meanwhile
  RESTARTING, nor kick the caps of one torn down, and freed, while it
  waited for s_mutex; leave a session that was torn down CLOSED on an
  OPEN (moved here from patch 3, which only widens that window);
  reword the message.
- Patch 2: name the MDS fix for a retried CREATE of an existing file.
- New patches 5 and 6.
- Link to v1: https://patch.msgid.link/20261211-ceph-session-reset-fixes-v1-0-63caba1e7917@clyso.com

---
Xiubo Li (6):
      ceph: don't add caps to a session that has been torn down
      ceph: send a resent request as a retry
      ceph: handle replies that come before the session open after it
      ceph: resend a request to the MDS it was sent to after a session reset
      ceph: drop a session message or reply for a session torn down meanwhile
      ceph: take the MDS's message count on the first open of a session

 fs/ceph/caps.c       |  44 +++++-
 fs/ceph/inode.c      |  18 ++-
 fs/ceph/mds_client.c | 383 ++++++++++++++++++++++++++++++++++++++++++++++-----
 fs/ceph/mds_client.h |   9 ++
 4 files changed, 421 insertions(+), 33 deletions(-)
---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261211-ceph-session-reset-fixes-7af54ed5af9d

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

