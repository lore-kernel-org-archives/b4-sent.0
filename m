From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 01:54:53 +0100
Subject: [PATCH v10 5/6] ceph: publish a request attempt when it is queued
 on the connection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-mdsc-mutex-optimization-v10-5-ce044bae2619@clyso.com>
References: <20261211-ceph-mdsc-mutex-optimization-v10-0-ce044bae2619@clyso.com>
In-Reply-To: <20261211-ceph-mdsc-mutex-optimization-v10-0-ce044bae2619@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796950491; l=7002;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=l64rTscGHQBn0tGL5qVU++jWtFcljny8N00Bkhcmt4A=;
 b=h5Fw1l4dxTUy5wZV1zkl+ALyc8QPdzk+LfBk4ymla6Sh4PZy0fNDt4X60FFz60UD1ZbcUFMRF
 4L5aA9tGuR6AMnXWUJHI38tk5eOQG8iedv31A1x19MQIHLJkfuIYlkQ
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The lock interrupt path, the oldest_client_tid stamp and the
SETFILELOCK wait flag use r_session, or the time the message was
built, as a proxy for "the MDS may have seen this attempt".  That only
holds while the message is built and queued in one mdsc->mutex
critical section.

Add __queue_request(), which stamps oldest_client_tid and the
SETFILELOCK wait flag, sets CEPH_MDS_R_QUEUED and queues the message,
all under mdsc->mutex.  Clear the flag wherever an attempt is dropped
(handle_forward(), cleanup_session_requests()), and let the lock
interrupt path test it instead of r_session.

One visible change: a SETFILELOCK that was parked on a session wait
list and never queued is now aborted when its waiter is interrupted,
instead of being sent with an interrupt request after it.  The next
patch builds the message without mdsc->mutex and keeps only this step
under it.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/locks.c      | 11 +++++++---
 fs/ceph/mds_client.c | 61 ++++++++++++++++++++++++++++++++++++++++++++++------
 fs/ceph/mds_client.h |  8 +++++++
 3 files changed, 70 insertions(+), 10 deletions(-)

diff --git a/fs/ceph/locks.c b/fs/ceph/locks.c
index 4ddf38d88f80..c6dc22922a87 100644
--- a/fs/ceph/locks.c
+++ b/fs/ceph/locks.c
@@ -193,10 +193,15 @@ static int ceph_lock_wait_for_completion(struct ceph_mds_client *mdsc,
 	mutex_lock(&mdsc->mutex);
 	if (test_bit(CEPH_MDS_R_GOT_RESULT, &req->r_req_flags)) {
 		err = 0;
-	} else if (!req->r_session) {
+	} else if (!test_bit(CEPH_MDS_R_QUEUED, &req->r_req_flags)) {
 		/*
-		 * haven't sent the request, so the MDS can't have granted
-		 * the lock: abort it.
+		 * The current attempt hasn't been queued on the session
+		 * connection, and an earlier one, if any, was dropped by a
+		 * forward or a session teardown, so the MDS isn't waiting
+		 * on it and can't have granted the lock: abort it.  The
+		 * attempt is checked under mdsc->mutex again before it is
+		 * queued, and is not sent.  r_session can't tell: it is
+		 * set as soon as the target MDS is chosen.
 		 *
 		 * ensure we aren't running concurrently with
 		 * ceph_fill_trace or ceph_readdir_prepopulate, which
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index d6b6053fef9f..62dca8eeac43 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -1949,8 +1949,10 @@ static void cleanup_session_requests(struct ceph_mds_client *mdsc,
 	idx = 0;
 	xa_for_each(&mdsc->request_tree, idx, req) {
 		if (req->r_session &&
-		    req->r_session->s_mds == session->s_mds)
+		    req->r_session->s_mds == session->s_mds) {
 			req->r_attempts = 0;
+			clear_bit(CEPH_MDS_R_QUEUED, &req->r_req_flags);
+		}
 	}
 	mutex_unlock(&mdsc->mutex);
 }
@@ -3651,9 +3653,9 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 	}
 	req->r_request = msg;
 
+	/* oldest_client_tid is written by __queue_request() */
 	lhead = find_legacy_request_head(msg->front.iov_base,
 					 session->s_con.peer_features);
-	lhead->oldest_client_tid = cpu_to_le64(__get_oldest_tid(mdsc));
 	if (test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags))
 		flags |= CEPH_MDS_FLAG_REPLAY;
 	if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags))
