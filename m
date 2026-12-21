From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 09:16:23 +0100
Subject: [PATCH v4 5/5] ceph: order the cap releases of a request with the
 cap messages
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-drop-stale-wanted-v4-5-da53084d958a@clyso.com>
References: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
In-Reply-To: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797841116; l=10319;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=ra4JnJgmPilTOub7OofmUE1Z4D+5q92PNAXiOKlwT5A=;
 b=6+HBBWQyrzbxxGK8oTJuacYIw5Rz0vCf//5dq3pODbm4QGytYUvHafmUNp/veez8coyO9SnHq
 p3U/iUnAVZpAIEiJDQlUu1ZCfZ66El0P4usGClRKDYf+V3xOKq7p+S0
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A cap release embedded in an MDS request carries the 'wanted' of the
cap at encode time, and the MDS sets the cap's 'wanted' from it as from
a cap message (Locker::process_request_cap_release()).  But the request
is not ordered with the cap messages of the inode: a cap message
prepared after the release may be queued before the request, and one
prepared before it may be queued after it.  The MDS can then keep an
older 'wanted' than the one we recorded last.

Note for each release the inode's cap message ticket at encode time.
Once the request is queued, ceph_cap_release_queued() marks the cap for
resending if a cap message was prepared since, or was not queued yet,
and the delayed work sends its current state after them.  This may send
one message more than needed.

