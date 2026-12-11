From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 09:39:55 +0100
Subject: [PATCH 3/4] ceph: handle replies that come before the session open
 after it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-session-reset-fixes-v1-3-63caba1e7917@clyso.com>
References: <20261211-ceph-session-reset-fixes-v1-0-63caba1e7917@clyso.com>
In-Reply-To: <20261211-ceph-session-reset-fixes-v1-0-63caba1e7917@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796978402; l=14366;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=pnvEEEq0z+HtwoDsXalB+dzxVQfh6ahssgjMtMZvDqM=;
 b=tfsQIwG8L36gLRV2IERt6FWOSLSsBQu60V+uBALTRtSSUW9mALvF26paJbD9NX7kCud+w0j4y
 U/WgyZ1S+eDAUG8Fsk5UNaNMImzt/4iSSpt927b+sjBd04cv89Xo19s
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the client opens a new session with an MDS that still has its
old one (e.g. after a manual session reset), the MDS can keep that old
session and send the replies to requests of the old connection on the
new one, before it answers the session open.  The requests were kicked
to the new session and wait on its s_waiting list, so handle_reply()
matches them; but s_features is only set from CEPH_SESSION_OPEN, so it
decodes the new-format reply as a legacy one and fails:

  ceph: problem parsing mds trace -5
  ceph: mds parse_reply err -5
  ceph: got corrupt reply mds0(tid:67693)
  ...
  handle_session: mds0 open 00000000b2d1d9a3 state opening seq 68

The open came 28ms after the bad replies, with the old session's seq.
The request then completes with -EIO although the MDS did it, and a
safe reply also unregisters it while it is still on s_waiting.

Such a reply should not just be dropped either: the request would be
sent again after the open, and although the previous commit makes that
a retry, which the MDS answers from its completed requests, it is
better to take the reply the MDS already sent.

No request is sent on a session before its first open, so a reply or
forward that comes before it is always for an earlier attempt.  Keep
those whose request waits on this session (at most one unsafe reply,
one safe reply and one forward per request), and handle them in order
when the open arrives: after s_features is set, but before the session
state becomes OPEN, so that no other thread sends such a request again
meanwhile, and before the waiting requests are woken.  handle_reply()
and handle_forward() take the request off the wait list, under the
same mdsc->mutex section that unregisters, completes or resends it:
a request that got a reply is not sent again, and one that is
unregistered or resent is not left on s_waiting, where the next
__wake_requests() would find it freed or linked twice.
handle_forward() now ignores a forward for a request that has moved to
another session since, as handle_reply() does for replies.

A cap, snap, lease or quota message that comes after a kept message
is kept behind it, so that, e.g., a revoke is not handled before the
reply that issued the cap.  Each kept message is handled only if the
session is still registered, as mds_dispatch() checks for every
message.

If the connection is reset before the open, the kept messages are
dropped once the old connection is closed: the reconnect may reach a
new MDS instance, whose features they may not match.  The requests are
then sent again as retries.  They are dropped too when the open is
rejected, since a rejected session stays registered.

