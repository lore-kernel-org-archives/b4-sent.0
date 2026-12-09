From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Wed, 09 Dec 2026 09:32:45 +0000
Subject: [PATCH v2 6/8] libceph: reset the sparse read state when a reply
 starts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-libceph-revoke-fixes-v2-6-6708829b13db@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796816706; l=2834;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=6oOtCGZw5rBdYQKqLiXB5JgnWgJ0HQtUzl8CifSHkio=;
 b=0lAIfUidbR6Qzi6zjr8Xb6SQIZruGXfz9nPRn91Q3LWCgACySo8baA2or7bQnUp6zDsUxqakG
 kfl9WXz/y5FCMUYuTb3ZiXCPK2udslViRSm2aA6D5eRmxS1vcB64AYC
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An OSD session's sparse read state (o_sparse_read, o_sparse_op_idx)
belongs to the reply that the connection's worker is receiving.  It is
reset from finish_request(), for whichever request finished on that OSD
and from whatever context: a request that is cancelled, aborted or
completed from the osdmap or timeout work while the worker is in the
middle of another request's reply has kfree(sr_extent) run under the
extent array being read into it, or has the state zeroed so that the
other request completes with an empty extent map or with its data in
the wrong place.

Reset the state in get_reply() instead, which runs in the worker before
it receives a reply, and drop the resets in finish_request() and
osd_fault() (added by commit 11194b416ef9 ("libceph: reset sparse-read
state in osd_fault()")): whatever became of the reply before, the next
one starts clean.

Only sparse reads use this state, so it takes a cancel, an abort or a
timeout on the same OSD while a sparse read's reply is being received.

Found and fixed with the help of Claude Code, an AI coding assistant.

Fixes: f628d7999727 ("libceph: add sparse read support to OSD client")
Cc: stable@vger.kernel.org
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
---
 net/ceph/osd_client.c | 17 +++++++++++------
 1 file changed, 11 insertions(+), 6 deletions(-)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 1974f5b99cef..da063c24bf0c 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -2504,10 +2504,8 @@ static void finish_request(struct ceph_osd_request *req)
 
 	req->r_end_latency = ktime_get();
 
-	if (req->r_osd) {
-		ceph_init_sparse_read(&req->r_osd->o_sparse_read);
+	if (req->r_osd)
 		unlink_request(req->r_osd, req);
-	}
 	atomic_dec(&osdc->num_requests);
 
 	/*
@@ -4328,9 +4326,6 @@ static void osd_fault(struct ceph_connection *con)
 		goto out_unlock;
 	}
 
-	osd->o_sparse_op_idx = -1;
-	ceph_init_sparse_read(&osd->o_sparse_read);
-
 	if (!reopen_osd(osd))
 		kick_osd_requests(osd);
 	maybe_request_map(osdc);
@@ -5540,6 +5535,16 @@ static struct ceph_msg *get_reply(struct ceph_connection *con,
 		goto out_unlock_session;
 	}
 
+	/*
+	 * Each reply starts with the sparse read state reset, whatever
+	 * became of the reply before it.  Only the connection's own
+	 * worker may do this, and this is it: resetting the state when a
+	 * request finishes would pull it from under the reply that the
+	 * worker is receiving for another request of this OSD.
+	 */
+	osd->o_sparse_op_idx = -1;
+	ceph_init_sparse_read(&osd->o_sparse_read);
+
 	m = ceph_msg_get(req->r_reply);
 	m->sparse_read_total = srlen;
 	ceph_msg_hand_over(m, con);

-- 
Git-155)

