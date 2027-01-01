From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 18:19:39 +0000
Subject: [PATCH v4 12/30] libceph: follow pool migrations
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-ec-direct-reads-pool-migration-v4-12-21712ffd582b@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798827588; l=22400;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=sO0aWVDZTtoFfig9ZNhoqV5wT0ucbkJ4pJHwbFI1pFw=;
 b=twRVkD4HGTRUC7km2akDBTn7hLKlf1seBPKVAiHShTiW9Z94VsfeXjfWP5Ms5jf+QaP/l5scI
 xkBFW5rDRmYCbLqp0pG1O44yquq5HywsIllW+eh/DyG7ORJBFBp9D00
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
migration changes where they go.  In that epoch a request goes to the
source although its PG has migrated, as in Objecter with the pool
migration fix pack.

For a write that is not enough.  The source may have applied it, with
the reply lost or still on its way, and the target cannot always tell:
an object's last request ids travel with the object, and an object that
the request deleted was never copied.  Sent to the target, such a delete
is applied again and removes what another client has written there since.
The client may also never look at the write in the epoch that has it
sent again: that epoch can come in one osdmap message with others, the
first of which already put the write on the list to be resent, or be
skipped by a full map; it is not set when a single PG finishes; and in a
chain of migrations it is set for the latest source, not for the older
stub that the client may have mapped.

So don't go by the epoch: when a new osdmap makes a source of the pool
that a write was last sent to, send the write to that very pool until it
has answered it from its log or redirected it.  No other pool can have
applied it.  A watch or a notify has nothing to ask the source: it is
registered again wherever it is sent, so it follows the migration.

Later writes to the object must not get to the target ahead of a write
that asks the source.  An OSD applies a client's writes to an object in
the order of their tids, and with osd_debug_op_order set, as in
teuthology, it aborts with "out of order op" if they come in another.
So they go to the source as well for as long as an earlier one asks, and
the source redirects them in order.  That includes registering a watch
again: the watch is linked to its OSD in the target, but the request goes
to the source, and no ping is sent until it is through, as the OSD would
fail a ping that comes ahead of the reconnect.  This applies in the epoch
that forces the resend, too, when a write last sent to the target goes to
the source.

A ping is a write as well.  Left at the source when its watch moves, it
would have the registration follow it there, so registering a watch again
cancels the ping it has out.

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
 include/linux/ceph/osd_client.h |   4 +
 include/linux/ceph/osdmap.h     |   5 +
 net/ceph/osd_client.c           | 288 +++++++++++++++++++++++++++++++++++++++-
 net/ceph/osdmap.c               |   6 +
 4 files changed, 299 insertions(+), 4 deletions(-)

diff --git a/include/linux/ceph/osd_client.h b/include/linux/ceph/osd_client.h
index 491d0e4e0d4e..ccba43d69f23 100644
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
+	s64 ask_pool;                      /* see calc_migration_target() */
 
 	u32 epoch;
 	u32 last_force_resend;
