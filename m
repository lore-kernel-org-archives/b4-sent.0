From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:13 +0000
Subject: [PATCH v3 12/30] libceph: follow pool migrations
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-12-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955784; l=14197;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=qdsLafT5gNSkDkXtt6aVFazYrQ6fzYTUdmUXL9mT2hA=;
 b=4iewBaAdMnHT8Op8uL31xvpUJnTygoEaisi7cxOFX2dGi0pLXYGvbyxd8PksFWTKkKCvTcXpy
 X1zKAxk76RpAjBVfRMlaSHvNa0TLaX8/bth3PkVcwhSsy+39VyiG3v+
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A pool migration moves the objects of a pool into a new pool, PG by PG.
The target takes over the name of the pool and records the root of the
migration chain; a source keeps pointing at its target, also after the
migration has finished.  With ceph PR 73794 the cluster requires
POOL_MIGRATION, bit 54 (shared with OSD_STRETCH_ZONES), of clients once
pool migration can be used; libceph advertises it at the end of this
series.

Send each request to the pool that holds its object, as Objecter does:
from the tip of the chain back to its root, on to the latest source and
from there to the target once the object's PG has migrated.  Requests for
the objects of a PG that is migrating go to the source, which redirects
those whose object has moved on.  A read for such a PG still goes to a
replica when the caller allows that, as in Objecter: the source's primary
tells clients that an object has moved on only once every replica has
deleted it, and a replica that knows it has moved on fails the read with
-EAGAIN, which sends it to the primary (ceph pull request 72783).

OSDs start a new interval for a PG when it starts or finishes migrating
and when the pool starts or finishes having migrating PGs, so resend
requests then too.

The monitors also make the pools' requests be sent again each time a
migration changes where they go.  The source may have applied such a
request by then, with the reply still on its way, and the target cannot
always tell: an object's last request ids travel with the object, and an
object that the request deleted was never copied.  So a request that its
pool has sent again goes to the source although its PG has migrated, as
in Objecter with the pool migration fix pack: the source answers it from
its log or redirects it.  A write keeps going there until the source has
answered or redirected it, as the epoch that had it sent again may come
in one osdmap message with later ones, or be skipped by a full map.
A watch or a notify has nothing to ask the source: it is registered
again wherever it is sent, so it goes to the source for that epoch only
and follows the migration from then on.

Check the force resend epoch of the pool a request is sent to as well as
that of its base pool: once a pool has migrated, its PGs are merged in
the target, and the monitors set it at each step.  This takes in the
cache tier a request is sent to, which libceph didn't check before, as
Objecter does with the pool migration fix pack.

Written with the help of Claude Code, an AI coding assistant.

Link: https://github.com/ceph/ceph/pull/69112
Link: https://github.com/ceph/ceph/pull/72783
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/osd_client.h |   3 +
 include/linux/ceph/osdmap.h     |   5 ++
 net/ceph/osd_client.c           | 130 +++++++++++++++++++++++++++++++++++++++-
 net/ceph/osdmap.c               |   6 ++
 4 files changed, 143 insertions(+), 1 deletion(-)