@@ -3673,6 +3675,51 @@ static int __prepare_send_request(struct ceph_mds_session *session,
 	return 0;
 }
 
+/*
+ * Queue the message of the current attempt of @req on @session.  This
+ * is the point at which the attempt is published to the MDS, so the
+ * fields whose value depends on what has been queued before it are
+ * written here, under mdsc->mutex, rather than when the message is
+ * built:
+ *
+ *  - oldest_client_tid: the MDS trims its completed-request records
+ *    below it, and takes 0 as "trim them all".  The value must cover
+ *    every request queued on the connection before this one.
+ *  - the wait flag of a SETFILELOCK: ceph_lock_wait_for_completion()
+ *    clears r_args.filelock_change.wait under mdsc->mutex when the
+ *    waiter is interrupted, and decides whether to send a separate
+ *    interrupt request from CEPH_MDS_R_QUEUED.
+ *
+ * The replay of an unsafe request keeps its original message.
+ */
+static void __queue_request(struct ceph_mds_client *mdsc,
+			    struct ceph_mds_session *session,
+			    struct ceph_mds_request *req)
+{
+	struct ceph_msg *msg = req->r_request;
+
+	lockdep_assert_held(&mdsc->mutex);
+
+	if (!test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags)) {
+		struct ceph_mds_request_head_legacy *lhead;
+
+		lhead = find_legacy_request_head(msg->front.iov_base,
+						 session->s_con.peer_features);
+		lhead->oldest_client_tid =
+			cpu_to_le64(__get_oldest_tid(mdsc));
+		if (req->r_op == CEPH_MDS_OP_SETFILELOCK)
+			lhead->args.filelock_change.wait =
+				req->r_args.filelock_change.wait;
+	}
+
+	set_bit(CEPH_MDS_R_QUEUED, &req->r_req_flags);
+	ceph_msg_get(msg);
+	ceph_con_send(&session->s_con, msg);
+}
+
+/*
+ * called under mdsc->mutex
+ */
 static int __send_request(struct ceph_mds_session *session,
 			  struct ceph_mds_request *req,
 			  bool drop_cap_releases)
@@ -3682,10 +3729,8 @@ static int __send_request(struct ceph_mds_session *session,
 	trace_ceph_mdsc_send_request(session, req);
 
 	err = __prepare_send_request(session, req, drop_cap_releases);
-	if (!err) {
-		ceph_msg_get(req->r_request);
-		ceph_con_send(&session->s_con, req->r_request);
-	}
+	if (!err)
+		__queue_request(session->s_mdsc, session, req);
 
 	return err;
 }
@@ -3806,8 +3851,9 @@ static void __do_request(struct ceph_mds_client *mdsc,
 				trace_ceph_mdsc_suspend_request(mdsc, session, req,
 								ceph_mdsc_suspend_reason_rejected);
 				list_add(&req->r_wait, &mdsc->waiting_for_map);
-			} else
+			} else {
 				err = -EACCES;
+			}
 			goto out_session;
 		}
 
@@ -4451,6 +4497,7 @@ static void handle_forward(struct ceph_mds_client *mdsc,
 		BUG_ON(req->r_err);
 		BUG_ON(test_bit(CEPH_MDS_R_GOT_RESULT, &req->r_req_flags));
 		req->r_attempts = 0;
+		clear_bit(CEPH_MDS_R_QUEUED, &req->r_req_flags);
 		req->r_num_fwd = fwd_seq;
 		req->r_resend_mds = next_mds;
 		put_request_session(req);
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index 85091a4a78df..ee7c9bb10977 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -367,6 +367,14 @@ struct ceph_mds_request {
  * submitter still owns whatever r_callback would have released.
  */
 #define CEPH_MDS_R_SUBMITTED		(11)
+/*
+ * The current attempt has been queued on the session connection with
+ * ceph_con_send(), so the MDS may act on it.  Set by __queue_request()
+ * under mdsc->mutex, cleared under mdsc->mutex when the attempt is
+ * dropped (forward, session teardown).  r_session only names the
+ * route: it is set before the message is built.
+ */
+#define CEPH_MDS_R_QUEUED		(12)
 	unsigned long	r_req_flags;
 
 	struct mutex r_fill_mutex;

-- 
2.53.0

