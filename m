From: Xiubo Li <xiubo.li@clyso.com>
Date: Tue, 08 Dec 2026 05:52:06 +0100
Subject: [PATCH v2 1/2] libceph: check the target tier's force resend epoch
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-libceph-pg-merge-retarget-v2-1-7ea502e5aad4@clyso.com>
References: <20261208-libceph-pg-merge-retarget-v2-0-7ea502e5aad4@clyso.com>
In-Reply-To: <20261208-libceph-pg-merge-retarget-v2-0-7ea502e5aad4@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: =?utf-8?q?Niclas_M=C3=BCller?= <n.mueller@mueller-it.de>, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796705531; l=3603;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=byVK31fiXd7A5uco33waUc9f//YVP6S8cGBbHy6x3JM=;
 b=pMzlxV35g8+byca+ASLmAasZzF/jfZ6Hq+YBSqMOmtRWGfLVlFbwr4cfeL/DGCn+ilZjMCxdt
 oAYEaNtkf10BMPgRusua7znRp+1S8HDBMnsYW4tFB7dhdl/Ak804xD+
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

calc_target() decides whether to force a resend by comparing the
current epoch with last_force_request_resend of the request's base
pool only.  When the request is redirected to a cache tier (read_tier
or write_tier), the epochs at which the monitor asks clients to resend
for that tier are never looked at.

The monitor bumps last_force_op_resend_prenautilus, which the client
decodes into last_force_request_resend, of the pool whose PGs change.
A pending PG merge in the tier (pg_num_pending going down, or back up
when the merge is cancelled) starts a new interval for the merge
source and target PGs without changing pg_num, acting or up, so the
force resend epoch of the tier is the only thing that tells the
client about it.  A replica OSD drops balanced and localized reads
sent before the new interval, as it expects the client to resend
them, but nothing in calc_target() notices:

- the base pool's last_force_request_resend is not bumped,
- the acting set doesn't change, so legacy_change stays false,
- pg_num doesn't change, so neither split nor merge is detected.

If the merge is cancelled, pg_num never changes and the read is left
outstanding forever.

Check the target pool's force resend epoch too, keeping the base pool
check.

Cc: stable@vger.kernel.org
Fixes: 63244fa123a7 ("libceph: introduce ceph_osd_request_target, calc_target()")
Reported-by: Alex Markuze <amarkuze@redhat.com>
Closes: https://lore.kernel.org/ceph-devel/20261207141958.1560962-1-amarkuze@redhat.com/
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 net/ceph/osd_client.c | 33 +++++++++++++++++++++++++--------
 1 file changed, 25 insertions(+), 8 deletions(-)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 22a793a4bdc8..c3c1c290f14e 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -1582,6 +1582,21 @@ enum calc_target_result {
 	CALC_TARGET_POOL_DNE,
 };
 
+static bool target_force_resend(struct ceph_osd_client *osdc,
+				struct ceph_osd_request_target *t,
+				const struct ceph_pg_pool_info *pi)
+{
+	if (osdc->osdmap->epoch != pi->last_force_request_resend)
+		return false;
+
+	if (t->last_force_resend < pi->last_force_request_resend) {
+		t->last_force_resend = pi->last_force_request_resend;
+		return true;
+	}
+
+	return t->last_force_resend == 0;
+}
+
 static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 					   struct ceph_osd_request_target *t,
 					   bool any_change)
@@ -1609,14 +1624,7 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 		goto out;
 	}
 
-	if (osdc->osdmap->epoch == pi->last_force_request_resend) {
-		if (t->last_force_resend < pi->last_force_request_resend) {
-			t->last_force_resend = pi->last_force_request_resend;
-			force_resend = true;
-		} else if (t->last_force_resend == 0) {
-			force_resend = true;
-		}
-	}
+	force_resend = target_force_resend(osdc, t, pi);
 
 	/* apply tiering */
 	ceph_oid_copy(&t->target_oid, &t->base_oid);
@@ -1633,6 +1641,15 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 			ct_res = CALC_TARGET_POOL_DNE;
 			goto out;
 		}
+
+		/*
+		 * The monitor bumps the resend epoch of the pool whose
+		 * PGs change, e.g. on a pending PG merge in the tier, so
+		 * check the tier as well as the base pool.
+		 */
+		if (t->target_oloc.pool != t->base_oloc.pool &&
+		    target_force_resend(osdc, t, pi))
+			force_resend = true;
 	}
 
 	__ceph_object_locator_to_pg(pi, &t->target_oid, &t->target_oloc, &pgid);

-- 
2.53.0

