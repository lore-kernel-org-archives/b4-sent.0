From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 18:19:49 +0000
Subject: [PATCH v4 22/30] libceph: decode pg_pool_t v35
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-ec-direct-reads-pool-migration-v4-22-21712ffd582b@uk.ibm.com>
References: <20270101-libceph-ec-direct-reads-pool-migration-v4-0-21712ffd582b@uk.ibm.com>
In-Reply-To: <20270101-libceph-ec-direct-reads-pool-migration-v4-0-21712ffd582b@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, 
 Alejandro Pacheco <ale@alepacheco.dev>, 
 Daolong Zhang <dlzhangak@isoftstone.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798827588; l=8640;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=y1KYCSPuQ2uZsg0vPC3/VNntNwzoGjp0CKrWAHE34d0=;
 b=j8yLrclHSBMOwOOgsr5Vrm2iIktAxKiNT6ymuEnAkJXsCongdUlj23T9mMk4+cQz7LhYVtdTA
 83H9V4bpgnGDD4w13umohVqYy33TLHCXO9T3Ds8gqYjuwCyrARq0GAp
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

v35 adds the number of zones that a pool is spread over: a pool over
zones holds a copy of each shard in every zone, shard s of zone z being
z * (size / num_zones) + s.  Decode it, and apply it where the shard
layout matters: the non-primary shards are those of each zone, and the
number of data shards of an optimized EC pool counts one zone.  A pool
whose size isn't a multiple of its number of zones, or of size 0, is
taken as a single zone, as these divide by the zone size and walk zones
of one size and of at least one OSD.  As on the OSDs since ceph PR 72643
(PastIntervals::is_new_interval()), a change of the number of zones
starts a new interval, and so does a change of the osdmap's STRETCH_ZONES
flag for a pool that peers over CRUSH buckets.

The monitors encode v35 only for clients with OSD_STRETCH_ZONES, which
libceph doesn't advertise yet.

Written with the help of Claude Code, an AI coding assistant.

Link: https://github.com/ceph/ceph/pull/72643
Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/osd_client.h |  2 ++
 include/linux/ceph/osdmap.h     | 20 ++++++++++++++++++++
 include/linux/ceph/rados.h      |  1 +
 net/ceph/osd_client.c           | 12 +++++++++++-
 net/ceph/osdmap.c               | 33 ++++++++++++++++++++++++++++++---
 5 files changed, 64 insertions(+), 4 deletions(-)

