From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Wed, 09 Dec 2026 09:32:44 +0000
Subject: [PATCH v2 5/8] libceph: don't receive a reply that was revoked as
 it was handed over
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-libceph-revoke-fixes-v2-5-6708829b13db@uk.ibm.com>
References: <20261209-b4-libceph-revoke-fixes-v2-0-6708829b13db@uk.ibm.com>
In-Reply-To: <20261209-b4-libceph-revoke-fixes-v2-0-6708829b13db@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Milind Changire <mchangir@redhat.com>, 
 Chris J Arges <carges@cloudflare.com>, 
 Andrew DeMaria <ademaria@cloudflare.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Yiming Zhu <zhuyiming@kuaishou.com>, 
 stable@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796816706; l=6176;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=8eCyOrCrmKPVE/s1e7ou390CAyO4inDAe0ZY2Ym4HDA=;
 b=wBxCjKZxcV1xfB5StZSgkHKG1Wv0O2GVCk1nFm91eIp8XJvcf3LOfB8+GJ7mLiRIMlALJBYFm
 qWpYjqakxX5BNkIeE+ydsyKYbv35zdM82RPY4z13EhkaWi2JpN82p+q
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_con_in_msg_alloc() drops the connection's mutex while the alloc_msg
op picks the message to receive into: for an OSD reply, get_reply()
hands over the request's reply message.  A request that finishes in
between, cancelled by a killed reader's task or completed from the
osdmap or timeout work, has its reply revoked with
ceph_msg_revoke_incoming(), which finds that the message isn't the
connection's in_msg yet and does nothing.  The connection then takes it
up and receives the reply into the buffers of a request that has
finished: for an O_DIRECT read, a bio_vec array that has been freed and
user pages that are no longer pinned; for a sync read, a page vector
that has been freed.

Let get_reply() hand the reply over with ceph_msg_hand_over(), which
notes the message in the connection, and have a revoke before the
connection takes it up mark it withdrawn there.  The connection then
skips the message, as it skips a reply to a request it doesn't know.
Both run under the connection's mutex, which get_reply() already takes
to revoke the reply's previous receive.  Messages that alloc_msg ops
don't hand over this way are not affected.

The hand-over is kept in the connection and not in the message, because
a request has one reply message and takes it from one OSD session to
the next when the osdmap moves the request.  The message can then be
handed to the second connection while the first one's worker is still
on its way to take it up, and each connection holds only its own mutex.
With the state in the connection, the first worker finds its own
hand-over withdrawn, or its connection closed, drops its reference and
leaves the second connection's hand-over alone.

Found and fixed with the help of Claude Code, an AI coding assistant.

Fixes: 3d14c5d2b6e1 ("ceph: factor out libceph from Ceph file system")
Cc: stable@vger.kernel.org
Suggested-by: Yiming Zhu <zhuyiming@kuaishou.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/messenger.h |  4 ++++
 net/ceph/messenger.c           | 33 +++++++++++++++++++++++++++++++++
 net/ceph/osd_client.c          |  1 +
 3 files changed, 38 insertions(+)

