From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Mon, 07 Dec 2026 22:59:58 +0000
Subject: [PATCH 8/8] libceph: don't reset the sparse read state on a
 keepalive timeout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-b4-libceph-revoke-fixes-v1-8-9afe8acaf610@uk.ibm.com>
References: <20261207-b4-libceph-revoke-fixes-v1-0-9afe8acaf610@uk.ibm.com>
In-Reply-To: <20261207-b4-libceph-revoke-fixes-v1-0-9afe8acaf610@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Milind Changire <mchangir@redhat.com>, 
 Chris J Arges <carges@cloudflare.com>, 
 Andrew DeMaria <ademaria@cloudflare.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796684581; l=1432;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=3z37fv2IdqzQWKxet3Jm+655RiQRWL9px/PLjS1Rcfc=;
 b=kPBKZY82Bttic5BfEh7e1Zf97NltwKUtLyIHHDE8xW4why+KdY/CqNQWaR7FZBbmuG39MeLt7
 gxwz6RJ70w0BWeSVu6Tn5GVIOdCNsVEMW/tbl5We26FGSZW2yNCMrAr
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 9d813c0e303e ("libceph: reset OSD session when keepalive2 acks
stop arriving") resets the OSD session's sparse read state from the
timeout work before it reopens the session.  The state belongs to the
reply that the connection's worker is receiving, and the worker may be
in the middle of one: kfree(sr_extent) runs under the extent array
being read into, as with the resets in finish_request() and
osd_fault() that "libceph: reset the sparse read state when a reply
starts" dropped.

The state is now reset in get_reply() before each reply, so drop this
reset as well.

Found and fixed with the help of Claude Code, an AI coding assistant.

Fixes: 9d813c0e303e ("libceph: reset OSD session when keepalive2 acks stop arriving")
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/osd_client.c | 2 --
 1 file changed, 2 deletions(-)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 5bf9fc6e8c17..e86e9cbfdf25 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -3544,8 +3544,6 @@ static void handle_timeout(struct work_struct *work)
 		} else if (osd_keepalive_timed_out(osd)) {
 			pr_warn_ratelimited("osd%d not responding to keepalives, resetting session\n",
 					    osd->o_osd);
-			osd->o_sparse_op_idx = -1;
-			ceph_init_sparse_read(&osd->o_sparse_read);
 			if (!reopen_osd(osd))
 				kick_osd_requests(osd);
 			continue;

-- 
Git-155)

