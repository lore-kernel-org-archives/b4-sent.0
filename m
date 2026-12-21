From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Mon, 21 Dec 2026 16:35:22 +0000
Subject: [PATCH v2 24/30] libceph: stop attempting EC split reads against
 pre-V2 OSDs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-libceph-ec-direct-reads-pool-migration-v2-24-4de0cb4bf3e1@uk.ibm.com>
References: <20261221-libceph-ec-direct-reads-pool-migration-v2-0-4de0cb4bf3e1@uk.ibm.com>
In-Reply-To: <20261221-libceph-ec-direct-reads-pool-migration-v2-0-4de0cb4bf3e1@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, 
 Alejandro Pacheco <ale@alepacheco.dev>, 
 Daolong Zhang <dlzhangak@isoftstone.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797871077; l=4000;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=42XJtKGwhiihCgq7+VsZYzZmHwwI4LhY4A2aonQb+zs=;
 b=sVx9w2EIfC75pzAWSrp/R+NLxRYMKpOZb9v71rYLJxEDbJEwinpDmeolsfu4qLoAuOEZosmqf
 +lTVhG+cvouCHo3EyqYZKeY9hZy8ItfUeNY9syjmmDlv8Waz9LdzT6g
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An OSD from before GET_INTERNAL_VERSIONS_V2 fails a split read's version
op with -EOPNOTSUPP, and the read then falls back to the primary.
Without a latch every later split read re-attempts V2 and pays that
extra round trip, which matters when read_from_replica=balance is set
cluster-wide and the client is upgraded ahead of the OSDs.

Latch ec_split_v2_unsupported globally on the first -EOPNOTSUPP and send
later split reads straight to the primary.  The latch is deliberately
not cleared on new osdmap epochs: it lasts as long as the client
instance, so a new mount, or an rbd map once every image that shared the
client is unmapped, re-probes after a cluster upgrade, which is far
simpler than per-epoch re-probing and good enough.  Single-chunk direct
reads (no version op) are unaffected.

Written with the help of Claude Code, an AI coding assistant.

Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/osd_client.h |  1 +
 net/ceph/osd_client.c           | 19 ++++++++++++++++++-
 2 files changed, 19 insertions(+), 1 deletion(-)

diff --git a/include/linux/ceph/osd_client.h b/include/linux/ceph/osd_client.h
index 26df7cdf0c32..39340c41e401 100644
--- a/include/linux/ceph/osd_client.h
+++ b/include/linux/ceph/osd_client.h
@@ -443,6 +443,7 @@ struct ceph_osd_client {
 	struct rb_root         map_checks;
 	struct rb_root         linger_map_checks;
 	struct rb_root         migration_wms; /* PG -> migration watermark */
+	bool                   ec_split_v2_unsupported; /* an OSD lacks V2 */
 	atomic_t               num_requests;
 	atomic_t               num_homeless;
 	int                    abort_err;
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index a4b9521633dd..eca6cc76968e 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -3700,7 +3700,7 @@ static void ec_split_finish(struct ceph_ec_split *sp)
 	bool sparse = sp->subs[0].req->r_ops[0].op == CEPH_OSD_OP_SPARSE_READ;
 	struct ec_split_map map = {};
 	int i, ok = 0, enoent = 0, abort_err;
-	bool done, absent, resend;
+	bool done, absent, resend, opnotsupp = false;
 
 	for (i = 0; i < sp->num_subs; i++) {
 		struct ceph_osd_request *sreq = sp->subs[i].req;
@@ -3709,6 +3709,8 @@ static void ec_split_finish(struct ceph_ec_split *sp)
 		     __func__, req, i, sp->subs[i].shard, sreq->r_result,
 		     sreq->r_ops[0].rval, sreq->r_ops[1].rval,
 		     sreq->r_ops[0].outdata_len);
+		if (sreq->r_ops[1].rval == -EOPNOTSUPP)
+			opnotsupp = true;
 		if (sreq->r_result >= 0 && !sreq->r_ops[0].rval &&
 		    !sreq->r_ops[1].rval)
 			ok++;
@@ -3716,6 +3718,18 @@ static void ec_split_finish(struct ceph_ec_split *sp)
 			enoent++;
 	}
 
+	/*
+	 * An OSD from before GET_INTERNAL_VERSIONS_V2.  Latch it for this
+	 * client instance and send later split reads to the primary.  The
+	 * latch is not cleared: after a cluster upgrade, a new instance (a
+	 * new mount, or an rbd map once every image that shared the client
+	 * is unmapped) probes again.
+	 */
+	if (opnotsupp && !READ_ONCE(osdc->ec_split_v2_unsupported)) {
+		WRITE_ONCE(osdc->ec_split_v2_unsupported, true);
+		pr_notice("OSDs don't support get-internal-versions-v2, EC split reads go to the primary for the lifetime of this client instance\n");
+	}
+
 	done = ok == sp->num_subs && ec_split_versions_match(sp);
 	/* extents that can't be merged send the read to the primary too */
 	if (done && sparse && ec_split_merge_extents(sp, &map))
@@ -3954,6 +3968,9 @@ static bool plan_ec_split_read(struct ceph_osd_request *req,
 	if (plan->first == last)
 		return false;	/* a direct read of one chunk */
 
+	if (READ_ONCE(osdc->ec_split_v2_unsupported))
+		return false;	/* an OSD lacks GET_INTERNAL_VERSIONS_V2 */
+
 	plan->count = min_t(u64, plan->k, last - plan->first + 1);
 	zone = ec_read_zone(osdc, t, pi, &t->acting);
 	for (i = 0; i < plan->count; i++) {

-- 
Git-155)