Whether the session has opened is recorded in s_opened rather than read
from s_state: a session that never opened can also be RECONNECTING,
CLOSING or REJECTED, and a CLOSING session that is reopened goes back to
OPENING with its features known and requests in flight.  If the session
goes away without opening, the kept messages are dropped and the
requests are kicked to the next session as before.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 193 ++++++++++++++++++++++++++++++++++++++++++++++++++-
 fs/ceph/mds_client.h |   8 +++
 2 files changed, 198 insertions(+), 3 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 99f1ba799768..4fb630aa39bb 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -66,6 +66,9 @@ struct ceph_reconnect_state {
 
 static void __wake_requests(struct ceph_mds_client *mdsc,
 			    struct list_head *head);
+static void __drop_early_msgs(struct ceph_mds_session *s);
+static void dispatch_session_msg(struct ceph_mds_session *s,
+				 struct ceph_msg *msg);
 static void ceph_cap_release_work(struct work_struct *work);
 static void ceph_cap_reclaim_work(struct work_struct *work);
 static void ceph_mdsc_reset_workfn(struct work_struct *work);
@@ -1141,6 +1144,7 @@ static struct ceph_mds_session *register_session(struct ceph_mds_client *mdsc,
 	refcount_set(&s->s_ref, 1);
 	INIT_LIST_HEAD(&s->s_waiting);
 	INIT_LIST_HEAD(&s->s_unsafe);
+	INIT_LIST_HEAD(&s->s_early_msgs);
 	xa_init(&s->s_delegated_inos);
 	atomic_set(&s->s_num_deleg_inos, 0);
 	INIT_LIST_HEAD(&s->s_cap_releases);
@@ -1172,6 +1176,8 @@ static void __unregister_session(struct ceph_mds_client *mdsc,
 	doutc(mdsc->fsc->client, "mds%d %p\n", s->s_mds, s);
 	BUG_ON(mdsc->sessions[s->s_mds] != s);
 	mdsc->sessions[s->s_mds] = NULL;
+	/* never opened: its requests are kicked to the next session */
+	__drop_early_msgs(s);
 	ceph_con_close(&s->s_con);
 	ceph_put_mds_session(s);
 	atomic_dec(&mdsc->num_sessions);
@@ -4210,6 +4216,14 @@ static void handle_reply(struct ceph_mds_session *session, struct ceph_msg *msg)
 		mutex_unlock(&mdsc->mutex);
 		goto out;
 	}
+	/*
+	 * A reply kept from before the session open (see
+	 * handle_early_msgs()) is for a request that still waits on
+	 * s_waiting.  The MDS has it: don't send it again when the
+	 * session opens, and don't leave it on the list when it is
+	 * unregistered below.
+	 */
+	list_del_init(&req->r_wait);
 
 	/* dup? */
 	if ((test_bit(CEPH_MDS_R_GOT_UNSAFE, &req->r_req_flags) && !head->safe) ||
@@ -4440,6 +4454,21 @@ static void handle_forward(struct ceph_mds_client *mdsc,
 		doutc(cl, "forward tid %llu to mds%d - req dne\n", tid, next_mds);
 		return;  /* dup reply? */
 	}
+	if (req->r_session != session) {
+		/* for an attempt the request has left behind */
+		mutex_unlock(&mdsc->mutex);
+		doutc(cl, "forward tid %llu on mds%d, now on mds%d\n", tid,
+		      session->s_mds,
+		      req->r_session ? req->r_session->s_mds : -1);
+		ceph_mdsc_put_request(req);
+		return;
+	}
+	/*
+	 * Likewise for a forward kept from before the session open: the
+	 * request is resent, or ends, below; it must not stay on
+	 * s_waiting.
+	 */
+	list_del_init(&req->r_wait);
 
 	if (test_bit(CEPH_MDS_R_ABORTED, &req->r_req_flags)) {
 		doutc(cl, "forward tid %llu aborted, unregistering\n", tid);
@@ -4515,6 +4544,133 @@ static int __decode_session_metadata(void **p, void *end,
 /*
  * handle a mds session control message
  */
+/*
+ * A reply or forward that comes on a session before its first
+ * CEPH_SESSION_OPEN can only be for an attempt sent on an earlier
+ * session with this MDS: no request is sent on a session that has not
+ * opened.  The MDS may have kept that earlier session (e.g. after a
+ * manual session reset) and send the replies to it on the new
+ * connection before it answers the open.  They cannot be decoded yet,
+ * since s_features is only known from the open; and they must not be
+ * dropped, since the request would then be sent again as a new attempt
+ * and the MDS would run it a second time.  Keep the ones for requests
+ * that wait on this session, and handle them right after the open.
+ *
+ * Called with mdsc->mutex held.
+ */
+static bool early_msg_is_safe(struct ceph_msg *msg)
+{
+	struct ceph_mds_reply_head *head = msg->front.iov_base;
+
+	return le16_to_cpu(msg->hdr.type) == CEPH_MSG_CLIENT_REPLY &&
+	       msg->front.iov_len >= sizeof(*head) && head->safe;
+}
+
+/*
+ * Returns true if the message was kept or dropped, false if it is to be
+ * handled now.  A cap, snap, lease or quota message that comes after a
+ * kept one is kept too, behind it, so that it is not handled before the
+ * reply that it may refer to (e.g. a revoke of a cap that the reply
+ * issues).
+ */
+static bool __hold_early_msg(struct ceph_mds_session *s, struct ceph_msg *msg)
+{
+	struct ceph_mds_client *mdsc = s->s_mdsc;
+	int type = le16_to_cpu(msg->hdr.type);
+	u64 tid = le64_to_cpu(msg->hdr.tid);
+	struct ceph_mds_request *req;
+	struct ceph_msg *old;
+	bool hold;
+
+	switch (type) {
+	case CEPH_MSG_CLIENT_REPLY:
+	case CEPH_MSG_CLIENT_REQUEST_FORWARD:
+		break;
+	case CEPH_MSG_CLIENT_CAPS:
+	case CEPH_MSG_CLIENT_SNAP:
+	case CEPH_MSG_CLIENT_LEASE:
+	case CEPH_MSG_CLIENT_QUOTA:
+		if (list_empty(&s->s_early_msgs))
+			return false;
+		doutc(mdsc->fsc->client,
+		      "mds%d holding %s behind a reply before session open\n",
+		      s->s_mds, ceph_msg_type_name(type));
+		list_add_tail(&ceph_msg_get(msg)->list_head, &s->s_early_msgs);
+		return true;
+	default:
+		return false;
+	}
+
+	req = lookup_get_request(mdsc, tid);
+	hold = req && req->r_session == s;
+	if (req)
+		ceph_mdsc_put_request(req);
+	/* at most one unsafe reply, one safe reply and one forward per tid */
+	list_for_each_entry(old, &s->s_early_msgs, list_head) {
+		if (hold && le64_to_cpu(old->hdr.tid) == tid &&
+		    old->hdr.type == msg->hdr.type &&
+		    early_msg_is_safe(old) == early_msg_is_safe(msg)) {
+			hold = false;
+			break;
+		}
+	}
+	doutc(mdsc->fsc->client, "mds%d %s %s tid %llu before session open\n",
+	      s->s_mds, hold ? "holding" : "dropping",
+	      ceph_msg_type_name(le16_to_cpu(msg->hdr.type)), tid);
+	if (hold)
+		list_add_tail(&ceph_msg_get(msg)->list_head, &s->s_early_msgs);
+	return true;
+}
+
+/*
+ * Drop what __hold_early_msg() kept, when the session goes away, or its
+ * connection is reset, before it opened.  The requests they were for
+ * are sent again, as retries, which the MDS answers from its completed
+ * requests if it has done them.
+ *
+ * Called with mdsc->mutex held.
+ */
+static void __drop_early_msgs(struct ceph_mds_session *s)
+{
+	struct ceph_msg *msg, *tmp;
+
+	list_for_each_entry_safe(msg, tmp, &s->s_early_msgs, list_head) {
+		list_del_init(&msg->list_head);
+		ceph_msg_put(msg);
+	}
+}
+
+/*
+ * Handle what __hold_early_msg() kept, in the order it came.  Called
+ * from the dispatch of the open, before the session is seen as open,
+ * so no later message of this connection is handled before them, and
+ * a request they are for is not sent again meanwhile: until the state
+ * changes, __do_request() puts it back on s_waiting.
+ */
+static void handle_early_msgs(struct ceph_mds_session *session)
+{
+	struct ceph_mds_client *mdsc = session->s_mdsc;
+	struct ceph_msg *msg, *tmp;
+	LIST_HEAD(msgs);
+
+	mutex_lock(&mdsc->mutex);
+	list_splice_init(&session->s_early_msgs, &msgs);
+	mutex_unlock(&mdsc->mutex);
+
+	list_for_each_entry_safe(msg, tmp, &msgs, list_head) {
+		bool registered;
+
+		list_del_init(&msg->list_head);
+		/* as mds_dispatch() does for each message */
+		mutex_lock(&mdsc->mutex);
+		registered = __verify_registered_session(mdsc, session) >= 0;
+		mutex_unlock(&mdsc->mutex);
+		if (registered)
+			dispatch_session_msg(session, msg);
+		ceph_msg_put(msg);
+	}
+}
+
 static void handle_session(struct ceph_mds_session *session,
 			   struct ceph_msg *msg)
 {
@@ -4675,6 +4831,7 @@ static void handle_session(struct ceph_mds_session *session,
 		mdsc->s_cap_auths = cap_auths;
 
 		session->s_features = features;
+		session->s_opened = true;
 		if (test_bit(CEPHFS_FEATURE_METRIC_COLLECT,
 			     &session->s_features))
 			ceph_metric_bind_session(mdsc, session);
@@ -4683,10 +4840,20 @@ static void handle_session(struct ceph_mds_session *session,
 		ceph_get_mds_session(session);
 		__unregister_session(mdsc, session);
 	}
+	/* stays registered: don't keep them until it goes away */
+	if (op == CEPH_SESSION_REJECT)
+		__drop_early_msgs(session);
 	/* FIXME: this ttl calculation is generous */
 	session->s_ttl = jiffies + HZ*mdsc->mdsmap->m_session_autoclose;
 	mutex_unlock(&mdsc->mutex);
 
+	/*
+	 * Before the session is seen as open and its waiting requests are
+	 * sent: some of them may be done already.
+	 */
+	if (op == CEPH_SESSION_OPEN)
+		handle_early_msgs(session);
+
 	mutex_lock(&session->s_mutex);
 
 	doutc(cl, "mds%d %s %p state %s seq %llu\n", mds,
@@ -5349,6 +5516,13 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		shrink_dcache_parent(mdsc->fsc->sb->s_root);
 
 	ceph_con_close(&session->s_con);
+	/*
+	 * Kept messages are from the old connection, and may not match a
+	 * new MDS instance: drop them once that connection is closed.
+	 */
+	mutex_lock(&mdsc->mutex);
+	__drop_early_msgs(session);
+	mutex_unlock(&mdsc->mutex);
 	ceph_con_open(&session->s_con,
 		      CEPH_ENTITY_TYPE_MDS, mds,
 		      ceph_mdsmap_get_addr(mdsc->mdsmap, mds));
@@ -7278,7 +7452,6 @@ static void mds_dispatch(struct ceph_connection *con, struct ceph_msg *msg)
 	struct ceph_mds_session *s = con->private;
 	struct ceph_mds_client *mdsc = s->s_mdsc;
 	struct ceph_client *cl = mdsc->fsc->client;
-	int type = le16_to_cpu(msg->hdr.type);
 
 	mutex_lock(&mdsc->mutex);
 	if (__verify_registered_session(mdsc, s) < 0) {
@@ -7287,8 +7460,24 @@ static void mds_dispatch(struct ceph_connection *con, struct ceph_msg *msg)
 		mutex_unlock(&mdsc->mutex);
 		goto out;
 	}
+	if (!s->s_opened && __hold_early_msg(s, msg)) {
+		mutex_unlock(&mdsc->mutex);
+		goto out;
+	}
 	mutex_unlock(&mdsc->mutex);
 
+	dispatch_session_msg(s, msg);
+out:
+	ceph_msg_put(msg);
+}
+
+static void dispatch_session_msg(struct ceph_mds_session *s,
+				 struct ceph_msg *msg)
+{
+	struct ceph_mds_client *mdsc = s->s_mdsc;
+	struct ceph_client *cl = mdsc->fsc->client;
+	int type = le16_to_cpu(msg->hdr.type);
+
 	switch (type) {
 	case CEPH_MSG_MDS_MAP:
 		ceph_mdsc_handle_mdsmap(mdsc, msg);
@@ -7322,8 +7511,6 @@ static void mds_dispatch(struct ceph_connection *con, struct ceph_msg *msg)
 		pr_err_client(cl, "received unknown message type %d %s\n",
 			      type, ceph_msg_type_name(type));
 	}
-out:
-	ceph_msg_put(msg);
 }
 
 /*
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index cea88abd7517..78183427825c 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -299,6 +299,14 @@ struct ceph_mds_session {
 
 	struct list_head  s_waiting;  /* waiting requests */
 	struct list_head  s_unsafe;   /* unsafe requests */
+
+	/*
+	 * Replies and forwards that came before the first
+	 * CEPH_SESSION_OPEN, when s_features was not known yet; handled
+	 * right after the open.  Both under mdsc->mutex.
+	 */
+	struct list_head  s_early_msgs;
+	bool		  s_opened;
 	struct xarray	  s_delegated_inos;
 	atomic_t	  s_num_deleg_inos;
 };

-- 
2.53.0