@@ -425,6 +428,7 @@ struct ceph_osd_client {
 	struct rb_root         linger_requests; /* lingering requests */
 	struct rb_root         map_checks;
 	struct rb_root         linger_map_checks;
+	bool                   asks_source; /* a request may have ->ask_pool */
 	atomic_t               num_requests;
 	atomic_t               num_homeless;
 	int                    abort_err;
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
index c5042365fa6d..ae488c721702 100644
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
 #include <linux/wait_bit.h>
 #ifdef CONFIG_BLOCK
@@ -455,11 +457,14 @@ static void target_copy(struct ceph_osd_request_target *dest,
 	dest->sort_bitwise = src->sort_bitwise;
 	dest->recovery_deletes = src->recovery_deletes;
 	dest->ec_optimizations = src->ec_optimizations;
+	dest->pg_migrating = src->pg_migrating;
+	dest->pool_pgs_migrating = src->pool_pgs_migrating;
 	dest->peering_crush = src->peering_crush; /* struct */
 
 	dest->flags = src->flags;
 	dest->used_replica = src->used_replica;
 	dest->paused = src->paused;
+	dest->ask_pool = src->ask_pool;
 
 	dest->epoch = src->epoch;
 	dest->last_force_resend = src->last_force_resend;
@@ -1636,6 +1641,124 @@ enum calc_target_result {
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
+ * make it do each time a migration changes where requests go: send it to
+ * the source although its PG has migrated, as Objecter does.
+ *
+ * ->ask_pool: @t is a write that was last sent to a pool that is a
+ * source by now, and that pool has not redirected it since.  It may have
+ * applied the write, with the reply lost or still to come, and only it
+ * knows: an object that was deleted, for one, took no record of its
+ * requests to the target.  So the write goes back to that very pool, to be
+ * answered from the log there or redirected.  The force resend epoch alone
+ * is not enough: the client may see it only together with later ones, and
+ * by then the pool can be an older stub of the chain than the latest
+ * source.  Later writes to the object go to that pool too meanwhile, see
+ * follow_earlier_write().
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
+	if (t->ask_pool && !(tpi->flags & CEPH_POOL_FLAG_EIO)) {
+		struct ceph_pg_pool_info *last_pi =
+			ceph_pg_pool_by_id(map, t->ask_pool);
+
+		if (last_pi && last_pi->migration_target >= 0) {
+			pi = last_pi;
+			goto out;
+		}
+	}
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
+/* The pool @t was last targeted at is the source of a pool migration now. */
+static bool sent_to_migration_source(struct ceph_osd_client *osdc,
+				     const struct ceph_osd_request_target *t)
+{
+	struct ceph_pg_pool_info *pi;
+
+	if (!t->pg_num)
+		return false;	/* not targeted yet */
+
+	pi = ceph_pg_pool_by_id(osdc->osdmap, t->pgid.pool);
+	return pi && pi->migration_target >= 0;
+}
+
 static bool target_force_resend(struct ceph_osd_client *osdc,
 				struct ceph_osd_request_target *t,
 				const struct ceph_pg_pool_info *pi)
@@ -1662,14 +1785,16 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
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
+	u32 last_epoch = t->epoch;
 
 	t->epoch = osdc->osdmap->epoch;
 	pi = ceph_pg_pool_by_id(osdc->osdmap, t->base_oloc.pool);
@@ -1712,10 +1837,45 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 		t->flags &= ~(CEPH_OSD_FLAG_BALANCE_READS |
 			      CEPH_OSD_FLAG_LOCALIZE_READS);
 
+	checked_pool = t->target_oloc.pool;
+	/*
+	 * Only for a new osdmap: in the same epoch, @t is here because the
+	 * source has redirected it.  A linger request (@any_change) follows
+	 * the migration, it has nothing to ask.
+	 */
+	if (is_write && !any_change && last_epoch < t->epoch &&
+	    sent_to_migration_source(osdc, t)) {
+		t->ask_pool = t->pgid.pool;
+		osdc->asks_source = true;
+	}
+	if (calc_migration_target(osdc, t, &pi, force_resend)) {
+		t->osd = CEPH_HOMELESS_OSD;
+		ct_res = CALC_TARGET_POOL_DNE;
+		goto out;
+	}
+	/*
+	 * In its force resend epoch @t goes to the source although its PG
+	 * may have migrated: later writes must know at once.
+	 */
+	if (force_resend && is_write && !any_change && !t->ask_pool &&
+	    pi->migration_target >= 0) {
+		t->ask_pool = pi->id;
+		osdc->asks_source = true;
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
@@ -1736,6 +1896,10 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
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
@@ -1772,6 +1936,8 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 		t->sort_bitwise = sort_bitwise;
 		t->recovery_deletes = recovery_deletes;
 		t->ec_optimizations = ec_optimizations;
+		t->pg_migrating = pg_migrating;
+		t->pool_pgs_migrating = pool_pgs_migrating;
 		t->peering_crush = pi->peering_crush; /* struct */
 
 		if ((t->flags & (CEPH_OSD_FLAG_BALANCE_READS |
@@ -2503,6 +2669,65 @@ static bool sparse_read_overflows(struct ceph_osd_request *req)
 	return false;
 }
 
+/* The pool at the end of the migration chain that @pool_id is in. */
+static s64 migration_tip(struct ceph_osdmap *map, s64 pool_id)
+{
+	struct ceph_pg_pool_info *pi;
+
+	/* a target is newer than its source, so its id is higher */
+	while ((pi = ceph_pg_pool_by_id(map, pool_id)) &&
+	       pi->migration_target > pool_id)
+		pool_id = pi->migration_target;
+	return pool_id;
+}
+
+static s64 osd_asks_pool(struct ceph_osd *osd,
+			 const struct ceph_osd_request_target *t, s64 tip)
+{
+	struct ceph_osdmap *map = osd->o_osdc->osdmap;
+	s64 pool = 0;
+	struct rb_node *n;
+
+	mutex_lock(&osd->lock);
+	for (n = rb_last(&osd->o_requests); n; n = rb_prev(n)) {
+		const struct ceph_osd_request_target *ot =
+			&rb_entry(n, struct ceph_osd_request, r_node)->r_t;
+
+		if (ot->ask_pool &&
+		    !strcmp(ot->base_oid.name, t->base_oid.name) &&
+		    ot->base_oloc.pool_ns == t->base_oloc.pool_ns &&
+		    migration_tip(map, ot->ask_pool) == tip) {
+			pool = ot->ask_pool;
+			break;
+		}
+	}
+	mutex_unlock(&osd->lock);
+	return pool;
+}
+
+/*
+ * While an earlier write to the object asks the source of a pool migration
+ * (->ask_pool), a new one must not go to the target ahead of it.  Have it
+ * follow: the source redirects them in the order they were sent.
+ */
+static void follow_earlier_write(struct ceph_osd_client *osdc,
+				 struct ceph_osd_request_target *t)
+{
+	struct rb_node *n;
+	s64 tip;
+
+	if (!osdc->asks_source || t->ask_pool ||
+	    !(t->flags & CEPH_OSD_FLAG_WRITE))
+		return;
+
+	tip = migration_tip(osdc->osdmap, t->base_oloc.pool);
+	for (n = rb_first(&osdc->osds); n && !t->ask_pool; n = rb_next(n))
+		t->ask_pool = osd_asks_pool(rb_entry(n, struct ceph_osd,
+						     o_node), t, tip);
+	if (!t->ask_pool)
+		t->ask_pool = osd_asks_pool(&osdc->homeless_osd, t, tip);
+}
+
 static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
 {
 	struct ceph_osd_client *osdc = req->r_osdc;
@@ -2516,6 +2741,8 @@ static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
 	dout("%s req %p wrlocked %d\n", __func__, req, wrlocked);
 
 again:
+	if (!req->r_tid)
+		follow_earlier_write(osdc, &req->r_t);
 	ct_res = calc_target(osdc, &req->r_t, false);
 	if (ct_res == CALC_TARGET_POOL_DNE && !wrlocked)
 		goto promote;
@@ -3297,6 +3524,16 @@ static void send_linger(struct ceph_osd_linger_request *lreq)
 			cancel_linger_request(lreq->reg_req);
 		ceph_osdc_put_request(lreq->reg_req);
 	}
+	/*
+	 * A ping that is still at the source of a pool migration would have
+	 * the new request follow it there, see follow_earlier_write().
+	 */
+	if (lreq->ping_req) {
+		if (lreq->ping_req->r_osd)
+			cancel_linger_request(lreq->ping_req);
+		ceph_osdc_put_request(lreq->ping_req);
+		lreq->ping_req = NULL;
+	}
 
 	req = ceph_osdc_alloc_request(osdc, NULL, 1, true, GFP_NOIO);
 	BUG_ON(!req);
@@ -3387,6 +3624,11 @@ static void send_linger_ping(struct ceph_osd_linger_request *lreq)
 	if (lreq->abort_ctx && READ_ONCE(lreq->abort_ctx->abort_err))
 		return;
 
+	/* the OSD fails a ping that comes ahead of the reconnect */
+	if (lreq->reg_req && lreq->reg_req->r_osd &&
+	    lreq->reg_req->r_t.ask_pool)
+		return;
+
 	lreq->ping_sent = jiffies;
 	dout("%s lreq %p linger_id %llu ping_sent %lu register_gen %u\n",
 	     __func__, lreq, lreq->linger_id, lreq->ping_sent,
@@ -3430,7 +3672,7 @@ static void linger_submit(struct ceph_osd_linger_request *lreq)
 	down_write(&osdc->lock);
 	linger_register(lreq);
 
-	calc_target(osdc, &lreq->t, false);
+	calc_target(osdc, &lreq->t, true);
 	osd = lookup_create_osd(osdc, lreq->t.osd, true);
 	link_linger(osd, lreq);
 
@@ -4127,6 +4369,35 @@ static bool target_pool_cleared_full(struct ceph_osd_client *osdc,
 	       pool_cleared_full(osdc, t->target_oloc.pool);
 }
 
+static bool osd_asks_source(struct ceph_osd *osd)
+{
+	bool asks = false;
+	struct rb_node *n;
+
+	mutex_lock(&osd->lock);
+	for (n = rb_first(&osd->o_requests); n && !asks; n = rb_next(n))
+		asks = rb_entry(n, struct ceph_osd_request,
+				r_node)->r_t.ask_pool;
+	mutex_unlock(&osd->lock);
+	return asks;
+}
+
+/* Spare new writes the search in follow_earlier_write(). */
+static void update_asks_source(struct ceph_osd_client *osdc)
+{
+	struct rb_node *n;
+	bool asks;
+
+	verify_osdc_wrlocked(osdc);
+	if (!osdc->asks_source)
+		return;
+
+	asks = osd_asks_source(&osdc->homeless_osd);
+	for (n = rb_first(&osdc->osds); n && !asks; n = rb_next(n))
+		asks = osd_asks_source(rb_entry(n, struct ceph_osd, o_node));
+	osdc->asks_source = asks;
+}
+
 static enum calc_target_result
 recalc_linger_target(struct ceph_osd_linger_request *lreq)
 {
@@ -4334,7 +4605,10 @@ static void kick_requests(struct ceph_osd_client *osdc,
 
 		osd = lookup_create_osd(osdc, req->r_t.osd, true);
 		link_request(osd, req);
-		if (!req->r_linger) {
+		/* a registration that asks the source isn't with its lreq */
+		lreq = req->r_linger ? req->r_priv : NULL;
+		if (!lreq ||
+		    (req->r_t.ask_pool && list_empty(&lreq->scan_item))) {
 			if (!osd_homeless(osd) && !req->r_t.paused)
 				send_request(req);
 		} else {
@@ -4348,6 +4622,8 @@ static void kick_requests(struct ceph_osd_client *osdc,
 
 		list_del_init(&lreq->scan_item);
 	}
+
+	update_asks_source(osdc);
 }
 
 /*
@@ -4522,9 +4798,13 @@ static void kick_osd_requests(struct ceph_osd *osd)
 		struct ceph_osd_request *req =
 		    rb_entry(n, struct ceph_osd_request, r_node);
 
+		struct ceph_osd_linger_request *lreq =
+		    req->r_linger ? req->r_priv : NULL;
+
 		n = rb_next(n); /* cancel_linger_request() */
 
-		if (!req->r_linger) {
+		/* see kick_requests() */
+		if (!lreq || (req->r_t.ask_pool && lreq->osd != osd)) {
 			if (!req->r_t.paused)
 				send_request(req);
 		} else {
diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index 05c633a6fbb7..d92017ec3aa0 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -2653,6 +2653,10 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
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
@@ -2667,6 +2671,8 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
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

