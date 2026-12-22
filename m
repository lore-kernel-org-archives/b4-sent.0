From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:10 +0000
Subject: [PATCH v3 09/30] libceph: undo the primary-first pg_temp order of
 optimized EC pools
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-9-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955783; l=4438;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=Y8nLYEvhm2qNSVZ1K0OMilNWmAZJzOaJzmuyleeluds=;
 b=ftt22kQgsM1uHxzHOQvO9DYCZRZ2fFR3se2GpKCzCnzoFUv4OOgTgKDfvvsphnbGX7i8aqjg2
 v8NO/xjKsXEDcwvzqg/pD1t2ox2PA5sEO2QYTiCGXvpzVm2/dgB4Vhf
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since Tentacle, the monitors store the pg_temp of an optimized EC pool
with the shards that can be primary first and the non-primary shards
after them, so that the primary is picked from the former.  Put the
OSDs back in shard order once the primary is picked, and address the
primary by its first shard in that order, as Objecter does.

Otherwise, once its maps carry the non-primary shards, requests to such
PGs name the wrong shard.  The OSDs correct the shard of a client
without SERVER_TENTACLE only until the osdmap carries the current pool
format, which with ceph PR 73794 a client with OSD_STRETCH_ZONES gets:
libceph advertises that bit at the end of this series.  The epoch that
adds the format makes clients resend their requests to such pools.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/osdmap.h |  1 +
 net/ceph/osdmap.c           | 62 +++++++++++++++++++++++++++++++++++++++++----
 2 files changed, 58 insertions(+), 5 deletions(-)

diff --git a/include/linux/ceph/osdmap.h b/include/linux/ceph/osdmap.h
index ef7ad5ba605d..20061559b1f0 100644
--- a/include/linux/ceph/osdmap.h
+++ b/include/linux/ceph/osdmap.h
@@ -41,6 +41,7 @@ int ceph_spg_compare(const struct ceph_spg *lhs, const struct ceph_spg *rhs);
 #define CEPH_POOL_FLAG_FULL_QUOTA	(1ULL << 10) /* pool ran out of quota,
 							will set FULL too */
 #define CEPH_POOL_FLAG_NEARFULL		(1ULL << 11) /* pool is nearfull */
+#define CEPH_POOL_FLAG_EC_OPTIMIZATIONS	(1ULL << 19) /* optimized EC */
 
 #define CEPH_POOL_MAX_SHARDS		128 /* shard_id_set */
 
diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index 82c5735ec57d..f625c0e5cfcd 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -3088,6 +3088,27 @@ static void apply_primary_affinity(struct ceph_osdmap *osdmap,
 	}
 }
 
+/*
+ * Optimized EC pools keep pg_temp with the shards that can be primary
+ * first and the non-primary shards after them.
+ */
+static bool is_nonprimary_shard(struct ceph_pg_pool_info *pi, int shard)
+{
+	return test_bit(shard, pi->nonprimary_shards);
+}
+
+static int num_nonprimary_shards(struct ceph_pg_pool_info *pi)
+{
+	return bitmap_weight(pi->nonprimary_shards, pi->size);
+}
+
+static bool is_primaryfirst_pg_temp(struct ceph_pg_pool_info *pi,
+				    struct ceph_pg_mapping *pg)
+{
+	return (pi->flags & CEPH_POOL_FLAG_EC_OPTIMIZATIONS) &&
+	       !ceph_can_shift_osds(pi) && pg->pg_temp.len == pi->size;
+}
+
 /*
  * Get pg_temp and primary_temp mappings for given PG.
  *
@@ -3127,6 +3148,20 @@ static void get_temp_osds(struct ceph_osdmap *osdmap,
 				break;
 			}
 		}
+
+		/* back to shard order */
+		if (is_primaryfirst_pg_temp(pi, pg)) {
+			struct ceph_osds pf = *temp;
+			int primary = 0;
+			int nonprimary = pf.size - num_nonprimary_shards(pi);
+
+			for (i = 0; i < pf.size; i++) {
+				if (is_nonprimary_shard(pi, i))
+					temp->osds[i] = pf.osds[nonprimary++];
+				else
+					temp->osds[i] = pf.osds[primary++];
+			}
+		}
 	}
 
 	/* primary_temp? (shouldn't ever be a nonexistent or down OSD) */
@@ -3176,6 +3211,9 @@ bool ceph_pg_to_primary_shard(struct ceph_osdmap *osdmap,
 {
 	struct ceph_pg pgid;
 	struct ceph_osds up, acting;
+	struct ceph_pg_mapping *pg;
+	bool primaryfirst;
+	int shard = -1;
 	int i;
 
 	WARN_ON(pi->id != raw_pgid->pool);
@@ -3188,15 +3226,29 @@ bool ceph_pg_to_primary_shard(struct ceph_osdmap *osdmap,
 	}
 
 	ceph_pg_to_up_acting_osds(osdmap, pi, &pgid, &up, &acting);
+
+	/*
+	 * With a primary-first pg_temp, an OSD with several shards is the
+	 * primary for its first shard that can be primary.
+	 */
+	pg = lookup_pg_mapping(&osdmap->pg_temp, &pgid);
+	primaryfirst = pg && is_primaryfirst_pg_temp(pi, pg);
 	for (i = 0; i < acting.size; i++) {
-		if (acting.osds[i] == acting.primary) {
-			spgid->pgid = pgid; /* struct */
-			spgid->shard = i;
-			return true;
+		if (acting.osds[i] != acting.primary)
+			continue;
+		if (shard < 0)
+			shard = i;
+		if (!primaryfirst || !is_nonprimary_shard(pi, i)) {
+			shard = i;
+			break;
 		}
 	}
+	if (shard < 0)
+		return false;
 
-	return false;
+	spgid->pgid = pgid; /* struct */
+	spgid->shard = shard;
+	return true;
 }
 
 /*

-- 
Git-155)

