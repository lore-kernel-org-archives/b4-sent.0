From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v2 0/2] ceph: remove a closed session's caps before
 unregistering it
Date: Tue, 15 Dec 2026 02:20:35 +0100
Message-Id: <20261215-b4-ceph-capfix-session-close-v2-0-b87824aad2be@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBBFr0Jm7RhaRJSV9zAs6DBIDVLSQSIh3
 N0WL+DyJe+/v4KwtyxQJit4nq1YNwTQhwSoq4cHo20Cg071WWmVojkh8dgh1WNrPygscYLUO2H
 MrrpIVVPnZAoIidFzkPb8vfqxvM2TaYrNaHRWJueX/X9W0fvzalaosClMri95Rm3GN+oXcUdyL
 6i2bfsC+IEaqtoAAAA=
X-Change-ID: 20261210-b4-ceph-capfix-session-close-392701da5cb7
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797297646; l=2313;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=0NWi++I/rY6ePwzuXq0dfZKxB4z8LlvvAyFyUrMmNNE=;
 b=bzWKdZjJarWn4sF2Vx8u+MX6Tr54S6n4ZO8TppBLCdV+eHHEkKS50hLvIISwqSCAjpA3GTTiG
 wutSQzX3tgOCenwXo3ok/x5PrEEbbkmfwQUAigwgNPK8EtxhZV8I/XA
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A session that the MDS closes, or that a manual session reset tears
down, is unregistered before its caps are removed.  A new session to the
same MDS can then take over a cap of the old one, and
remove_session_caps() hits BUG_ON(session->s_nr_caps > 0) with
s_cap_lock held; the other CPUs then spin on that lock and the machine
locks up.

Patch 1 removes the caps first and unregisters the session afterwards,
and keeps the handlers that were already dispatched for the session
from adding caps to it once it is torn down.  Patch 2 fixes
check_new_map(), which drops its session reference before its last use
of the session and can move a session that was torn down meanwhile back
to RESTARTING.

Tested on a KASAN + lockdep + DEBUG_LIST kernel with two active MDSs:
fault injection for each window reported on v1 (see the commit
messages), and the original stress run with MDS failovers, dir pin
flips, manual session resets and fsstress.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v2:
- Purge an exported cap whose target session was torn down, dropping
  its dirty metadata with a writeback error and waking up the cap flush
  waiters, instead of removing the auth cap and leaving the dirty state
  behind (Alex).
- Mark the session CLOSED under mdsc->mutex and close its connection
  before removing the caps; drop cap messages, replies and session
  messages for a CLOSED session that were already dispatched, so none
  of them adds a cap to it after the final removal pass (Alex).
- New patch 2: keep the session reference in check_new_map() until its
  last use, and skip a session that was torn down meanwhile (Alex).
- Link to v1: https://patch.msgid.link/20261210-b4-ceph-capfix-session-close-v1-1-d7b52853cf3e@clyso.com

---
Xiubo Li (2):
      ceph: remove a closed session's caps before unregistering it
      ceph: hold the session reference until its last use in check_new_map()

 fs/ceph/caps.c       |  44 +++++++++++++++++-
 fs/ceph/mds_client.c | 124 ++++++++++++++++++++++++++++++++++++++++++++++-----
 2 files changed, 156 insertions(+), 12 deletions(-)
---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261210-b4-ceph-capfix-session-close-392701da5cb7

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