With fault injection both races happen, and the cap state is sent again
in order.  In those tests a later cap message of the client corrected
the MDS anyway, so the stale 'wanted' did not last.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       | 54 +++++++++++++++++++++++++++++++++++++++++++++++++---
 fs/ceph/mds_client.c | 21 +++++++++++++++-----
 fs/ceph/mds_client.h |  3 +++
 fs/ceph/super.h      | 20 +++++++++++++++++--
 4 files changed, 88 insertions(+), 10 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 6304991cc3d6..90497b1ddfea 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -6016,7 +6016,8 @@ int ceph_drop_caps_for_unlink(struct inode *inode)
  * drop.
  */
 int ceph_encode_inode_release(void **p, struct inode *inode,
-			      int mds, int drop, int unless, int force)
+			      int mds, int drop, int unless, int force,
+			      struct ceph_cap_release_order *order)
 {
 	struct ceph_inode_info *ci = ceph_inode(inode);
 	struct ceph_client *cl = ceph_inode_to_client(inode);
@@ -6084,6 +6085,13 @@ int ceph_encode_inode_release(void **p, struct inode *inode,
 			rel->dname_seq = 0;
 			*p += sizeof(*rel);
 			ret = 1;
+
+			/* see ceph_cap_release_queued() */
+			order->inode = inode;
+			order->cap_id = cap->cap_id;
+			order->send_seq = ci->i_cap_send_next;
+			order->behind = READ_ONCE(ci->i_cap_send_done) !=
+					ci->i_cap_send_next;
 		} else {
 			doutc(cl, "%p %llx.%llx cap %p %s (noop)\n",
 			      inode, ceph_vinop(inode), cap,
@@ -6102,13 +6110,15 @@ int ceph_encode_inode_release(void **p, struct inode *inode,
  * @mds: mds that we're speaking to
  * @drop: caps being dropped
  * @unless: unless we have these caps
+ * @order: where to note the cap release, if one is encoded
  *
  * Encode a dentry release into an outgoing request buffer. Returns 1 if the
  * thing was released, or a negative error code otherwise.
  */
 int ceph_encode_dentry_release(void **p, struct dentry *dentry,
 			       struct inode *dir,
-			       int mds, int drop, int unless)
+			       int mds, int drop, int unless,
+			       struct ceph_cap_release_order *order)
 {
 	struct ceph_mds_request_release *rel = *p;
 	struct ceph_dentry_info *di = ceph_dentry(dentry);
@@ -6130,7 +6140,8 @@ int ceph_encode_dentry_release(void **p, struct dentry *dentry,
 		force = 1;
 	spin_unlock(&dentry->d_lock);
 
-	ret = ceph_encode_inode_release(p, dir, mds, drop, unless, force);
+	ret = ceph_encode_inode_release(p, dir, mds, drop, unless, force,
+					order);
 
 	cl = ceph_inode_to_client(dir);
 	spin_lock(&dentry->d_lock);
@@ -6155,6 +6166,43 @@ int ceph_encode_dentry_release(void **p, struct dentry *dentry,
 	return ret;
 }
 
+/*
+ * A request with the cap release of @order has just been queued on
+ * @session.  The release reports the 'wanted' of the cap as it was when
+ * it was encoded, and the MDS sets it as it does from a cap message
+ * (Locker::process_request_cap_release()).  But the request is not
+ * ordered with the cap messages of the inode (see __send_cap()): one
+ * prepared after the release may have been queued before the request,
+ * and one prepared before the release, which was not queued yet then,
+ * comes after it.  Either way the MDS ends up with an older 'wanted'
+ * than the one we recorded in mds_wanted last, and would not hear of
+ * the current one.  Have the delayed work send it again, after every
+ * cap message prepared so far.  A message prepared after the release
+ * and not queued before the request makes this send one more message
+ * than needed, as we cannot tell it apart.
+ *
+ * The request holds a reference to the inode.
+ */
+void ceph_cap_release_queued(struct ceph_mds_session *session,
+			     struct ceph_cap_release_order *order)
+{
+	struct ceph_inode_info *ci = ceph_inode(order->inode);
+	struct ceph_cap *cap;
+
+	spin_lock(&ci->i_ceph_lock);
+	if (order->behind || ci->i_cap_send_next != order->send_seq) {
+		cap = __get_cap_for_mds(ci, session->s_mds);
+		if (cap && cap->cap_id == order->cap_id) {
+			doutc(session->s_mdsc->fsc->client,
+			      "%p %llx.%llx cap %p raced with a request release\n",
+			      order->inode, ceph_vinop(order->inode), cap);
+			cap->resend = true;
+			__cap_delay_requeue_retry(session->s_mdsc, ci);
+		}
+	}
+	spin_unlock(&ci->i_ceph_lock);
+}
+
 static int remove_capsnaps(struct ceph_mds_client *mdsc, struct inode *inode)
 {
 	struct ceph_inode_info *ci = ceph_inode(inode);
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index b849ead7de15..864ca4097e02 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -3486,17 +3486,20 @@ static struct ceph_msg *create_request_message(struct ceph_mds_session *session,
 	/* make note of release offset, in case we need to replay */
 	req->r_request_release_offset = p - msg->front.iov_base;
 
-	/* cap releases */
+	/* cap releases, each with its entry in r_rel_order */
 	releases = 0;
+	req->r_num_rel_order = 0;
 	if (req->r_inode_drop)
 		releases += ceph_encode_inode_release(&p,
 		      req->r_inode ? req->r_inode : d_inode(req->r_dentry),
 		      mds, req->r_inode_drop, req->r_inode_unless,
-		      req->r_op == CEPH_MDS_OP_READDIR);
+		      req->r_op == CEPH_MDS_OP_READDIR,
+		      &req->r_rel_order[releases]);
 	if (req->r_dentry_drop) {
 		ret = ceph_encode_dentry_release(&p, req->r_dentry,
 				req->r_parent, mds, req->r_dentry_drop,
-				req->r_dentry_unless);
+				req->r_dentry_unless,
+				&req->r_rel_order[releases]);
 		if (ret < 0)
 			goto out_err;
 		releases += ret;
@@ -3505,7 +3508,8 @@ static struct ceph_msg *create_request_message(struct ceph_mds_session *session,
 		ret = ceph_encode_dentry_release(&p, req->r_old_dentry,
 				req->r_old_dentry_dir, mds,
 				req->r_old_dentry_drop,
-				req->r_old_dentry_unless);
+				req->r_old_dentry_unless,
+				&req->r_rel_order[releases]);
 		if (ret < 0)
 			goto out_err;
 		releases += ret;
@@ -3513,7 +3517,8 @@ static struct ceph_msg *create_request_message(struct ceph_mds_session *session,
 	if (req->r_old_inode_drop)
 		releases += ceph_encode_inode_release(&p,
 		      d_inode(req->r_old_dentry),
-		      mds, req->r_old_inode_drop, req->r_old_inode_unless, 0);
+		      mds, req->r_old_inode_drop, req->r_old_inode_unless, 0,
+		      &req->r_rel_order[releases]);
 
 	if (drop_cap_releases) {
 		releases = 0;
@@ -3521,6 +3526,7 @@ static struct ceph_msg *create_request_message(struct ceph_mds_session *session,
 	}
 
 	lhead->num_releases = cpu_to_le16(releases);
+	req->r_num_rel_order = releases;
 
 	encode_mclientrequest_tail(&p, req);
 
@@ -3646,6 +3652,7 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 
 		/* remove cap/dentry releases from message */
 		lhead->num_releases = 0;
+		req->r_num_rel_order = 0;
 
 		p = msg->front.iov_base + req->r_request_release_offset;
 		encode_mclientrequest_tail(&p, req);
@@ -3701,8 +3708,12 @@ static int __send_request(struct ceph_mds_session *session,
 
 	err = __prepare_send_request(session, req, drop_cap_releases);
 	if (!err) {
+		int i;
+
 		ceph_msg_get(req->r_request);
 		ceph_con_send(&session->s_con, req->r_request);
+		for (i = 0; i < req->r_num_rel_order; i++)
+			ceph_cap_release_queued(session, &req->r_rel_order[i]);
 	}
 
 	return err;
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index e098960c7a2f..46d9a77da00a 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -392,6 +392,9 @@ struct ceph_mds_request {
 	int r_old_dentry_drop, r_old_dentry_unless;
 	struct inode *r_old_inode;
 	int r_old_inode_drop, r_old_inode_unless;
+	/* the cap releases encoded into r_request, one per record */
+	struct ceph_cap_release_order r_rel_order[4];
+	int r_num_rel_order;
 
 	struct ceph_msg  *r_request;  /* original request */
 	struct ceph_msg  *r_reply;
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index 280c40f78a61..d2756836e645 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -1458,11 +1458,27 @@ extern unsigned long ceph_check_delayed_caps(struct ceph_mds_client *mdsc);
 extern void ceph_flush_dirty_caps(struct ceph_mds_client *mdsc);
 extern void ceph_flush_cap_releases(struct ceph_mds_client *mdsc);
 extern int  ceph_drop_caps_for_unlink(struct inode *inode);
+
+/*
+ * A cap release encoded into a request, to be checked once the request
+ * is queued (see ceph_cap_release_queued()).
+ */
+struct ceph_cap_release_order {
+	struct inode *inode;
+	u64 cap_id;
+	u32 send_seq;	/* i_cap_send_next when the release was encoded */
+	bool behind;	/* a cap message prepared before was not queued yet */
+};
+
 extern int ceph_encode_inode_release(void **p, struct inode *inode,
-				     int mds, int drop, int unless, int force);
+				     int mds, int drop, int unless, int force,
+				     struct ceph_cap_release_order *order);
 extern int ceph_encode_dentry_release(void **p, struct dentry *dn,
 				      struct inode *dir,
-				      int mds, int drop, int unless);
+				      int mds, int drop, int unless,
+				      struct ceph_cap_release_order *order);
+void ceph_cap_release_queued(struct ceph_mds_session *session,
+			     struct ceph_cap_release_order *order);
 
 extern int __ceph_get_caps(struct inode *inode, struct ceph_file_info *fi,
 			   int need, int want, loff_t endoff, int *got);

-- 
2.53.0

