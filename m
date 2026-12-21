From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 08:31:17 +0100
Subject: [PATCH v4 5/9] ceph: retry an owed reconnect once the rank is past
 up:reconnect
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-mdsmap-dispatch-stall-v4-5-6c17ad3aa2de@clyso.com>
References: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
In-Reply-To: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797838295; l=2526;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=ibyrWxdj4QMWBe54s3qbhR1mYSNuehm8aMNIi63NFjw=;
 b=BXPeiPW2EVjSzRNOmpnUEnKQs9p2woS8TA6DY263naZQ/2glMLhgH3NpW0LXiiKRi//ggsW3b
 DMThs6upwDFD0g5INH8KpsaPB2IbXRJLR0wRBQq1SOI2mdLCDNa2kB6
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A reconnect that fails for want of memory is retried on the next map
that moves the rank, or from delayed_work() while the rank is in
up:reconnect.  When the client sees the restart late, from a map where
the rank is already up:rejoin or up:active, neither happens: the
session stays RESTARTING and every request for the rank waits until it
restarts again.  The tree before the series had the same gap.

Retry it from delayed_work() past up:reconnect too, on every tick for a
failure short of memory: there it keeps no MDS waiting.  The MDS
answers the late reconnect with a CLOSE, and the waiting requests open
a new session.

Tested with test-only hooks (no blocklisting on eviction): the client
drops mdsmaps until the new rank 0 daemon is up:active, then the
reconnect fails once with -ENOMEM.  Before (with and without the
earlier patches), the session stays RESTARTING, a mkdir doesn't return
within 90 s and umount hangs.  After, the reconnect goes out and is
denied, and the mkdir returns in 0.65 s on a new session.  No KASAN or
lockdep reports.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 15 +++++++++------
 1 file changed, 9 insertions(+), 6 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 6c1f61686e51..fd958048ee03 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -7061,16 +7061,19 @@ static void delayed_work(struct work_struct *work)
 			continue;
 
 		/*
-		 * a reconnect that failed without a newer map to retry it;
-		 * only while the MDS waits for it, a failure that persists
-		 * must not turn into a reconnect every tick: only one that
-		 * was short of memory, a few times
+		 * a reconnect that failed without a newer map to retry it; a
+		 * failure that persists must not turn into a reconnect every
+		 * tick: only one that was short of memory, in up:reconnect a
+		 * few times.  Also once the rank is past up:reconnect: the MDS
+		 * then closes the session, which ends the requests waiting
+		 * for it.
 		 */
 		if (test_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
 			     &s->s_recover_flags) &&
-		    ceph_mdsmap_get_state(mdsc->mdsmap, i) ==
+		    ceph_mdsmap_get_state(mdsc->mdsmap, i) >=
 		    CEPH_MDS_STATE_RECONNECT &&
-		    reconnect_retry_in_state(s, CEPH_MDS_STATE_RECONNECT))
+		    reconnect_retry_in_state(s,
+				ceph_mdsmap_get_state(mdsc->mdsmap, i)))
 			queue_session_recover(s,
 					CEPH_MDS_SESSION_RECOVER_RECONNECT);
 		/*

-- 
2.53.0

