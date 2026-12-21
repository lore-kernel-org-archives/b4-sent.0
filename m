From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 08:31:20 +0100
Subject: [PATCH v4 8/9] ceph: drop a session on a forced close when a
 reconnect is owed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-mdsmap-dispatch-stall-v4-8-6c17ad3aa2de@clyso.com>
References: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
In-Reply-To: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797838295; l=2826;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=OrBtXf1bfT7Smuzhu2vYkpbnCPZ6SIMDzK0R/N4UWw4=;
 b=B13pF45cA/x/P1lMdj83f6eeoztftWw5murZEtMLt3fpItVfeA3vrITshB1lSK0pae7WyityF
 TYWDvzKn7NMDdLcHRvmz/ZLrLYzW5i4pNdkahuf7/fNmGk8DivajJZT
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a rank moves to a new daemon, check_new_map() closes the session's
connection and marks a reconnect owed.  A forced close (umount -f, or
recover_session=clean after blocklisting) before that reconnect goes
out, with the new daemon still in up:replay, say, sends the
REQUEST_CLOSE on the closed connection, where it is dropped.  The
session stays CLOSING, no reconnect follows (the session isn't
RESTARTING any more, and the close cleared the owed reconnect), and the
next REQUEST_OPEN is dropped the same way: requests and umount wait
until the rank restarts.

If a reconnect is owed at a forced close, nothing has gone out on the
connection since the move or a failed build: unregister the session, as
a CLOSE would, so that the requests open a new one.

Tested with recover_session=clean and a test-only hook that has the
client act as blocklisted: the forced close comes while the new rank 0
daemon is held in up:replay (both standbys stopped), and a mkdir with a
60 s timeout follows once rank 0 is active, twice:

  +--------+---------------------------+---------+--------+
  | kernel | session after the close   | mkdir   | umount |
  +--------+---------------------------+---------+--------+
  | before | CLOSING, then OPENING     | timeout | hangs  |
  | after  | dropped, opened anew      | ok      | ok     |
  +--------+---------------------------+---------+--------+

"before" is the same with and without the earlier patches of this
series.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 87c56d05ec58..44ad954d25de 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -7754,9 +7754,23 @@ void ceph_mdsc_force_umount(struct ceph_mds_client *mdsc)
 			 * ignored, nor a reconnect sent.  Unless a new map
 			 * has moved the rank meanwhile (RESTARTING): that
 			 * daemon is owed one.
+			 *
+			 * One that was owed already went with a connection
+			 * that a move closed, or that carries nothing since:
+			 * the REQUEST_CLOSE is dropped or not answered, and
+			 * an open would be too.  Drop the session as a CLOSE
+			 * would; the requests open a new one.
 			 */
 			mutex_lock(&mdsc->mutex);
 			if (session->s_state == CEPH_MDS_SESSION_CLOSING) {
+				if (test_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
+					     &session->s_recover_flags) &&
+				    mdsc->sessions[mds] == session) {
+					__unregister_session(mdsc, session);
+					session->s_state =
+						CEPH_MDS_SESSION_CLOSED;
+					wake_up_all(&mdsc->session_close_wq);
+				}
 				clear_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
 					  &session->s_recover_flags);
 				clear_bit(CEPH_MDS_SESSION_RECONNECT_FAILED,

-- 
2.53.0

