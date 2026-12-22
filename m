From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:20 +0000
Subject: [PATCH v3 19/30] libceph: support for EC direct reads
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-19-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955784; l=9158;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=MM+OjPFVo48jXtDQOVJsKHwuGYP+sr89JmXwwwe/7/c=;
 b=Rg9Pr+QWoeAC0FR3cvWQlBGhZ/bT9JF/9N6ikuR+qBXa4WHZtIM3E8YbRokXHbKUpUxHfQv7s
 Q4A0gcc10xYAxwqWhT1yXBgynBOWn0h6rik2NDuJkmbcJ+p3WKtcYu7
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An optimized EC pool can allow clients to read from its shards directly,
rather than through the primary (CEPH_POOL_FLAG_CLIENT_SPLIT_READS).
With read_from_replica=balance, send a read that lies within one chunk
to the shard that holds the chunk, flagged CEPH_OSD_FLAG_EC_DIRECT_READ,
as Objecter does.  If the shard can't serve it, for example because the
object is missing there or has an uncommitted write, the OSD fails it
with -EAGAIN and it is retried on the primary, as for replica reads.
A direct read whose PG changes is also sent to the primary, without the
flag, even when a pool migration moves it to a replicated pool: OSDs
refuse EC direct reads of pools without EC optimizations.

Not for snapshot reads, pools that fail all ops, or pools that don't
allow reads from replicas as pg_pool_t::allows_nonprimary_reads() says:
tiers, pools with tiers and pools with a dedup tier.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/osd_client.h |   2 +
 include/linux/ceph/osdmap.h     |   2 +
 net/ceph/osd_client.c           | 123 +++++++++++++++++++++++++++++++++++++---
 3 files changed, 119 insertions(+), 8 deletions(-)