diff --git a/include/linux/ceph/messenger.h b/include/linux/ceph/messenger.h
index 47abfe624be6..37ac7c21a922 100644
--- a/include/linux/ceph/messenger.h
+++ b/include/linux/ceph/messenger.h
@@ -511,6 +511,8 @@ struct ceph_connection {
 	u64 in_seq, in_seq_acked;  /* last message received, acked */
 
 	struct ceph_msg *in_msg;
+	struct ceph_msg *in_msg_handover;  /* see ceph_msg_hand_over() */
+	bool in_msg_withdrawn;
 	struct ceph_msg *out_msg;        /* sending message (== tail of
 					    out_sent) */
 
@@ -617,6 +619,8 @@ extern void ceph_con_send(struct ceph_connection *con, struct ceph_msg *msg);
 
 extern void ceph_msg_revoke(struct ceph_msg *msg);
 extern void ceph_msg_revoke_incoming(struct ceph_msg *msg);
+extern void ceph_msg_hand_over(struct ceph_msg *msg,
+			       struct ceph_connection *con);
 
 extern void ceph_con_keepalive(struct ceph_connection *con);
 extern bool ceph_con_keepalive_expired(struct ceph_connection *con,
diff --git a/net/ceph/messenger.c b/net/ceph/messenger.c
index 099cd82339fe..71def09ff362 100644
--- a/net/ceph/messenger.c
+++ b/net/ceph/messenger.c
@@ -524,6 +524,8 @@ static void ceph_con_reset_protocol(struct ceph_connection *con)
 		ceph_msg_put(con->in_msg);
 		con->in_msg = NULL;
 	}
+	con->in_msg_handover = NULL;
+	con->in_msg_withdrawn = false;
 	if (con->out_msg) {
 		WARN_ON(con->out_msg->con != con);
 		ceph_msg_put(con->out_msg);
@@ -1906,6 +1908,9 @@ void ceph_msg_revoke_incoming(struct ceph_msg *msg)
 			ceph_con_v1_revoke_incoming(con);
 		ceph_msg_put(con->in_msg);
 		con->in_msg = NULL;
+	} else if (con->in_msg_handover == msg) {
+		dout("%s con %p msg %p withdrawn\n", __func__, con, msg);
+		con->in_msg_withdrawn = true;
 	} else {
 		dout("%s con %p msg %p not current, in_msg %p\n", __func__,
 		     con, msg, con->in_msg);
@@ -1913,6 +1918,22 @@ void ceph_msg_revoke_incoming(struct ceph_msg *msg)
 	mutex_unlock(&con->mutex);
 }
 
+/*
+ * For an alloc_msg op: @con is to receive into @msg.  The connection takes
+ * @msg up once it has its mutex back; ceph_msg_revoke_incoming() before
+ * that withdraws it, and the connection skips the message instead.  The
+ * hand-over is the connection's state, not the message's: a request's
+ * reply message can be handed to another connection in the meantime.
+ */
+void ceph_msg_hand_over(struct ceph_msg *msg, struct ceph_connection *con)
+{
+	mutex_lock(&con->mutex);
+	msg_con_set(msg, con);
+	con->in_msg_handover = msg;
+	con->in_msg_withdrawn = false;
+	mutex_unlock(&con->mutex);
+}
+
 /*
  * Queue a keepalive byte to ensure the tcp connection is alive.
  */
@@ -2145,6 +2166,7 @@ int ceph_con_in_msg_alloc(struct ceph_connection *con,
 			  struct ceph_msg_header *hdr, int *skip)
 {
 	int middle_len = le32_to_cpu(hdr->middle_len);
+	bool withdrawn = false;
 	struct ceph_msg *msg;
 	int ret = 0;
 
@@ -2154,11 +2176,22 @@ int ceph_con_in_msg_alloc(struct ceph_connection *con,
 	mutex_unlock(&con->mutex);
 	msg = con->ops->alloc_msg(con, hdr, skip);
 	mutex_lock(&con->mutex);
+	if (msg && con->in_msg_handover == msg)
+		withdrawn = con->in_msg_withdrawn;
+	con->in_msg_handover = NULL;
+	con->in_msg_withdrawn = false;
 	if (con->state != CEPH_CON_S_OPEN) {
 		if (msg)
 			ceph_msg_put(msg);
 		return -EAGAIN;
 	}
+	if (withdrawn) {
+		dout("%s con %p msg %p withdrawn, skipping\n", __func__, con,
+		     msg);
+		ceph_msg_put(msg);
+		msg = NULL;
+		*skip = 1;
+	}
 	if (msg) {
 		BUG_ON(*skip);
 		msg_con_set(msg, con);
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 22a793a4bdc8..1974f5b99cef 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -5542,6 +5542,7 @@ static struct ceph_msg *get_reply(struct ceph_connection *con,
 
 	m = ceph_msg_get(req->r_reply);
 	m->sparse_read_total = srlen;
+	ceph_msg_hand_over(m, con);
 
 	dout("get_reply tid %lld %p\n", tid, m);
 

-- 
Git-155)