diff --git a/include/linux/ceph/osd_client.h b/include/linux/ceph/osd_client.h
index 6942ea68d169..8340aea2227f 100644
--- a/include/linux/ceph/osd_client.h
+++ b/include/linux/ceph/osd_client.h
@@ -224,11 +224,14 @@ struct ceph_osd_request_target {
 	bool sort_bitwise;
 	bool recovery_deletes;
 	bool ec_optimizations;
+	bool pg_migrating;
+	bool pool_pgs_migrating;
 	struct ceph_peering_crush peering_crush;
 
 	unsigned int flags;                /* CEPH_OSD_FLAG_* */
 	bool used_replica;
 	bool paused;
+	bool ask_source;                   /* see calc_migration_target() */
 
 	u32 epoch;
 	u32 last_force_resend;
diff --git a/include/linux/ceph/osdmap.h b/include/linux/ceph/osdmap.h
index 78800994a383..f20ee58c75aa 100644
--- a/include/linux/ceph/osdmap.h
+++ b/include/linux/ceph/osdmap.h
@@ -41,6 +41,7 @@ int ceph_spg_compare(const struct ceph_spg *lhs, const struct ceph_spg *rhs);
 #define CEPH_POOL_FLAG_FULL_QUOTA	(1ULL << 10) /* pool ran out of quota,
 							will set FULL too */
 #define CEPH_POOL_FLAG_NEARFULL		(1ULL << 11) /* pool is nearfull */
+#define CEPH_POOL_FLAG_EIO		(1ULL << 16) /* fail all ops with EIO */
 #define CEPH_POOL_FLAG_EC_OPTIMIZATIONS	(1ULL << 19) /* optimized EC */
 
 #define CEPH_POOL_MAX_SHARDS		128 /* shard_id_set */
@@ -325,6 +326,10 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
 			  bool new_recovery_deletes,
 			  bool old_ec_optimizations,
 			  bool new_ec_optimizations,
+			  bool old_pg_migrating,
+			  bool new_pg_migrating,
+			  bool old_pool_pgs_migrating,
+			  bool new_pool_pgs_migrating,
 			  const struct ceph_peering_crush *old_peering_crush,
 			  const struct ceph_peering_crush *new_peering_crush,
 			  const struct ceph_pg *pgid);
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 545af7a2c660..a379a63d8709 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -3,12 +3,14 @@
 #include <linux/ceph/ceph_debug.h>
 
 #include <linux/module.h>
+#include <linux/bsearch.h>
 #include <linux/err.h>
 #include <linux/highmem.h>
 #include <linux/mm.h>
 #include <linux/overflow.h>
 #include <linux/pagemap.h>
 #include <linux/slab.h>
+#include <linux/sort.h>
 #include <linux/uaccess.h>
 #ifdef CONFIG_BLOCK
 #include <linux/bio.h>
