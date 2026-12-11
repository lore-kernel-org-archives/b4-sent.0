From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 08:03:16 +0100
Subject: [PATCH v2 3/4] ceph: don't bounce an async request back once it
 was submitted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-mdsmap-dispatch-stall-v2-3-34a0793914af@clyso.com>
References: <20261211-ceph-mdsmap-dispatch-stall-v2-0-34a0793914af@clyso.com>
In-Reply-To: <20261211-ceph-mdsmap-dispatch-stall-v2-0-34a0793914af@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796972606; l=5077;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=6gG9NRg2E45sfODwKs95XGF1LV/OpeQrRtqsCqaF7f4=;
 b=NLCC/+vRW6vCi+wDq1Ay+zkYpcWvU/QR03HebO8vqVMnfCDoI2QiceJ+LP+f6tZlq4dLDpE3j
 ePOGOd5HNPhCtsbScfGjwN/H5GxiTbNVvCapKfO98aK10sXfIquJl5d
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__do_request() fails an async request with -EJUKEBOX when its MDS is
not active or has no open session, so that the caller redoes it as a
sync request.  That only works on the first try, from
ceph_mdsc_submit_request().  A forwarded request, or one kicked after a
reconnect, also goes through __do_request(), but by then the async
create or unlink has returned to user space.  ceph_async_create_cb()
and ceph_async_unlink_cb() take -EJUKEBOX as "the caller resubmits"
and do nothing, so the create or unlink is lost without an error.

Mark a request CEPH_MDS_R_SUBMITTED once ceph_mdsc_submit_request()
returns it as queued, and bounce it only before that; later it waits
for the session like a sync request.  A request parked that way can
still be pending at umount: wait_requests() fails it with -EIO, so that
its callback marks the error and wakes the waiters on the inode.
wake_async_create_waiters() then has no session.

Fixes: 3bb48b4142bb ("ceph: add flag to designate that a request is asynchronous")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/file.c       |  4 +++-
 fs/ceph/mds_client.c | 34 ++++++++++++++++++++++++++++++++--
 fs/ceph/mds_client.h |  1 +
 3 files changed, 36 insertions(+), 3 deletions(-)

diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index b3e6da844762..c6620906b1d0 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -608,7 +608,9 @@ static void wake_async_create_waiters(struct inode *inode,
 				      &ci->i_ceph_flags))
 			check_cap = true;
 	}
-	ceph_kick_flushing_inode_caps(session, ci);
+	/* no session when the create failed before it was sent */
+	if (session)
+		ceph_kick_flushing_inode_caps(session, ci);
 	spin_unlock(&ci->i_ceph_lock);
 
 	if (check_cap)
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index f1c025b8b814..66b1a4eb7900 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -3698,6 +3698,21 @@ static int __send_request(struct ceph_mds_session *session,
 	return err;
 }
 
+/*
+ * An async request can't wait for a session: its caps and delegated inode
+ * are bound to the one it was meant for.  On the first try, return
+ * -EJUKEBOX and the caller redoes it as a sync request.  Once submitted
+ * (forwarded, or kicked after a reconnect or a stopped rank), the caller
+ * has gone on as if it had been sent, and nothing would redo it or wake
+ * the waiters on the async create: wait for the session like a sync
+ * request does.
+ */
+static bool async_may_bounce(struct ceph_mds_request *req)
+{
+	return test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags) &&
+	       !test_bit(CEPH_MDS_R_SUBMITTED, &req->r_req_flags);
+}
+
 /*
  * send request, or put it on the appropriate wait list.
  */
@@ -3758,7 +3773,7 @@ static void __do_request(struct ceph_mds_client *mdsc,
 	mds = __choose_mds(mdsc, req, &random);
 	if (mds < 0 ||
 	    ceph_mdsmap_get_state(mdsc->mdsmap, mds) < CEPH_MDS_STATE_ACTIVE) {
-		if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags)) {
+		if (async_may_bounce(req)) {
 			err = -EJUKEBOX;
 			goto finish;
 		}
@@ -3799,7 +3814,7 @@ static void __do_request(struct ceph_mds_client *mdsc,
 		 * inodes are bound to the session. Just return -EJUKEBOX and
 		 * let the caller retry a sync request in that case.
 		 */
-		if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags)) {
+		if (async_may_bounce(req)) {
 			err = -EJUKEBOX;
 			goto out_session;
 		}
@@ -4024,6 +4039,9 @@ int ceph_mdsc_submit_request(struct ceph_mds_client *mdsc, struct inode *dir,
 	trace_ceph_mdsc_submit_request(mdsc, req);
 	__do_request(mdsc, req);
 	err = req->r_err;
+	/* from now on the caller relies on it, see async_may_bounce() */
+	if (!err)
+		set_bit(CEPH_MDS_R_SUBMITTED, &req->r_req_flags);
 	mutex_unlock(&mdsc->mutex);
 	return err;
 }
@@ -6576,6 +6594,18 @@ static void wait_requests(struct ceph_mds_client *mdsc)
 		while ((req = __get_oldest_req(mdsc))) {
 			doutc(cl, "timed out on tid %llu\n", req->r_tid);
 			list_del_init(&req->r_wait);
+			/*
+			 * Nobody waits for an async one: fail it, so that
+			 * its callback marks the inode and wakes its waiters.
+			 */
+			if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags) &&
+			    !test_bit(CEPH_MDS_R_GOT_UNSAFE,
+				      &req->r_req_flags) &&
+			    !test_bit(CEPH_MDS_R_GOT_RESULT,
+				      &req->r_req_flags)) {
+				req->r_err = -EIO;
+				complete_request(mdsc, req);
+			}
 			__unregister_request(mdsc, req);
 		}
 	}
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index ff9ba09f3b59..a685c53ee668 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -361,6 +361,7 @@ struct ceph_mds_request {
 #define CEPH_MDS_R_ASYNC		(8) /* async request */
 #define CEPH_MDS_R_FSCRYPT_FILE		(9) /* must marshal fscrypt_file field */
 #define CEPH_MDS_R_LOOKUP_HANDOFF	(10) /* r_dentry in-lookup, owned by the reply */
+#define CEPH_MDS_R_SUBMITTED		(11) /* submit returned it as queued */
 	unsigned long	r_req_flags;
 
 	struct mutex r_fill_mutex;

-- 
2.53.0

