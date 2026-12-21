From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 12:05:41 +0100
Subject: [PATCH v2 5/6] ceph: drop a session message or reply for a session
 torn down meanwhile
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-session-reset-fixes-v2-5-1e25b17ed818@clyso.com>
References: <20261221-ceph-session-reset-fixes-v2-0-1e25b17ed818@clyso.com>
In-Reply-To: <20261221-ceph-session-reset-fixes-v2-0-1e25b17ed818@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797851142; l=3992;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=pIMlPs6/KH2OFo0l3dBFYLuuWlWlFsgGrLq6+O89FiY=;
 b=PP7CqiqI9B7N4MaepWv0Mqcc7VR0Ux9QbIMKu742queHKlSPL5Df6oQUyIh7U6LAwGNNhLQjH
 ySvb9b1lbaqD5npm23wyTYU8jHOGZTXwQ0sQeAmA3kohCnKoQbtCXjO
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mds_dispatch() drops a message for a session that is no longer
registered, but it drops mdsc->mutex before it hands the message on,
and the manual session reset, check_new_map() and the unmount can tear
the session down before handle_session() or handle_reply() take
mdsc->mutex again:

  - handle_session() unregisters the session on a CLOSE; when the
    teardown has unregistered it already, __unregister_session() hits
    its BUG_ON().  The manual reset sends a close and tears the session
    down 100 ms later, about when the MDS answers it.
  - handle_reply() puts a request that gets an unsafe reply on the
    s_unsafe list of the session.  The teardown has emptied that list
    and is about to resend the requests of the session, but it skips a
    request that got an unsafe reply.  The safe reply comes on the new
    session, if at all, where handle_reply() drops it as one for a
    request on another session, so the request is never done:
    sync(2) waits for it forever, and the unmount for mount_timeout.

Check that the session is still registered once mdsc->mutex is held
again, and drop the message, as mds_dispatch() does, if it is not.  A
REJECT can still come after the teardown, between mdsc->mutex and
s_mutex: leave the session CLOSED then, as the OPEN does.

Fixes: 2f2dc053404f ("ceph: MDS client")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 32 ++++++++++++++++++++++++++++++--
 1 file changed, 30 insertions(+), 2 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 61ea5ee2e991..f876ca954091 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -4228,6 +4228,17 @@ static void handle_reply(struct ceph_mds_session *session, struct ceph_msg *msg)
 	/* get request, session */
 	tid = le64_to_cpu(msg->hdr.tid);
 	mutex_lock(&mdsc->mutex);
+	/*
+	 * As in handle_session(): if the session has been torn down since
+	 * mds_dispatch() found it registered, its requests are sent again,
+	 * and an unsafe reply would put the request on the s_unsafe list
+	 * of the torn down session, where no safe reply ever takes it off.
+	 */
+	if (__verify_registered_session(mdsc, session) < 0) {
+		doutc(cl, "tid %llu on a torn down session mds%d\n", tid, mds);
+		mutex_unlock(&mdsc->mutex);
+		return;
+	}
 	req = lookup_get_request(mdsc, tid);
 	if (!req) {
 		doutc(cl, "on unknown tid %llu\n", tid);
@@ -4870,6 +4881,17 @@ static void handle_session(struct ceph_mds_session *session,
 
 skip_cap_auths:
 	mutex_lock(&mdsc->mutex);
+	/*
+	 * mds_dispatch() found the session registered, but it may have
+	 * been torn down since: drop the message, as mds_dispatch() would
+	 * now.  A CLOSE would unregister it a second time.
+	 */
+	if (__verify_registered_session(mdsc, session) < 0) {
+		doutc(cl, "mds%d %s on a torn down session\n", mds,
+		      ceph_session_op_name(op));
+		mutex_unlock(&mdsc->mutex);
+		goto fail;
+	}
 	if (op == CEPH_SESSION_OPEN) {
 		if (mdsc->s_cap_auths) {
 			for (i = 0; i < mdsc->s_cap_auths_num; i++) {
@@ -5012,6 +5034,14 @@ static void handle_session(struct ceph_mds_session *session,
 		break;
 
 	case CEPH_SESSION_REJECT:
+		if (blocklisted)
+			mdsc->fsc->blocklisted = true;
+		/* as for the OPEN above */
+		if (session->s_state == CEPH_MDS_SESSION_CLOSED) {
+			doutc(cl, "mds%d reject of a torn down session\n",
+			      session->s_mds);
+			break;
+		}
 		WARN_ON(session->s_state != CEPH_MDS_SESSION_OPENING &&
 			session->s_state != CEPH_MDS_SESSION_RECONNECTING);
 		if (session->s_state == CEPH_MDS_SESSION_RECONNECTING)
@@ -5023,8 +5053,6 @@ static void handle_session(struct ceph_mds_session *session,
 		session->s_state = CEPH_MDS_SESSION_REJECTED;
 		cleanup_session_requests(mdsc, session, false);
 		remove_session_caps(session);
-		if (blocklisted)
-			mdsc->fsc->blocklisted = true;
 		wake = 2; /* for good measure */
 		break;
 

-- 
2.53.0