@@ -454,11 +456,14 @@ static void target_copy(struct ceph_osd_request_target *dest,
 	dest->sort_bitwise = src->sort_bitwise;
 	dest->recovery_deletes = src->recovery_deletes;
 	dest->ec_optimizations = src->ec_optimizations;
+	dest->pg_migrating = src->pg_migrating;
+	dest->pool_pgs_migrating = src->pool_pgs_migrating;
 	dest->peering_crush = src->peering_crush; /* struct */
 
 	dest->flags = src->flags;
 	dest->used_replica = src->used_replica;
 	dest->paused = src->paused;
+	dest->ask_source = src->ask_source;
 
 	dest->epoch = src->epoch;
 	dest->last_force_resend = src->last_force_resend;
@@ -1622,6 +1627,97 @@ enum calc_target_result {
 	CALC_TARGET_POOL_DNE,
 };
 
+static int cmp_u32(const void *a, const void *b)
+{
+	return cmp_int(*(const u32 *)a, *(const u32 *)b);
+}
+
+static bool is_pg_migrating(const struct ceph_pg_pool_info *pi, u32 seed)
+{
+	return bsearch(&seed, pi->migrating_pgs, pi->num_migrating_pgs,
+		       sizeof(seed), cmp_u32);
+}
+
+/* a PG of a migration source that has finished migrating */
+static bool has_pg_migrated(const struct ceph_pg_pool_info *pi, u32 seed)
+{
+	return pi->migration_target >= 0 && seed >= pi->lowest_migrated_pg &&
+	       !is_pg_migrating(pi, seed);
+}
+
+/*
+ * While its pool takes part in a pool migration, send @t to the pool
+ * that holds the object, as Objecter does.  The tip of a migration chain
+ * carries the pool's name, so go back to the chain's root first, then to
+ * the latest source, and on to the target once the object's PG has
+ * migrated.  Ops for a pool flagged EIO on the way are sent to it, for its
+ * OSDs to fail them.
+ *
+ * @force_resend: the pool has @t sent again in this epoch, as the monitors
+ * make it do each time a migration changes where requests go, or @t is a
+ * write that was in flight in such an epoch, or across osdmaps the client
+ * skipped, and the source has not redirected it since (->ask_source).  The
+ * source may have applied the request by then, with the reply still to
+ * come, and only the source knows: an object that was deleted, for one,
+ * took no record of its requests to the target.  So such a request goes to
+ * the source although its PG has migrated, to be answered from the log
+ * there or redirected.  The epoch alone is not enough: one osdmap message
+ * can carry it and later ones, and then the request is sent for the last.
+ */
+static int calc_migration_target(struct ceph_osd_client *osdc,
+				 struct ceph_osd_request_target *t,
+				 struct ceph_pg_pool_info **ppi,
+				 bool force_resend)
+{
+	struct ceph_osdmap *map = osdc->osdmap;
+	struct ceph_pg_pool_info *pi = *ppi;
+	struct ceph_pg_pool_info *tpi;
+	struct ceph_pg raw_pgid, pgid;
+	bool migrated;
+
+	if (pi->migration_root >= 0) {
+		pi = ceph_pg_pool_by_id(map, pi->migration_root);
+		if (!pi)
+			return -ENOENT;
+	}
+	if (pi->migration_target < 0)
+		goto out;
+
+	tpi = ceph_pg_pool_by_id(map, pi->migration_target);
+	if (!tpi)
+		return -ENOENT;
+
+	if (tpi->flags & CEPH_POOL_FLAG_EIO) {
+		migrated = true;	/* failing all ops */
+	} else if (tpi->migration_src < 0) {
+		migrated = !force_resend;	/* finished */
+	} else {
+		if (tpi->migration_src != pi->id) {
+			/* cascaded migration: start from the latest source */
+			pi = ceph_pg_pool_by_id(map, tpi->migration_src);
+			if (!pi)
+				return -ENOENT;
+			if (pi->flags & CEPH_POOL_FLAG_EIO)
+				goto out;
+		}
+
+		t->target_oloc.pool = pi->id;
+		__ceph_object_locator_to_pg(pi, &t->target_oid,
+					    &t->target_oloc, &raw_pgid);
+		pgid.pool = raw_pgid.pool;
+		pgid.seed = ceph_stable_mod(raw_pgid.seed, pi->pg_num,
+					    pi->pg_num_mask);
+		migrated = has_pg_migrated(pi, pgid.seed) && !force_resend;
+	}
+	if (migrated)
+		pi = tpi;
+
+out:
+	t->target_oloc.pool = pi->id;
+	*ppi = pi;
+	return 0;
+}
+
 static bool target_force_resend(struct ceph_osd_client *osdc,
 				struct ceph_osd_request_target *t,
 				const struct ceph_pg_pool_info *pi)
@@ -1648,13 +1744,14 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 	bool is_read = t->flags & CEPH_OSD_FLAG_READ;
 	bool is_write = t->flags & CEPH_OSD_FLAG_WRITE;
 	bool force_resend = false;
+	s64 checked_pool;
 	bool unpaused = false;
 	bool legacy_change = false;
 	bool split_or_merge = false;
 	bool sort_bitwise = ceph_osdmap_flag(osdc, CEPH_OSDMAP_SORTBITWISE);
 	bool recovery_deletes = ceph_osdmap_flag(osdc,
 						 CEPH_OSDMAP_RECOVERY_DELETES);
-	bool ec_optimizations;
+	bool ec_optimizations, pg_migrating, pool_pgs_migrating;
 	enum calc_target_result ct_res;
 
 	t->epoch = osdc->osdmap->epoch;
@@ -1698,10 +1795,29 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 		t->flags &= ~(CEPH_OSD_FLAG_BALANCE_READS |
 			      CEPH_OSD_FLAG_LOCALIZE_READS);
 
+	checked_pool = t->target_oloc.pool;
+	if (force_resend && is_write)
+		t->ask_source = true;
+	if (calc_migration_target(osdc, t, &pi,
+				  force_resend || t->ask_source)) {
+		t->osd = CEPH_HOMELESS_OSD;
+		ct_res = CALC_TARGET_POOL_DNE;
+		goto out;
+	}
+	/* PG merges in the pool a migration sends it to */
+	if (t->target_oloc.pool != checked_pool &&
+	    target_force_resend(osdc, t, pi))
+		force_resend = true;
+
 	__ceph_object_locator_to_pg(pi, &t->target_oid, &t->target_oloc, &pgid);
 	last_pgid.pool = pgid.pool;
 	last_pgid.seed = ceph_stable_mod(pgid.seed, t->pg_num, t->pg_num_mask);
 	ec_optimizations = pi->flags & CEPH_POOL_FLAG_EC_OPTIMIZATIONS;
+	/* the object's PG in this map: last_pgid is PG 0 at first */
+	pg_migrating = is_pg_migrating(pi, ceph_stable_mod(pgid.seed,
+							   pi->pg_num,
+							   pi->pg_num_mask));
+	pool_pgs_migrating = pi->num_migrating_pgs;
 
 	ceph_pg_to_up_acting_osds(osdc->osdmap, pi, &pgid, &up, &acting);
 	/* an OSD drops a read that it got as a replica in an earlier interval */
@@ -1722,6 +1838,10 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 				 recovery_deletes,
 				 t->ec_optimizations,
 				 ec_optimizations,
+				 t->pg_migrating,
+				 pg_migrating,
+				 t->pool_pgs_migrating,
+				 pool_pgs_migrating,
 				 &t->peering_crush,
 				 &pi->peering_crush,
 				 &last_pgid))
