From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:16 +0000
Subject: [PATCH v3 15/30] libceph: move linger requests on a pool migration
 redirect
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-15-a0d2eba46bc1@uk.ibm.com>
References: <20261222-libceph-ec-direct-reads-pool-migration-v3-0-a0d2eba46bc1@uk.ibm.com>
In-Reply-To: <20261222-libceph-ec-direct-reads-pool-migration-v3-0-a0d2eba46bc1@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, 
 Alejandro Pacheco <ale@alepacheco.dev>, 
 Daolong Zhang <dlzhangak@isoftstone.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955784; l=2476;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=zlGIhhHxklqKHkyXwOoj7ULP2qZEeGgfEMmHlm5P7TE=;
 b=NHwNe+X+ZibE3WcBKgqhzVC2ojG37lJ0nzUOCGPTSrBNHtTIU+8iVk6SCOp815x+tU6uo8kNc
 agztOhEp/4JCu2Dm5oQI8/t9UPHxte9S7PwnBgp26TBzFeTa1uu+EIm
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the source of a pool migration redirects a request and the
watermark moves, watches and notifies on objects that have migrated
should follow them to the target pool.  Recalculate the targets of the
linger requests on that OSD and resend those that move, as Objecter
does, rather than wait for the PG to finish migrating.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/osd_client.c | 17 ++++++++++++++++-
 1 file changed, 16 insertions(+), 1 deletion(-)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 486270063f52..59268f9b8d4c 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -4109,6 +4109,9 @@ static int hoid_compare_wm(const struct ceph_hobject_id *hoid,
 	return hoid_compare(hoid, &head);
 }
 
+static enum calc_target_result
+recalc_linger_target(struct ceph_osd_linger_request *lreq);
+
 /*
  * Move to @resend the requests on @osd for objects of PG @pgid between
  * its watermark @mw, if it has one, and @wm, request @tid among them.
@@ -4156,7 +4159,8 @@ static void collect_migrated_requests(struct ceph_osd *osd,
  * were sent.  They keep their tids, as in a resend for a new osdmap: the
  * source may have applied one whose reply is still to come, and the target
  * knows the requests applied to an object it was given by them.  A late
- * reply to the earlier attempt is ignored as such.  @new_mw keeps the
+ * reply to the earlier attempt is ignored as such.  Then move the linger
+ * requests on @osd whose objects have migrated.  @new_mw keeps the
  * watermark of a PG that has none yet: without it, request @tid fails with
  * -ENOMEM rather than going back to the source.  Takes ownership of @wm
  * and @new_mw.
@@ -4215,6 +4219,17 @@ static void handle_migration_redirect(struct ceph_osd_client *osdc,
 		erase_request(&resend, req);
 		__submit_request(req, true);
 	}
+
+	for (n = rb_first(&osd->o_linger_requests); n; ) {
+		struct ceph_osd_linger_request *lreq =
+		    rb_entry(n, struct ceph_osd_linger_request, node);
+
+		n = rb_next(n); /* recalc_linger_target() */
+
+		if (recalc_linger_target(lreq) == CALC_TARGET_NEED_RESEND &&
+		    !osd_homeless(lreq->osd))
+			send_linger(lreq);
+	}
 }
 
 /* Forget the watermarks of PGs that are no longer migrating. */

-- 
Git-155)

