From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 09:39:54 +0100
Subject: [PATCH 2/4] ceph: send a resent request as a retry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-session-reset-fixes-v1-2-63caba1e7917@clyso.com>
References: <20261211-ceph-session-reset-fixes-v1-0-63caba1e7917@clyso.com>
In-Reply-To: <20261211-ceph-session-reset-fixes-v1-0-63caba1e7917@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796978402; l=4762;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=lVqyrVwodKADFDG7BxJP5Rkj/PrIBlMiJfQmIh4qtwQ=;
 b=B7JOIywZNBHqn8/7p59VjYmX9hQnt2tz8qd1s3Le7KTjeGzMRT8ioPHjNi6c9AsZ4e5CXNSjo
 CdWEYtXK6SyBmrqtOloZMUBx6jiz4jTyo/JZX/cQFI9rgZ4cbjXbFvR
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__prepare_send_request() encodes num_retry from r_attempts.  But
r_attempts is reset to 0 when a request is forwarded, and by
cleanup_session_requests() when its session is closed or reset, so
that kick_requests() picks the request up.  The next attempt then
goes out with num_retry 0, although an earlier attempt may have
reached the MDS and been done there.

The MDS only looks a request up in the session's completed requests
when it is a replay or num_retry is non-zero (Server.cc,
handle_client_request()).  When the MDS has kept the client's
session, e.g. it denied a reconnect, or the client reset the session
on its own, or a reply only came after the request was kicked, the
resend is run a second time: mkdir or link returns -EEXIST, unlink or
rename -ENOENT, a rename or a truncation is done twice.

Count the attempts sent in r_num_sent, which is never reset, and
encode num_retry from it.  An attempt that was never sent before
still has num_retry 0; for an MDS that has not done the request,
num_retry only adds the completed-requests lookup.  The overflow check
for old MDSs, whose num_retry is 8 bits, moves to the same counter.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 30 +++++++++++++++++++-----------
 fs/ceph/mds_client.h |  1 +
 2 files changed, 20 insertions(+), 11 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 27c08a9661b5..99f1ba799768 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -3582,20 +3582,28 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 	 * Avoid infinite retrying after overflow. The client will
 	 * increase the retry count and if the MDS is old version,
 	 * so we limit to retry at most 256 times.
+	 *
+	 * r_attempts is reset when the request is kicked to another
+	 * session or forwarded, but an attempt sent before may have been
+	 * done by the MDS: num_retry must then be non-zero, or the MDS
+	 * does not look the request up in its completed requests and runs
+	 * it again.  So count num_retry from r_num_sent, which is never
+	 * reset.
 	 */
-	if (req->r_attempts) {
-	       old_max_retry = sizeof_field(struct ceph_mds_request_head,
-					    num_retry);
-	       old_max_retry = 1 << (old_max_retry * BITS_PER_BYTE);
-	       if ((old_version && req->r_attempts >= old_max_retry) ||
-		   ((uint32_t)req->r_attempts >= U32_MAX)) {
+	if (req->r_num_sent) {
+		old_max_retry = sizeof_field(struct ceph_mds_request_head,
+					     num_retry);
+		old_max_retry = 1 << (old_max_retry * BITS_PER_BYTE);
+		if ((old_version && req->r_num_sent >= old_max_retry) ||
+		    req->r_num_sent >= U32_MAX) {
 			pr_warn_ratelimited_client(cl, "request tid %llu seq overflow\n",
 						   req->r_tid);
 			return -EMULTIHOP;
-	       }
+		}
 	}
 
 	req->r_attempts++;
+	req->r_num_sent++;
 	if (req->r_inode) {
 		struct ceph_cap *cap =
 			ceph_get_cap_for_mds(ceph_inode(req->r_inode), mds);
@@ -3628,10 +3636,10 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 		if (req->r_target_inode)
 			lhead->ino = cpu_to_le64(ceph_ino(req->r_target_inode));
 
-		lhead->num_retry = req->r_attempts - 1;
+		lhead->num_retry = req->r_num_sent - 1;
 		if (!old_version) {
 			nhead = (struct ceph_mds_request_head*)msg->front.iov_base;
-			nhead->ext_num_retry = cpu_to_le32(req->r_attempts - 1);
+			nhead->ext_num_retry = cpu_to_le32(req->r_num_sent - 1);
 		}
 
 		/* remove cap/dentry releases from message */
@@ -3667,11 +3675,11 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 		flags |= CEPH_MDS_FLAG_WANT_DENTRY;
 	lhead->flags = cpu_to_le32(flags);
 	lhead->num_fwd = req->r_num_fwd;
-	lhead->num_retry = req->r_attempts - 1;
+	lhead->num_retry = req->r_num_sent - 1;
 	if (!old_version) {
 		nhead = (struct ceph_mds_request_head*)msg->front.iov_base;
 		nhead->ext_num_fwd = cpu_to_le32(req->r_num_fwd);
-		nhead->ext_num_retry = cpu_to_le32(req->r_attempts - 1);
+		nhead->ext_num_retry = cpu_to_le32(req->r_num_sent - 1);
 	}
 
 	doutc(cl, " r_parent = %p\n", req->r_parent);
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index ff9ba09f3b59..cea88abd7517 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -420,6 +420,7 @@ struct ceph_mds_request {
 	struct ceph_mds_session *r_session;
 
 	int               r_attempts;   /* resend attempts */
+	u32               r_num_sent;   /* attempts sent, never reset */
 	int               r_num_fwd;    /* number of forward attempts */
 	int               r_resend_mds; /* mds to resend to next, if any*/
 	u32               r_sent_on_mseq; /* cap mseq request was sent at*/

-- 
2.53.0

