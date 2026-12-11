From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 01:54:50 +0100
Subject: [PATCH v10 2/6] ceph: drop the async unlink inode reference if the
 request is not submitted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-mdsc-mutex-optimization-v10-2-ce044bae2619@clyso.com>
References: <20261211-ceph-mdsc-mutex-optimization-v10-0-ce044bae2619@clyso.com>
In-Reply-To: <20261211-ceph-mdsc-mutex-optimization-v10-0-ce044bae2619@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796950491; l=2764;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=qKa8cslJBxS4Zpq9TomdbTeNWYqLCtlUxDDHx9wK3bE=;
 b=Em3zFPuZJAgLrycMpqNGI+SX3nCBgLQI/TQUbeDwfrLVpLGvDV6zu08BBzJmbJuYs9GvksvN5
 p5NxxHi4HsjDUwfXGOBmTqMo6UIGo44OpmJgbzNWzPmnE/nVf4LBw8i
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An async unlink takes an inode reference in r_old_inode that
ceph_async_unlink_cb() drops, but the callback only runs once the
request reaches the dispatch path.  If ceph_mdsc_submit_request()
fails earlier (an interrupted wait for an async create, or a failed
cap reservation), the reference leaks and umount reports a busy inode.

Set CEPH_MDS_R_SUBMITTED once the request is registered and handed to
the dispatch path, and let ceph_unlink() drop the reference itself
when it is not set.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/dir.c        | 11 +++++++++++
 fs/ceph/mds_client.c |  2 ++
 fs/ceph/mds_client.h |  7 +++++++
 3 files changed, 20 insertions(+)

diff --git a/fs/ceph/dir.c b/fs/ceph/dir.c
index 232e9089543a..18a701f7bffc 100644
--- a/fs/ceph/dir.c
+++ b/fs/ceph/dir.c
@@ -1468,6 +1468,17 @@ static int ceph_unlink(struct inode *dir, struct dentry *dentry)
 			di->flags &= ~CEPH_DENTRY_ASYNC_UNLINK;
 			spin_unlock(&dentry->d_lock);
 
+			/*
+			 * ceph_async_unlink_cb() drops the r_old_inode
+			 * reference, but it only runs for a request that
+			 * reached the dispatch path.
+			 */
+			if (!test_bit(CEPH_MDS_R_SUBMITTED,
+				      &req->r_req_flags)) {
+				iput(req->r_old_inode);
+				req->r_old_inode = NULL;
+			}
+
 			if (err == -EJUKEBOX) {
 				try_async = false;
 				ceph_mdsc_put_request(req);
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 67d759fd6e7c..1a5906ff22b9 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -4011,6 +4011,8 @@ int ceph_mdsc_submit_request(struct ceph_mds_client *mdsc, struct inode *dir,
 	doutc(cl, "submit_request on %p for inode %p\n", req, dir);
 	mutex_lock(&mdsc->mutex);
 	__register_request(mdsc, req, dir);
+	if (!req->r_err)
+		set_bit(CEPH_MDS_R_SUBMITTED, &req->r_req_flags);
 	trace_ceph_mdsc_submit_request(mdsc, req);
 	__do_request(mdsc, req);
 	err = req->r_err;
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index 1ead78c72da7..f649637f1374 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -361,6 +361,13 @@ struct ceph_mds_request {
 #define CEPH_MDS_R_ASYNC		(8) /* async request */
 #define CEPH_MDS_R_FSCRYPT_FILE		(9) /* must marshal fscrypt_file field */
 #define CEPH_MDS_R_LOOKUP_HANDOFF	(10) /* r_dentry in-lookup, owned by the reply */
+/*
+ * Set by ceph_mdsc_submit_request() once the request has been
+ * registered and handed to the dispatch path, which from then on
+ * completes it, and runs r_callback, on every outcome.  Without it the
+ * submitter still owns whatever r_callback would have released.
+ */
+#define CEPH_MDS_R_SUBMITTED		(11)
 	unsigned long	r_req_flags;
 
 	struct mutex r_fill_mutex;

-- 
2.53.0

