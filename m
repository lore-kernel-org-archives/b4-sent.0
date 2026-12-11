From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH 0/4] ceph: fixes for session teardown and request resend
Date: Fri, 11 Dec 2026 09:39:52 +0100
Message-Id: <20261211-ceph-session-reset-fixes-v1-0-63caba1e7917@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQqDMBBFryKzdqAJ1VKvIi7S5EenC5WMloJ4d
 6MuH++/v5EiCZSaYqOEn6hMYwZTFuQHN/ZgCZnJPmxtrDHsMQ+s0HPICYqFo/yh/HKxeiJULr4
 D5XxOuESu2+5mXT9f+OX8o30/AEqsZsp8AAAA
X-Change-ID: 20261211-ceph-session-reset-fixes-7af54ed5af9d
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796978402; l=2756;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=NPovz64UFnj4bzoLTg+ksJAPEaTLNmrDTTKm1ci4JB0=;
 b=g+ie1IfiZd6znuqxnWrtApsIYUZjbaBBHBcaqw9A83v6gQs5gGXfHCaOj4o3Wu2A4NEe+iSbc
 RotxwzsNudmAjmf/BAbA4N/FGLYAr6dcfLJvQGId0VTYfvlUOkNncZD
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

[1] https://lore.kernel.org/ceph-devel/20261210-b4-ceph-capfix-session-close-v1-1-d7b52853cf3e@clyso.com/

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Xiubo Li (4):
      ceph: don't add caps to a session that has been torn down
      ceph: send a resent request as a retry
      ceph: handle replies that come before the session open after it
      ceph: resend a request to the MDS it was sent to after a session reset

 fs/ceph/caps.c       |  14 +++
 fs/ceph/inode.c      |  14 +++
 fs/ceph/mds_client.c | 244 +++++++++++++++++++++++++++++++++++++++++++++++----
 fs/ceph/mds_client.h |   9 ++
 4 files changed, 266 insertions(+), 15 deletions(-)
---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261211-ceph-session-reset-fixes-7af54ed5af9d

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