diff --git a/include/linux/ceph/osd_client.h b/include/linux/ceph/osd_client.h
index cc1657df606c..39ff413a1c08 100644
--- a/include/linux/ceph/osd_client.h
+++ b/include/linux/ceph/osd_client.h
@@ -236,6 +236,8 @@ struct ceph_osd_request_target {
 	bool pg_migrating;
 	bool pool_pgs_migrating;
 	struct ceph_peering_crush peering_crush;
+	u8 num_zones;
+	bool stretch_zones;
 
 	unsigned int flags;                /* CEPH_OSD_FLAG_* */
 	bool used_replica;
diff --git a/include/linux/ceph/osdmap.h b/include/linux/ceph/osdmap.h
index 114613afff51..669887c8a071 100644
--- a/include/linux/ceph/osdmap.h
+++ b/include/linux/ceph/osdmap.h
@@ -91,11 +91,27 @@ struct ceph_pg_pool_info {
 	u32 num_migrating_pgs;
 	u32 lowest_migrated_pg;
 
+	u8 num_zones;
 	struct ceph_peering_crush peering_crush;
 
 	bool was_full;  /* for handle_one_map() */
 };
 
+static inline int ceph_pool_zone_size(const struct ceph_pg_pool_info *pi)
+{
+	return pi->size / pi->num_zones;
+}
+
+/* The position of @shard within its zone. */
+static inline int ceph_pool_relative_shard(const struct ceph_pg_pool_info *pi,
+					   int shard)
+{
+	int zone_size = ceph_pool_zone_size(pi);
+
+	/* a pool of size 0 has a zone size of 0 */
+	return zone_size ? shard % zone_size : shard;
+}
+
 static inline bool ceph_can_shift_osds(struct ceph_pg_pool_info *pool)
 {
 	switch (pool->type) {
@@ -334,6 +350,10 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
 			  bool new_pool_pgs_migrating,
 			  const struct ceph_peering_crush *old_peering_crush,
 			  const struct ceph_peering_crush *new_peering_crush,
+			  u8 old_num_zones,
+			  u8 new_num_zones,
+			  bool old_stretch_zones,
+			  bool new_stretch_zones,
 			  const struct ceph_pg *pgid);
 bool ceph_osds_changed(const struct ceph_osds *old_acting,
 		       const struct ceph_osds *new_acting,
diff --git a/include/linux/ceph/rados.h b/include/linux/ceph/rados.h
index 31006b1ac54a..cb4b8821cfed 100644
--- a/include/linux/ceph/rados.h
+++ b/include/linux/ceph/rados.h
@@ -170,6 +170,7 @@ extern const char *ceph_osd_state_name(int s);
 #define CEPH_OSDMAP_REQUIRE_KRAKEN   (1<<17) /* require kraken for booting osds */
 #define CEPH_OSDMAP_REQUIRE_LUMINOUS (1<<18) /* require l for booting osds */
 #define CEPH_OSDMAP_RECOVERY_DELETES (1<<19) /* deletes performed during recovery instead of peering */
+#define CEPH_OSDMAP_STRETCH_ZONES    (1<<24) /* pools may span zones */
 
 /*
  * The error code to return when an OSD can't handle a write
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 4639390c0636..728712401b42 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -465,6 +465,8 @@ static void target_copy(struct ceph_osd_request_target *dest,
 	dest->pg_migrating = src->pg_migrating;
 	dest->pool_pgs_migrating = src->pool_pgs_migrating;
 	dest->peering_crush = src->peering_crush; /* struct */
+	dest->num_zones = src->num_zones;
+	dest->stretch_zones = src->stretch_zones;
 
 	dest->flags = src->flags;
 	dest->used_replica = src->used_replica;
@@ -1671,7 +1673,8 @@ static u32 ec_data_shards(const struct ceph_pg_pool_info *pi)
 {
 	if (pi->ec_data_shard_count)
 		return pi->ec_data_shard_count;
-	return bitmap_weight(pi->nonprimary_shards, CEPH_POOL_MAX_SHARDS) + 1;
+	return bitmap_weight(pi->nonprimary_shards, CEPH_POOL_MAX_SHARDS) /
+	       pi->num_zones + 1;
 }
 
 /* The shard that holds data shard @raw, or -1. */
@@ -1881,6 +1884,7 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 	bool sort_bitwise = ceph_osdmap_flag(osdc, CEPH_OSDMAP_SORTBITWISE);
 	bool recovery_deletes = ceph_osdmap_flag(osdc,
 						 CEPH_OSDMAP_RECOVERY_DELETES);
+	bool stretch_zones = ceph_osdmap_flag(osdc, CEPH_OSDMAP_STRETCH_ZONES);
 	bool ec_optimizations, pg_migrating, pool_pgs_migrating;
 	enum calc_target_result ct_res;
 	u32 last_epoch = t->epoch;
@@ -1993,6 +1997,10 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 				 pool_pgs_migrating,
 				 &t->peering_crush,
 				 &pi->peering_crush,
+				 t->num_zones,
+				 pi->num_zones,
+				 t->stretch_zones,
+				 stretch_zones,
 				 &last_pgid))
 		force_resend = true;
 
@@ -2030,6 +2038,8 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 		t->pg_migrating = pg_migrating;
 		t->pool_pgs_migrating = pool_pgs_migrating;
 		t->peering_crush = pi->peering_crush; /* struct */
+		t->num_zones = pi->num_zones;
+		t->stretch_zones = stretch_zones;
 
 		/* a direct read whose PG changed goes to the primary */
 		if ((t->flags & CEPH_OSD_FLAG_EC_DIRECT_READ) &&
diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index d92017ec3aa0..bc0d8d17dc67 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -1215,6 +1215,22 @@ static int decode_pool(void **p, void *end, struct ceph_pg_pool_info *pi)
 		pi->lowest_migrated_pg = 0;
 	}
 
+	if (ev >= 35) {
+		/* replica */
+		ceph_decode_skip_8(p, end, bad);
+
+		ceph_decode_8_safe(p, end, pi->num_zones, bad);
+	} else {
+		pi->num_zones = 1;
+	}
+	/*
+	 * ceph_pool_zone_size() and the loops over a pool's zones take
+	 * zones of one size, and of at least one OSD: a pool that isn't
+	 * made of them is one zone.
+	 */
+	if (!pi->size || !pi->num_zones || pi->size % pi->num_zones)
+		pi->num_zones = 1;
+
 	/* ignore the rest */
 
 	*p = pool_end;
@@ -2659,6 +2675,10 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
 			  bool new_pool_pgs_migrating,
 			  const struct ceph_peering_crush *old_peering_crush,
 			  const struct ceph_peering_crush *new_peering_crush,
+			  u8 old_num_zones,
+			  u8 new_num_zones,
+			  bool old_stretch_zones,
+			  bool new_stretch_zones,
 			  const struct ceph_pg *pgid)
 {
 	return !osds_equal(old_acting, new_acting) ||
@@ -2674,7 +2694,12 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
 	       old_pg_migrating != new_pg_migrating ||
 	       old_pool_pgs_migrating != new_pool_pgs_migrating ||
 	       memcmp(old_peering_crush, new_peering_crush,
-		      sizeof(*old_peering_crush));
+		      sizeof(*old_peering_crush)) ||
+	       old_num_zones != new_num_zones ||
+	       /* which rules judge a stretch pool's peering */
+	       ((old_peering_crush->bucket_count ||
+		 new_peering_crush->bucket_count) &&
+		old_stretch_zones != new_stretch_zones);
 }
 
 static int calc_pg_rank(int osd, const struct ceph_osds *acting)
@@ -3102,12 +3127,14 @@ static void apply_primary_affinity(struct ceph_osdmap *osdmap,
  */
 static bool is_nonprimary_shard(struct ceph_pg_pool_info *pi, int shard)
 {
-	return test_bit(shard, pi->nonprimary_shards);
+	return test_bit(ceph_pool_relative_shard(pi, shard),
+			pi->nonprimary_shards);
 }
 
 static int num_nonprimary_shards(struct ceph_pg_pool_info *pi)
 {
-	return bitmap_weight(pi->nonprimary_shards, pi->size);
+	return pi->num_zones * bitmap_weight(pi->nonprimary_shards,
+					     ceph_pool_zone_size(pi));
 }
 
 static bool is_primaryfirst_pg_temp(struct ceph_pg_pool_info *pi,

-- 
Git-155)

