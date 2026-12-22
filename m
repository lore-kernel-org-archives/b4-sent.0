From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:06 +0000
Subject: [PATCH v3 05/30] libceph: read from the primary of a tier, a pool
 with tiers or a dedup pool
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-5-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955783; l=2325;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=vpW7p7rVT79XzdjOPCPHHDC09JasQFqX9TPJvrZpkPI=;
 b=dj81TdtJcW7Amq/O9Mm89IY+oeK8k+z7YCm0TDFZcWP+0J+7qMS9Z5uPw9CVULIRbnuAHMVoZ
 CWqVAYBeOgiANft1xTD8Cb0TKP22V8FEzGsZ+hVCasGIJ/pIMZmUbCu
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A pool that is a cache tier, has tiers or has a dedup tier relies on its
reads going to the primary, which applies the overlay and redirect
logic.  A read that a replica or a shard answers goes without that
logic and could return the wrong data.  With read_from_replica=balance
or localize libceph sent reads to a replica all the same.

This is a data integrity guard, not support for such pools: cache
tiering and dedup are not supported with reads from replicas or shards,
so those reads are turned off for them.  Clear
CEPH_OSD_FLAG_BALANCE_READS and CEPH_OSD_FLAG_LOCALIZE_READS in
calc_target() when the pool a request is sent to doesn't allow reads
from non-primaries, as Objecter does since ceph commit 52c64257587
("osdc: Clear balanced and localized read flags for tiered and dedup
pools in _calc_target"), or when libceph couldn't read its dedup tier.

Found and fixed with the help of Claude Code, an AI coding assistant.

Fixes: 117d96a04f00 ("libceph: support for balanced and localized reads")
Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/osd_client.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index a5f003a2dfa2..234bde5c667e 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -1609,6 +1609,12 @@ static int pick_closest_replica(struct ceph_osd_client *osdc,
 	return best_i;
 }
 
+/* pg_pool_t::allows_nonprimary_reads() */
+static bool allows_nonprimary_reads(const struct ceph_pg_pool_info *pi)
+{
+	return pi->tier_of < 0 && !pi->has_tiers && !pi->dedup_tier;
+}
+
 enum calc_target_result {
 	CALC_TARGET_NO_ACTION = 0,
 	CALC_TARGET_NEED_RESEND,
@@ -1685,6 +1691,11 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 			force_resend = true;
 	}
 
+	/* a tier, a pool with tiers and a dedup pool need the primary */
+	if (!allows_nonprimary_reads(pi))
+		t->flags &= ~(CEPH_OSD_FLAG_BALANCE_READS |
+			      CEPH_OSD_FLAG_LOCALIZE_READS);
+
 	__ceph_object_locator_to_pg(pi, &t->target_oid, &t->target_oloc, &pgid);
 	last_pgid.pool = pgid.pool;
 	last_pgid.seed = ceph_stable_mod(pgid.seed, t->pg_num, t->pg_num_mask);

-- 
Git-155)

