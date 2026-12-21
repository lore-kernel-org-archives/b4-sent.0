From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 08:31:19 +0100
Subject: [PATCH v4 7/9] ceph: close the session when a reconnect past
 up:reconnect can't be built
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-mdsmap-dispatch-stall-v4-7-6c17ad3aa2de@clyso.com>
References: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
In-Reply-To: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797838295; l=4096;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=mC4+iPFcE1rHuj1OYiHy0WYNUnc+1T/SDOoWFc04P/E=;
 b=j6YV4P3d6ajL4j65RvpQXLNLy435GzhPC1bljUgiqyIS1gaRzZLv0ChOJ11pMPPHhDmIN+2Pz
 SM4zMg79+arD2ww5J4OiLzmsR2pLPSLOwXSFQFjenBzsU1s0TH3b5aj
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Past up:reconnect the daemon denies any reconnect and closes the
session.  When the retried reconnect fails to build there too (-ENOSPC,
-EIO: anything that fails the same way again), nothing goes out and
nothing comes back: the session stays RESTARTING, and every request for
the rank, and umount, wait until the rank restarts again.

Do what the daemon's CLOSE would: unregister the session, mark it
CLOSED, drop its unsafe requests, remove its caps, and resend the other
requests, which open a new session.  Only a session that still owes the
reconnect and is still registered is closed this way.

Tested (3 MDS, mds_reconnect_timeout 20, no blocklisting on eviction
unless said) with a test-only hook failing every reconnect build,
failing rank 0, and a mkdir with a 60 s timeout once it is active:

  +-----------------+--------+----------+-----------------+------------+
  | build fails     | kernel | attempts | mkdir           | umount     |
  +-----------------+--------+----------+-----------------+------------+
  | -ENOSPC always  | before |        5 | times out       | hangs      |
  |                 | after  |        2 | answered (*)    | ok         |
  | -ENOSPC always, | before |        4 | times out       | hangs      |
  | blocklisting on | after  |        2 | EACCES at once  | ok         |
  | -EIO always     | before |        4 | times out       | EBUSY      |
  |                 | after  |        2 | answered (*)    | ok         |
  +-----------------+--------+----------+-----------------+------------+

(*) The first mkdir after the close may get ESTALE: creates that were
unsafe at the failover aren't replayed, and the new daemon hands their
numbers out again.  A denied reconnect does the same without this patch
(4 of 4 runs with 50 unsafe creates).  No KASAN, lockdep or DEBUG_LIST
reports.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 34 ++++++++++++++++++++++++++++++++++
 1 file changed, 34 insertions(+)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index f8ea0329c989..87c56d05ec58 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -5836,6 +5836,39 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		else
 			session->s_state = old_state;
 	}
+	/*
+	 * Past up:reconnect the daemon denies any reconnect and closes the
+	 * session.  One that can't be built won't be either: do what that
+	 * CLOSE does, rather than leave the session RESTARTING, with every
+	 * request for the rank waiting on it until the rank restarts.
+	 */
+	if (was_needed && !unregistered &&
+	    test_bit(CEPH_MDS_SESSION_RECONNECT_FAILED,
+		     &session->s_recover_flags) &&
+	    ceph_mdsmap_get_state(mdsc->mdsmap, mds) >
+	    CEPH_MDS_STATE_RECONNECT) {
+		clear_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+			  &session->s_recover_flags);
+		clear_bit(CEPH_MDS_SESSION_RECONNECT_FAILED,
+			  &session->s_recover_flags);
+		ceph_get_mds_session(session);
+		__unregister_session(mdsc, session);
+		session->s_state = CEPH_MDS_SESSION_CLOSED;
+		mutex_unlock(&mdsc->mutex);
+		pr_info_client(cl, "mds%d reconnect failed, closing session\n",
+			       mds);
+		cleanup_session_requests(mdsc, session);
+		remove_session_caps(session);
+		wake_up_all(&mdsc->session_close_wq);
+		mutex_unlock(&session->s_mutex);
+
+		mutex_lock(&mdsc->mutex);
+		__wake_requests(mdsc, &session->s_waiting);
+		kick_requests(mdsc, mds);
+		mutex_unlock(&mdsc->mutex);
+		ceph_put_mds_session(session);
+		goto out_release;
+	}
 	/*
 	 * check_new_map() doesn't queue a reconnect for the maps it
 	 * handled while we were at it, as the bit was clear: retry for
@@ -5853,6 +5886,7 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 				      CEPH_MDS_SESSION_RECOVER_RECONNECT);
 	mutex_unlock(&mdsc->mutex);
 	mutex_unlock(&session->s_mutex);
+out_release:
 	ceph_pagelist_release(recon_state.pagelist);
 	if (err != -EAGAIN && err != -ENOENT)
 		pr_err_client(cl, "error %d preparing reconnect for mds%d\n",

-- 
2.53.0

