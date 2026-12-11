From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 01:54:49 +0100
Subject: [PATCH v10 1/6] ceph: remove the unused r_sent_on_mseq
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-mdsc-mutex-optimization-v10-1-ce044bae2619@clyso.com>
References: <20261211-ceph-mdsc-mutex-optimization-v10-0-ce044bae2619@clyso.com>
In-Reply-To: <20261211-ceph-mdsc-mutex-optimization-v10-0-ce044bae2619@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796950491; l=3137;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=/Jwdm+T/XRzLfMlNZ0Zl3WekWXuG3Z1HUiYFK+eM4Sk=;
 b=7GJLlAs6bIiVlvGKQL/4+ltAXdRJWtj82+J0MLhUrY3JhXGBMKSTO1xXpxaVQ0EVUZa9fZAN5
 a/K4dXxCb2WBClJmao8ybOkm2jhq9VxD4R20rXSJ+CZ+fMFyMrSBCc4
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__prepare_send_request() stores the target cap's mseq in
req->r_sent_on_mseq, but the cap returned by ceph_get_cap_for_mds()
is read after i_ceph_lock is dropped and may already be freed.
Nothing reads the field, so remove it, and ceph_get_cap_for_mds(),
its only user.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       | 10 ----------
 fs/ceph/mds_client.c | 10 ----------
 fs/ceph/mds_client.h |  1 -
 fs/ceph/super.h      |  2 --
 4 files changed, 23 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index cc8748f7e0bd..2431e48a62ff 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -456,16 +456,6 @@ struct ceph_cap *__get_cap_for_mds(struct ceph_inode_info *ci, int mds)
 	return NULL;
 }
 
-struct ceph_cap *ceph_get_cap_for_mds(struct ceph_inode_info *ci, int mds)
-{
-	struct ceph_cap *cap;
-
-	spin_lock(&ci->i_ceph_lock);
-	cap = __get_cap_for_mds(ci, mds);
-	spin_unlock(&ci->i_ceph_lock);
-	return cap;
-}
-
 /*
  * Called under i_ceph_lock.
  */
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 1f63ef0736de..67d759fd6e7c 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -3568,7 +3568,6 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 				  struct ceph_mds_request *req,
 				  bool drop_cap_releases)
 {
-	int mds = session->s_mds;
 	struct ceph_mds_client *mdsc = session->s_mdsc;
 	struct ceph_client *cl = mdsc->fsc->client;
 	struct ceph_mds_request_head_legacy *lhead;
@@ -3596,15 +3595,6 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 	}
 
 	req->r_attempts++;
-	if (req->r_inode) {
-		struct ceph_cap *cap =
-			ceph_get_cap_for_mds(ceph_inode(req->r_inode), mds);
-
-		if (cap)
-			req->r_sent_on_mseq = cap->mseq;
-		else
-			req->r_sent_on_mseq = -1;
-	}
 	doutc(cl, "%p tid %lld %s (attempt %d)\n", req, req->r_tid,
 	      ceph_mds_op_name(req->r_op), req->r_attempts);
 
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index ff9ba09f3b59..1ead78c72da7 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -422,7 +422,6 @@ struct ceph_mds_request {
 	int               r_attempts;   /* resend attempts */
 	int               r_num_fwd;    /* number of forward attempts */
 	int               r_resend_mds; /* mds to resend to next, if any*/
-	u32               r_sent_on_mseq; /* cap mseq request was sent at*/
 	u64		  r_deleg_ino;
 
 	struct list_head  r_wait;
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index ea6f0af6c86b..8a441e9ec09c 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -1420,8 +1420,6 @@ void ceph_kick_flushing_inode_caps(struct ceph_mds_session *session,
 				   struct ceph_inode_info *ci);
 extern struct ceph_cap *__get_cap_for_mds(struct ceph_inode_info *ci,
 					  int mds);
-extern struct ceph_cap *ceph_get_cap_for_mds(struct ceph_inode_info *ci,
-					     int mds);
 extern void ceph_take_cap_refs(struct ceph_inode_info *ci, int caps,
 				bool snap_rwsem_locked);
 extern void ceph_get_cap_refs(struct ceph_inode_info *ci, int caps);

-- 
2.53.0

