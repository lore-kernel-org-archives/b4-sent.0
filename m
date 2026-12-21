From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 12:05:42 +0100
Subject: [PATCH v2 6/6] ceph: take the MDS's message count on the first
 open of a session
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-session-reset-fixes-v2-6-1e25b17ed818@clyso.com>
References: <20261221-ceph-session-reset-fixes-v2-0-1e25b17ed818@clyso.com>
In-Reply-To: <20261221-ceph-session-reset-fixes-v2-0-1e25b17ed818@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797851142; l=2656;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=Kw6MVAHc3qEsgPTu6VMLRlEBEssCWsb2snAEvkNVAS4=;
 b=wicIkbpmPrsPILeX0lNuuFQ6vInHhuSD2SvRmYNf3AVjQ1y9FNn/331XC58YaOy47GiT7y99M
 Wnev5FrMcQmDe8nqEIWcU2fWRQqlyx9dfg46kG9WpE5uIdexgvp6oH0
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an MDS still has the session of a client that opens a new one,
e.g. after a session reset whose close it did not process, it answers
the open with an OPEN that carries the number of cap, snap, lease and
quota messages it has sent on the session, over both connections.  We
take that number as our count only if we have counted no message yet.
But the MDS may send such messages on the new connection before the
OPEN, e.g. a revoke of a cap it holds for us, and we count them.  Our
count then stays below the MDS's: the MDS drops our next close of the
session ("old push seq ... dropping"), so the unmount waits for
mount_timeout, and the next session reset leaves the session open on
the MDS.

The OPEN comes after the messages that it counts on this connection,
so take its count on our first open of the session.

Fixes: 300e42a2e79e ("ceph: add session already open notify support")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 11 ++++++++---
 1 file changed, 8 insertions(+), 3 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index f876ca954091..9bfae1558254 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -4739,7 +4739,7 @@ static void handle_session(struct ceph_mds_session *session,
 	struct ceph_mds_client *mdsc = session->s_mdsc;
 	struct ceph_client *cl = mdsc->fsc->client;
 	int mds = session->s_mds;
-	bool closed_by_mds;
+	bool closed_by_mds, first_open;
 	int msg_version = le16_to_cpu(msg->hdr.version);
 	void *p = msg->front.iov_base;
 	void *end = p + msg->front.iov_len;
@@ -4961,6 +4961,7 @@ static void handle_session(struct ceph_mds_session *session,
 			ceph_subvolume_metrics_enable(&mdsc->subvol_metrics, true);
 		else
 			ceph_subvolume_metrics_enable(&mdsc->subvol_metrics, false);
+		first_open = session->s_state == CEPH_MDS_SESSION_OPENING;
 		if (session->s_state == CEPH_MDS_SESSION_OPEN) {
 			pr_notice_client(cl, "mds%d is already opened\n",
 					 session->s_mds);
@@ -4975,9 +4976,13 @@ static void handle_session(struct ceph_mds_session *session,
 		/*
 		 * The connection maybe broken and the session in client
 		 * side has been reinitialized, need to update the seq
-		 * anyway.
+		 * anyway.  The MDS counts what it sent on the session it
+		 * kept, and sends its count after what it sent on this
+		 * connection before the open, which we have counted too:
+		 * take its count on our first open, not only when we
+		 * counted none.
 		 */
-		if (!session->s_seq && seq)
+		if (seq && (first_open || !session->s_seq))
 			session->s_seq = seq;
 
 		wake = 1;

-- 
2.53.0

