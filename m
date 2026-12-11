From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 08:03:14 +0100
Subject: [PATCH v2 1/4] libceph: let a dispatcher tell whether its
 connection was closed since
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-mdsmap-dispatch-stall-v2-1-34a0793914af@clyso.com>
References: <20261211-ceph-mdsmap-dispatch-stall-v2-0-34a0793914af@clyso.com>
In-Reply-To: <20261211-ceph-mdsmap-dispatch-stall-v2-0-34a0793914af@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796972606; l=3923;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=2sUGcdAoXJRdnQ6BYwIZatfyhqOzyuRa7LX1C74Ly90=;
 b=TeS3a7COCJqbMD5QwEfiyD437rnPfQRPCxDdXuTEKB6bba9dIYYksUBw3kCGDfKuBpnmiHmkK
 NzCdj+8ZBdyBy+/sO8TUVSkFfbHJ7hI5CnuJBWArd5IhANe0Ieg1Pk1
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The connection worker drops con->mutex before it hands a message to
ops->dispatch(), or a peer reset to ops->peer_reset().  A
ceph_con_close() (and ceph_con_open() to a new address) can run in
that window, and the callback cannot tell that the message it is
handling belongs to the session that close ended.

CephFS needs this once the MDS reconnect is no longer done from the
monitor dispatch: a reply or cap message from the old MDS daemon must
not be applied after the reconnect to the new one was built.

Count the closes in con->gen, under con->mutex, and record the count
in con->dispatch_gen when a message or reset is taken for dispatch.
ceph_con_dispatch_stale() compares the two.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 include/linux/ceph/messenger.h | 19 +++++++++++++++++++
 net/ceph/messenger.c           |  2 ++
 net/ceph/messenger_v1.c        |  1 +
 net/ceph/messenger_v2.c        |  1 +
 4 files changed, 23 insertions(+)

diff --git a/include/linux/ceph/messenger.h b/include/linux/ceph/messenger.h
index 37ac7c21a922..52d96f5a6893 100644
--- a/include/linux/ceph/messenger.h
+++ b/include/linux/ceph/messenger.h
@@ -497,6 +497,15 @@ struct ceph_connection {
 
 	struct mutex mutex;
 
+	/*
+	 * Bumped by ceph_con_close() under #mutex.  #dispatch_gen is the
+	 * value it had when the message (or peer reset) being handed to
+	 * ops->dispatch (->peer_reset) was received: the connection worker
+	 * runs one at a time, so it's stable while that callback runs.
+	 */
+	u32 gen;
+	u32 dispatch_gen;
+
 	/* out queue */
 
 	/**
@@ -615,6 +624,16 @@ extern void ceph_con_open(struct ceph_connection *con,
 			  struct ceph_entity_addr *addr);
 extern bool ceph_con_opened(struct ceph_connection *con);
 extern void ceph_con_close(struct ceph_connection *con);
+
+/*
+ * Called from ops->dispatch or ops->peer_reset: true if the connection
+ * was closed (and perhaps reopened) after the message or reset was
+ * received, i.e. it is from the session that ceph_con_close() ended.
+ */
+static inline bool ceph_con_dispatch_stale(struct ceph_connection *con)
+{
+	return READ_ONCE(con->gen) != con->dispatch_gen;
+}
 extern void ceph_con_send(struct ceph_connection *con, struct ceph_msg *msg);
 
 extern void ceph_msg_revoke(struct ceph_msg *msg);
diff --git a/net/ceph/messenger.c b/net/ceph/messenger.c
index 71def09ff362..726bcfe1b137 100644
--- a/net/ceph/messenger.c
+++ b/net/ceph/messenger.c
@@ -611,6 +611,7 @@ void ceph_con_close(struct ceph_connection *con)
 	ceph_con_reset_protocol(con);
 	ceph_con_reset_session(con);
 	cancel_con(con);
+	WRITE_ONCE(con->gen, con->gen + 1);
 	mutex_unlock(&con->mutex);
 }
 EXPORT_SYMBOL(ceph_con_close);
@@ -1460,6 +1461,7 @@ void ceph_con_process_message(struct ceph_connection *con)
 		con->peer_name = msg->hdr.src;
 
 	con->in_seq++;
+	con->dispatch_gen = con->gen;
 	mutex_unlock(&con->mutex);
 
 	dout("===== %p %llu from %s%lld %d=%s len %d+%d+%d (%u %u %u) =====\n",
diff --git a/net/ceph/messenger_v1.c b/net/ceph/messenger_v1.c
index 97834245321f..64f1bd51134f 100644
--- a/net/ceph/messenger_v1.c
+++ b/net/ceph/messenger_v1.c
@@ -886,6 +886,7 @@ static int process_connect(struct ceph_connection *con)
 		prepare_read_connect(con);
 
 		/* Tell ceph about it. */
+		con->dispatch_gen = con->gen;
 		mutex_unlock(&con->mutex);
 		if (con->ops->peer_reset)
 			con->ops->peer_reset(con);
diff --git a/net/ceph/messenger_v2.c b/net/ceph/messenger_v2.c
index 3e57db6e3e69..a2a6a46ad09f 100644
--- a/net/ceph/messenger_v2.c
+++ b/net/ceph/messenger_v2.c
@@ -2843,6 +2843,7 @@ static int process_session_reset(struct ceph_connection *con,
 		ceph_pr_addr(&con->peer_addr));
 	ceph_con_reset_session(con);
 
+	con->dispatch_gen = con->gen;
 	mutex_unlock(&con->mutex);
 	if (con->ops->peer_reset)
 		con->ops->peer_reset(con);

-- 
2.53.0