@@ -1758,6 +1878,8 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 		t->sort_bitwise = sort_bitwise;
 		t->recovery_deletes = recovery_deletes;
 		t->ec_optimizations = ec_optimizations;
+		t->pg_migrating = pg_migrating;
+		t->pool_pgs_migrating = pool_pgs_migrating;
 		t->peering_crush = pi->peering_crush; /* struct */
 
 		if ((t->flags & (CEPH_OSD_FLAG_BALANCE_READS |
@@ -3377,6 +3499,7 @@ static void linger_submit(struct ceph_osd_linger_request *lreq)
 	linger_register(lreq);
 
 	calc_target(osdc, &lreq->t, false);
+	lreq->t.ask_source = false;
 	osd = lookup_create_osd(osdc, lreq->t.osd, true);
 	link_linger(osd, lreq);
 
@@ -4089,6 +4212,8 @@ recalc_linger_target(struct ceph_osd_linger_request *lreq)
 	enum calc_target_result ct_res;
 
 	ct_res = calc_target(osdc, &lreq->t, true);
+	/* a watch follows the migration, it has nothing to ask the source */
+	lreq->t.ask_source = false;
 	if (ct_res == CALC_TARGET_NEED_RESEND) {
 		struct ceph_osd *osd;
 
@@ -4160,6 +4285,9 @@ static void scan_requests(struct ceph_osd *osd,
 		n = rb_next(n); /* unlink_request(), check_pool_dne() */
 
 		dout("%s req %p tid %llu\n", __func__, req, req->r_tid);
+		/* a skipped osdmap may have had requests resent */
+		if (force_resend && (req->r_flags & CEPH_OSD_FLAG_WRITE))
+			req->r_t.ask_source = true;
 		ct_res = calc_target(osdc, &req->r_t, false);
 		switch (ct_res) {
 		case CALC_TARGET_NO_ACTION:
diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index 8eb3f2eaa4d5..b1c05d2f11dd 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -2654,6 +2654,10 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
 			  bool new_recovery_deletes,
 			  bool old_ec_optimizations,
 			  bool new_ec_optimizations,
+			  bool old_pg_migrating,
+			  bool new_pg_migrating,
+			  bool old_pool_pgs_migrating,
+			  bool new_pool_pgs_migrating,
 			  const struct ceph_peering_crush *old_peering_crush,
 			  const struct ceph_peering_crush *new_peering_crush,
 			  const struct ceph_pg *pgid)
@@ -2668,6 +2672,8 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
 	       old_sort_bitwise != new_sort_bitwise ||
 	       old_recovery_deletes != new_recovery_deletes ||
 	       old_ec_optimizations != new_ec_optimizations ||
+	       old_pg_migrating != new_pg_migrating ||
+	       old_pool_pgs_migrating != new_pool_pgs_migrating ||
 	       memcmp(old_peering_crush, new_peering_crush,
 		      sizeof(*old_peering_crush));
 }

-- 
Git-155)