diff --git a/include/linux/ceph/osd_client.h b/include/linux/ceph/osd_client.h
index c3f93011bca5..58f58d122ff2 100644
--- a/include/linux/ceph/osd_client.h
+++ b/include/linux/ceph/osd_client.h
@@ -234,6 +234,8 @@ struct ceph_osd_request_target {
 
 	unsigned int flags;                /* CEPH_OSD_FLAG_* */
 	bool used_replica;
+	u64 ec_read_off;                   /* the read of a 1-op request */
+	u64 ec_read_len;                   /* ditto */
 	bool paused;
 	bool ask_source;                   /* see calc_migration_target() */
 
diff --git a/include/linux/ceph/osdmap.h b/include/linux/ceph/osdmap.h
index f20ee58c75aa..114613afff51 100644
--- a/include/linux/ceph/osdmap.h
+++ b/include/linux/ceph/osdmap.h
@@ -42,7 +42,9 @@ int ceph_spg_compare(const struct ceph_spg *lhs, const struct ceph_spg *rhs);
 							will set FULL too */
 #define CEPH_POOL_FLAG_NEARFULL		(1ULL << 11) /* pool is nearfull */
 #define CEPH_POOL_FLAG_EIO		(1ULL << 16) /* fail all ops with EIO */
+#define CEPH_POOL_FLAG_CRIMSON		(1ULL << 18) /* crimson OSDs */
 #define CEPH_POOL_FLAG_EC_OPTIMIZATIONS	(1ULL << 19) /* optimized EC */
+#define CEPH_POOL_FLAG_CLIENT_SPLIT_READS (1ULL << 20) /* EC direct reads */
 
 #define CEPH_POOL_MAX_SHARDS		128 /* shard_id_set */
 
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index c8f9d2e9da33..8ca03482791d 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -466,6 +466,8 @@ static void target_copy(struct ceph_osd_request_target *dest,
 
 	dest->flags = src->flags;
 	dest->used_replica = src->used_replica;
+	dest->ec_read_off = src->ec_read_off;
+	dest->ec_read_len = src->ec_read_len;
 	dest->paused = src->paused;
 	dest->ask_source = src->ask_source;
 
@@ -1625,6 +1627,77 @@ static bool allows_nonprimary_reads(const struct ceph_pg_pool_info *pi)
 	return pi->tier_of < 0 && !pi->has_tiers && !pi->dedup_tier;
 }
 
+/*
+ * EC direct reads: a client that reads from replicas can read from the
+ * shards of an optimized EC pool that allows it, rather than from the
+ * primary.  A read within one chunk goes straight to the shard that holds
+ * the chunk, flagged CEPH_OSD_FLAG_EC_DIRECT_READ.  If that shard can't
+ * serve it, the OSD fails it with -EAGAIN and it is retried on the primary.
+ */
+static bool ec_direct_read_pool(const struct ceph_osd_request_target *t,
+				const struct ceph_pg_pool_info *pi)
+{
+	if (!(t->flags & CEPH_OSD_FLAG_BALANCE_READS) ||
+	    (t->flags & CEPH_OSD_FLAG_WRITE))
+		return false;
+
+	return pi->type == CEPH_POOL_TYPE_EC &&
+	       (pi->flags & CEPH_POOL_FLAG_CLIENT_SPLIT_READS) &&
+	       !(pi->flags & (CEPH_POOL_FLAG_CRIMSON | CEPH_POOL_FLAG_EIO)) &&
+	       allows_nonprimary_reads(pi);
+}
+
+static u32 ec_data_shards(const struct ceph_pg_pool_info *pi)
+{
+	if (pi->ec_data_shard_count)
+		return pi->ec_data_shard_count;
+	return bitmap_weight(pi->nonprimary_shards, CEPH_POOL_MAX_SHARDS) + 1;
+}
+
+/* The shard that holds data shard @raw, or -1. */
+static int ec_raw_to_shard(const struct ceph_pg_pool_info *pi, u32 raw)
+{
+	if (!pi->shard_mapping_len)
+		return raw;
+	if (pi->shard_mapping_len > CEPH_PG_MAX_SIZE ||
+	    raw >= pi->shard_mapping_len)
+		return -1;
+	return pi->shard_mapping[raw];
+}
+
+/*
+ * The shard to send @t's read to if it lies within one chunk and the
+ * shard has an OSD, or -1.
+ */
+static int ec_direct_read_shard(const struct ceph_osd_request_target *t,
+				const struct ceph_pg_pool_info *pi,
+				const struct ceph_osds *acting)
+{
+	u64 first, last;
+	u32 k, chunk;
+	int shard;
+
+	if (!t->ec_read_len || !ec_direct_read_pool(t, pi))
+		return -1;
+
+	k = ec_data_shards(pi);
+	if (!pi->stripe_width || pi->stripe_width % k)
+		return -1;
+
+	chunk = pi->stripe_width / k;
+	first = div_u64(t->ec_read_off, chunk);
+	last = div_u64(t->ec_read_off + t->ec_read_len - 1, chunk);
+	if (first != last)
+		return -1;
+
+	shard = ec_raw_to_shard(pi, do_div(first, k));
+	if (shard < 0 || shard >= acting->size ||
+	    acting->osds[shard] == CRUSH_ITEM_NONE)
+		return -1;
+
+	return shard;
+}
+
 enum calc_target_result {
 	CALC_TARGET_NO_ACTION = 0,
 	CALC_TARGET_NEED_RESEND,
@@ -1830,8 +1903,9 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 	pool_pgs_migrating = pi->num_migrating_pgs;
 
 	ceph_pg_to_up_acting_osds(osdc->osdmap, pi, &pgid, &up, &acting);
-	/* an OSD drops a read that it got as a replica in an earlier interval */
-	if ((any_change || t->used_replica) &&
+	/* OSDs drop direct and replica reads sent in an earlier interval */
+	if ((any_change || t->used_replica ||
+	     (t->flags & CEPH_OSD_FLAG_EC_DIRECT_READ)) &&
 	    ceph_is_new_interval(&t->acting,
 				 &acting,
 				 &t->up,
@@ -1892,6 +1966,12 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 		t->pool_pgs_migrating = pool_pgs_migrating;
 		t->peering_crush = pi->peering_crush; /* struct */
 
+		/* a direct read whose PG changed goes to the primary */
+		if (t->flags & CEPH_OSD_FLAG_EC_DIRECT_READ)
+			t->flags &= ~(CEPH_OSD_FLAG_BALANCE_READS |
+				      CEPH_OSD_FLAG_LOCALIZE_READS |
+				      CEPH_OSD_FLAG_EC_DIRECT_READ);
+
 		if ((t->flags & (CEPH_OSD_FLAG_BALANCE_READS |
 				 CEPH_OSD_FLAG_LOCALIZE_READS)) &&
 		    !is_write && pi->type == CEPH_POOL_TYPE_REP &&
@@ -1907,8 +1987,19 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 			t->osd = acting.osds[pos];
 			t->used_replica = t->osd != acting.primary;
 		} else {
-			t->osd = acting.primary;
-			t->used_replica = false;
+			int shard = ec_direct_read_shard(t, pi, &acting);
+
+			if (shard >= 0) {
+				t->osd = acting.osds[shard];
+				t->spgid.shard = shard;
+				t->used_replica = true;
+				t->flags |= CEPH_OSD_FLAG_EC_DIRECT_READ;
+				dout("%s t %p EC direct read shard %d osd%d\n",
+				     __func__, t, shard, t->osd);
+			} else {
+				t->osd = acting.primary;
+				t->used_replica = false;
+			}
 		}
 	}
 
@@ -2771,10 +2862,25 @@ static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
 	goto again;
 }
 
+/* Note the extent of a request that is a single read of the head. */
+static void init_ec_read_extent(struct ceph_osd_request *req)
+{
+	struct ceph_osd_req_op *op = &req->r_ops[0];
+
+	req->r_t.ec_read_off = 0;
+	req->r_t.ec_read_len = 0;
+	if (req->r_num_ops == 1 && req->r_snapid == CEPH_NOSNAP &&
+	    (op->op == CEPH_OSD_OP_READ || op->op == CEPH_OSD_OP_SPARSE_READ)) {
+		req->r_t.ec_read_off = op->extent.offset;
+		req->r_t.ec_read_len = op->extent.length;
+	}
+}
+
 static void account_request(struct ceph_osd_request *req)
 {
 	WARN_ON(req->r_flags & (CEPH_OSD_FLAG_ACK | CEPH_OSD_FLAG_ONDISK));
 	WARN_ON(!(req->r_flags & (CEPH_OSD_FLAG_READ | CEPH_OSD_FLAG_WRITE)));
+	init_ec_read_extent(req);
 
 	req->r_flags |= CEPH_OSD_FLAG_ONDISK;
 	atomic_inc(&req->r_osdc->num_requests);
@@ -4375,15 +4481,16 @@ static void handle_reply(struct ceph_osd *osd, struct ceph_msg *msg)
 		mutex_unlock(&osd->lock);
 
 		/*
-		 * The object is missing on the replica or not (yet)
-		 * readable.  Clear pgid to force a resend to the primary
-		 * via legacy_change.
+		 * The object is missing on the replica or shard or not
+		 * (yet) readable.  Clear pgid to force a resend to the
+		 * primary via legacy_change.
 		 */
 		req->r_t.pgid.pool = 0;
 		req->r_t.pgid.seed = 0;
 		WARN_ON(!req->r_t.used_replica);
 		req->r_flags &= ~(CEPH_OSD_FLAG_BALANCE_READS |
-				  CEPH_OSD_FLAG_LOCALIZE_READS);
+				  CEPH_OSD_FLAG_LOCALIZE_READS |
+				  CEPH_OSD_FLAG_EC_DIRECT_READ);
 		req->r_tid = 0;
 		__submit_request(req, false);
 		goto out_unlock_osdc;

-- 
Git-155)

