From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Wed, 09 Dec 2026 09:32:46 +0000
Subject: [PATCH v2 7/8] libceph: revoke a request's reply before unlinking
 it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-libceph-revoke-fixes-v2-7-6708829b13db@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796816706; l=3079;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=p5zAibYCYqA7iNuPVLAZ7ptevPPwD9wwEP9/dAw4RUM=;
 b=U2+Fsez/LCMcZ8opcqvwdbXTFVSPyCi6D+H9SxLFsaimKD1SBGX4ryQSTOvlZrlw423tP73iu
 F3Ng8AoEYnMAEuj3ti1BmBcrLp+mJlZFyAoZf5RGVMBwBKx9W3AySlY
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A request leaves its OSD session when it finishes and when it is to be
sent again elsewhere: an osdmap that starts a new interval or moves its
PG, a redirect, -EAGAIN.  Its reply may be being received on the
session's connection at the time.  For a sparse read the connection's
worker looks the request up at each op of the reply
(prep_next_sparse_read()); it doesn't find it, fails the connection with
-EBADR, and the session is reset with every request on it sent again.
finish_request() revoked the reply only after it had unlinked the
request, and the other paths didn't revoke it at all.

Revoke the reply in unlink_request(), while the request can still be
found.  The callers hold the session's lock or osdc->lock for write,
which get_reply() needs to hand the reply over again.  A reply that
get_reply() handed over just before, and that the connection hasn't
taken up as the message it receives yet, isn't the connection's to
revoke yet: "libceph: don't receive a reply that was revoked as it was
handed over" deals with that window.

Found and fixed with the help of Claude Code, an AI coding assistant.

Fixes: f628d7999727 ("libceph: add sparse read support to OSD client")
Cc: stable@vger.kernel.org
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
---
 net/ceph/osd_client.c | 19 ++++++++++++++-----
 1 file changed, 14 insertions(+), 5 deletions(-)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index da063c24bf0c..5bf9fc6e8c17 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -1475,6 +1475,14 @@ static void unlink_request(struct ceph_osd *osd, struct ceph_osd_request *req)
 	dout("%s osd %p osd%d req %p tid %llu\n", __func__, osd, osd->o_osd,
 	     req, req->r_tid);
 
+	/*
+	 * A reply that is being received for it is of no use now, and the
+	 * connection's worker looks the request up as it goes through a
+	 * sparse reply: revoke it while the request can still be found.
+	 */
+	if (req->r_reply)
+		ceph_msg_revoke_incoming(req->r_reply);
+
 	req->r_osd = NULL;
 	spin_lock(&osd->o_requests_lock);
 	erase_request(&osd->o_requests, req);
@@ -2504,18 +2512,19 @@ static void finish_request(struct ceph_osd_request *req)
 
 	req->r_end_latency = ktime_get();
 
-	if (req->r_osd)
-		unlink_request(req->r_osd, req);
-	atomic_dec(&osdc->num_requests);
-
 	/*
 	 * If an OSD has failed or returned and a request has been sent
 	 * twice, it's possible to get a reply and end up here while the
 	 * request message is queued for delivery.  We will ignore the
 	 * reply, so not a big deal, but better to try and catch it.
+	 * unlink_request() revokes the reply.
 	 */
 	ceph_msg_revoke(req->r_request);
-	ceph_msg_revoke_incoming(req->r_reply);
+	if (req->r_osd)
+		unlink_request(req->r_osd, req);
+	else
+		ceph_msg_revoke_incoming(req->r_reply);
+	atomic_dec(&osdc->num_requests);
 }
 
 static void __complete_request(struct ceph_osd_request *req)

-- 
Git-155)

