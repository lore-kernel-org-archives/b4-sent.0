From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 09:39:56 +0100
Subject: [PATCH 4/4] ceph: resend a request to the MDS it was sent to after
 a session reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-session-reset-fixes-v1-4-63caba1e7917@clyso.com>
References: <20261211-ceph-session-reset-fixes-v1-0-63caba1e7917@clyso.com>
In-Reply-To: <20261211-ceph-session-reset-fixes-v1-0-63caba1e7917@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796978402; l=3279;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=cbXXWzBuaHo+ql+hkGiOv6Nu47f9Nk/hjb2quLaxb6g=;
 b=02Vbu3rKkOYkTNuRI9pcbwJJWUlux+u+fqxkyU4lsLLBN+Yx169MDjKj4qXcbte7vilFafcLs
 feBXtuDSFrWChz5Am178qN7xFhpbGFxhADWMli0yk8gPHUHYpQvKboZ
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A session reset tears down our side of the session and kicks its
requests, and __choose_mds() may now pick another rank for them, for
example because the reset dropped the caps that pointed at the old one.
The old MDS may still run the request: it may not have processed our
close, so it kept the session and its requests.  Both ranks then hold
the same reqid.  When the new rank sends a peer request for it to the
old one, the old rank ignores it ("local request ... not peer to
mds.0"), so the new rank waits for that peer forever.  Later resends to
the new rank are dropped as duplicates of the request it is still
running, and the request never completes:

  mds.1  client_request(client.4143:36684 getattr ...)  acquire_locks
  (client resets its sessions, resends to mds0)
  mds.0  client_request(client.4143:36684 getattr ... RETRY=1)
  mds.1  handle_peer_request client.4143:36684 from mds.0
  mds.1  local request request(client.4143:36684 ...) not peer to mds.0
  mds.0  request_kill ... -- waiting for peer reply, delaying
  mds.0  handle_client_request ... RETRY=2
  mds.0  request_start already processing ..., dropping new msg

The fsstress process stays in ceph_mdsc_wait_request() and the unmount
fails with EBUSY.

When a session is cleaned up, resend each request already sent on it to
the same rank.  There a resend of a request that is still running is
dropped as a duplicate and the first copy replies, on the reopened
connection if the MDS kept the session.  If the inode has moved, the
MDS cleans up its copy before it forwards the request.  __choose_mds()
ignores the hint for a rank that is not up.  A session the MDS rejected
gets no hint: the MDS has dropped it with its requests.

If the MDS did close the session, a request it could not kill yet (one
waiting for a peer or a commit) never replies, and the MDS needs to
retry the resend once that request is gone; that is an MDS change.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 17 ++++++++++++++++-
 1 file changed, 16 insertions(+), 1 deletion(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 4fb630aa39bb..11086bb44fcd 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -1945,8 +1945,23 @@ static void cleanup_session_requests(struct ceph_mds_client *mdsc,
 		req = rb_entry(p, struct ceph_mds_request, r_node);
 		p = rb_next(p);
 		if (req->r_session &&
-		    req->r_session->s_mds == session->s_mds)
+		    req->r_session->s_mds == session->s_mds) {
+			/*
+			 * A sent request may still run on that MDS: it may
+			 * have missed our close, or be unable to kill the
+			 * request yet.  Resend it there, where a duplicate of
+			 * a running request is not run again.  Another MDS
+			 * would run it a second time, and could wait forever
+			 * on a peer request that this one ignores for a
+			 * reqid it already has.  Not when the MDS rejected
+			 * the session: it has dropped the session and its
+			 * requests, and would fail the resend.
+			 */
+			if (req->r_attempts &&
+			    session->s_state != CEPH_MDS_SESSION_REJECTED)
+				req->r_resend_mds = session->s_mds;
 			req->r_attempts = 0;
+		}
 	}
 	mutex_unlock(&mdsc->mutex);
 }

-- 
2.53.0

