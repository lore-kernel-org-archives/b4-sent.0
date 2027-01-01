From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 18:19:48 +0000
Subject: [PATCH v4 21/30] libceph: split EC direct reads across shards
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-ec-direct-reads-pool-migration-v4-21-21712ffd582b@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798827588; l=40342;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=GHi70b/t4RkAUOwY7a7TS5FovbEchn9jDq4RJhd0gcw=;
 b=fmo+nZUW4T395Wkv2H0EcJ5mO9sFB8TRTfS8WAFNuUEmxZI0fzXvC+Yv3IQRhqPwiLbCsSsmK
 irIFitcE7YbBSw+TnZyaJIZP1azkRU4eIuzNZeDkoUK58Pdb2qWNHNF
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A direct read of an optimized EC pool that spans more than one chunk
needs data from several shards.  Send it to each data shard it touches,
as Objecter does: each sub-read reads the whole range, gets back that
shard's chunks of it, and asks for the shard's versions with
GET_INTERNAL_VERSIONS_V2.  Put the data together in the request's
buffer if every shard has the versions the newest of them has for it,
so that a write racing with the sub-reads is noticed.  The chunks are
copied in one pass over the request's data.  Otherwise, or if
a sub-read fails, the request goes to the primary as before; it fails
with -ENOENT if every shard said so.  A split read that
ceph_osdc_abort_requests() aborts before it is completed, wherever its
sub-reads are at the time (also once they have all been answered), or
whose sub-reads time out after osd_request_timeout, fails with that
error.  A read whose buffer is shorter than the read is not split.

The sub-reads are one-shot reads of their shard, so a change of the PG
or an -EAGAIN also sends the request to the primary.  While its pool
migrates, a read is split for the pool that it is sent to, as in
Objecter.  The object may move on to the other pool, whose layout may
differ, while the sub-reads run: a sub-read that is redirected, or that
a redirect for another request of the PG takes along, fails with
-EAGAIN like any one-shot read that is no longer good where it was
planned, and the request goes to the primary, which redirects it.

A sparse read is split into sparse sub-reads.  Each shard says where it
has data in its chunks of the range, in the object's offsets, and sends
just that data, which is taken back to back as it comes: the sub-read's
buffer holds the shard's part of the range and no more.  The shards'
extents are merged into the request's own map, those that touch
becoming one, and the data is put in place with zeros between two
extents, as the messenger leaves a sparse read that one OSD answered.
An extent that is empty, that is not within one chunk of the shard that
reported it or that overlaps another, a map that does not account for
all that its shard sent, or one that can't be allocated, sends the
request to the primary: the data is put in place by the shards' maps,
so they are not taken on trust.

A split read is completed under osdc->lock, for read when its data is
put together and for write when it is resent to the primary, and its
callback runs after the lock is dropped.  ceph_osdc_cancel_request()
thus cancels it either before that or once it has completed or gone to
the primary, as any other request.  Cancelling it before that cancels
the sub-reads that are still in flight as well, so that nothing of the
request is left.

Whether a request is a split read, and what it is made of, is decided
under osdc->lock, but the split and its sub-requests, with the buffers
that the shards are read into, are allocated without the lock: such an
allocation can wait for memory, and the map updates and the replies
that take the lock would wait behind it.  Nor do they retry under
memory pressure: a read that isn't split needs none of it, and goes
unsplit instead.  The shards are chosen when
the split read is submitted, from the osdmap of that moment; a read
that would no longer be split in the same way is submitted as an
ordinary request.  Deciding maps the request to find its pool, so
a request that reads from the primary only, which is never split, is
left out before that, and so is a read of a pool that isn't EC and that
no tier or migration sends elsewhere.

The sub-reads carry the read's abort context, so that a "full-force"
unmap of an rbd device finds them.  The read itself isn't linked to an
OSD while they are in flight.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/osd_client.h |    8 +
 net/ceph/osd_client.c           | 1001 ++++++++++++++++++++++++++++++++++++++-
 2 files changed, 998 insertions(+), 11 deletions(-)

diff --git a/include/linux/ceph/osd_client.h b/include/linux/ceph/osd_client.h
index 28fe377935b3..cc1657df606c 100644
--- a/include/linux/ceph/osd_client.h
+++ b/include/linux/ceph/osd_client.h
@@ -20,6 +20,7 @@
 struct ceph_msg;
 struct ceph_snap_context;
 struct ceph_hobject_id;
+struct ceph_ec_split;
 struct ceph_osd_request;
 struct ceph_osd_client;
 
@@ -74,6 +75,8 @@ struct ceph_sparse_read {
 	u64				sr_plain_cap; /* plain op buffer size */
 	u32				sr_plain_len; /* plain op data size */
 	bool				sr_plain;     /* current op is plain */
+	u64				sr_cap;       /* packed op buffer size */
+	bool				sr_packed;    /* extents back to back */
 };
 
 /*
@@ -158,6 +161,8 @@ struct ceph_osd_req_op {
 			u32 truncate_seq;
 			int sparse_ext_cnt;
 			struct ceph_sparse_extent *sparse_ext;
+			/* the extents' data back to back, not in place */
+			bool sparse_packed;
 			struct ceph_osd_data osd_data;
 		} extent;
 		struct {
@@ -296,6 +301,7 @@ struct ceph_osd_request {
 	int r_attempts;
 	u32 r_map_dne_bound;
 	bool r_multi_data;                    /* reply data for several ops */
+	struct ceph_ec_split *r_ec_split;     /* EC split read in flight */
 
 	struct ceph_osd_req_op r_ops[] __counted_by(r_num_ops);
 };
@@ -443,6 +449,8 @@ struct ceph_osd_client {
 	atomic_t               num_requests;
 	atomic_t               num_homeless;
 	int                    abort_err;
+	u32                    abort_seq;       /* aborts so far */
+	int                    last_abort_err;
 	struct delayed_work    timeout_work;
 	struct delayed_work    osds_timeout_work;
 #ifdef CONFIG_DEBUG_FS
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 5c1b317cea15..4639390c0636 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -404,6 +404,7 @@ static void osd_req_op_data_release(struct ceph_osd_request *osd_req,
 		ceph_osd_data_release(&op->xattr.osd_data);
 		break;
 	case CEPH_OSD_OP_STAT:
+	case CEPH_OSD_OP_GET_INTERNAL_VERSIONS_V2:
 		ceph_osd_data_release(&op->raw_data_in);
 		break;
 	case CEPH_OSD_OP_NOTIFY_ACK:
@@ -697,6 +698,7 @@ static void get_num_data_items(struct ceph_osd_request *req,
 		case CEPH_OSD_OP_READ:
 		case CEPH_OSD_OP_SPARSE_READ:
 		case CEPH_OSD_OP_LIST_WATCHERS:
+		case CEPH_OSD_OP_GET_INTERNAL_VERSIONS_V2:
 			*num_reply_data_items += 1;
 			break;
 
@@ -990,6 +992,7 @@ static u32 osd_req_encode_op(struct ceph_osd_op *dst,
 {
 	switch (src->op) {
 	case CEPH_OSD_OP_STAT:
+	case CEPH_OSD_OP_GET_INTERNAL_VERSIONS_V2:
 		break;
 	case CEPH_OSD_OP_READ:
 	case CEPH_OSD_OP_SPARSE_READ:
@@ -2508,6 +2511,7 @@ static void setup_request_data(struct ceph_osd_request *req)
 
 		/* reply */
 		case CEPH_OSD_OP_STAT:
+		case CEPH_OSD_OP_GET_INTERNAL_VERSIONS_V2:
 			ceph_osdc_msg_data_add(reply_msg,
 					       &op->raw_data_in);
 			break;
@@ -2828,7 +2832,14 @@ static bool sparse_read_overflows(struct ceph_osd_request *req)
 		struct ceph_osd_req_op *op = &req->r_ops[i];
 		u64 data_len;
 
-		if (op->op != CEPH_OSD_OP_SPARSE_READ)
+		/*
+		 * A packed sub-read of an EC split read takes the extents'
+		 * data back to back, and its buffer holds the shard's part of
+		 * the range only: the sparse reader stops a shard that sends
+		 * more than that.
+		 */
+		if (op->op != CEPH_OSD_OP_SPARSE_READ ||
+		    op->extent.sparse_packed)
 			continue;
 
 		data_len = ceph_osd_data_length(&op->extent.osd_data);
@@ -3037,12 +3048,20 @@ static void account_request(struct ceph_osd_request *req)
 	req->r_start_latency = ktime_get();
 }
 
-static void submit_request(struct ceph_osd_request *req, bool wrlocked)
+static bool submit_ec_split_read(struct ceph_osd_request *req,
+				 struct ceph_ec_split *sp, bool wrlocked);
+
+/* @sp: the EC split read that was prepared for @req, if any */
+static void submit_request(struct ceph_osd_request *req,
+			   struct ceph_ec_split *sp, bool wrlocked)
 {
 	WARN_ON(req->r_tid);
 
 	ceph_osdc_get_request(req);
 	account_request(req);
+	if (sp && submit_ec_split_read(req, sp, wrlocked))
+		return;
+
 	__submit_request(req, wrlocked);
 }
 
@@ -3129,10 +3148,941 @@ static void cancel_request(struct ceph_osd_request *req)
 	ceph_osdc_put_request(req);
 }
 
+/*
+ * EC split reads: a direct read of more than one chunk goes to each data
+ * shard that it touches, each sub-read with GET_INTERNAL_VERSIONS_V2, and
+ * the data is put together in the request's buffer if the shards agree on
+ * the versions, so that a write racing with the sub-reads is noticed.  On
+ * an error, -EAGAIN or a version mismatch the request goes to the primary
+ * as usual; it fails with -ENOENT if every shard said so.
+ *
+ * The request stays accounted but isn't linked to an OSD while its
+ * sub-reads run.  The last one to finish completes or resubmits it, unless
+ * ceph_osdc_cancel_request() took it over first: that cancels the
+ * sub-reads still in flight too.
+ */
+enum {
+	EC_SPLIT_RUNNING,
+	EC_SPLIT_FINISHING,
+	EC_SPLIT_CANCELLED,
+};
+
+struct ec_version {
+	u64 version;
+	u32 epoch;
+};
+
+struct ec_split_sub {
+	struct ceph_ec_split *split;
+	struct ceph_osd_request *req;
+	int shard;
+	u64 len;			/* bytes of the read in its chunks */
+	u64 used;			/* ... put together so far */
+	struct ec_version version;	/* its own shard's */
+};
+
+/*
+ * What a split read allocates: a read that is not split needs none of it,
+ * so under memory pressure it goes unsplit rather than wait for reclaim.
+ */
+#define EC_SPLIT_GFP	(GFP_NOIO | __GFP_NORETRY | __GFP_NOWARN)
+
+struct ceph_ec_split {
+	struct ceph_osd_client *osdc;
+	struct ceph_osd_request *req;
+	atomic_t pending;
+	atomic_t state;
+	u32 chunk;
+	u32 k;
+	int raw_sub[CEPH_PG_MAX_SIZE];	/* data shard -> subs[] */
+	int abort_err;			/* that libceph failed a sub-read with */
+	u32 abort_seq;			/* osdc->abort_seq when it was sent */
+	int num_subs;
+	struct ec_split_sub subs[] __counted_by(num_subs);
+};
+
+/*
+ * The bytes of [0, @end) in the chunks of data shard @raw.  @chunk * @k is
+ * the pool's stripe_width, so it and the offsets within a stripe fit in 32
+ * bits.
+ */
+static u64 ec_bytes_up_to(u64 end, u32 chunk, u32 k, u32 raw)
+{
+	u32 start = raw * chunk;
+	u32 rem;
+	u64 stripes = div_u64_rem(end, chunk * k, &rem);
+
+	return stripes * chunk + clamp(rem, start, start + chunk) - start;
+}
+
+/* The bytes of [@off, @off + @len) in the chunks of data shard @raw. */
+static u64 ec_shard_bytes(u64 off, u64 len, u32 chunk, u32 k, u32 raw)
+{
+	return ec_bytes_up_to(off + len, chunk, k, raw) -
+	       ec_bytes_up_to(off, chunk, k, raw);
+}
+
+static bool ec_split_data_ok(struct ceph_osd_data *osd_data, u64 len)
+{
+	/* the chunks are copied into it: it has to hold the whole read */
+	if (ceph_osd_data_length(osd_data) < len)
+		return false;
+
+	switch (osd_data->type) {
+	case CEPH_OSD_DATA_TYPE_PAGES:
+	case CEPH_OSD_DATA_TYPE_BVECS:
+#ifdef CONFIG_BLOCK
+	case CEPH_OSD_DATA_TYPE_BIO:
+#endif
+		return true;
+	case CEPH_OSD_DATA_TYPE_ITER:
+		/* copied to from a workqueue */
+		return !user_backed_iter(&osd_data->iter);
+	default:
+		return false;
+	}
+}
+
+static void ec_copy_from_pages(struct page **pages, void *dst, u64 off,
+			       u64 len)
+{
+	ceph_copy_from_page_vector(pages + (off >> PAGE_SHIFT), dst,
+				   offset_in_page(off), len);
+}
+
+/*
+ * Where the next bytes of an EC split read go in the read's own data.  The
+ * chunks of a read are copied in the order they have in it, so this only
+ * moves forward: looking for each chunk's place from the start of the data
+ * takes time in proportion to the square of the read's length.
+ */
+struct ec_split_cursor {
+	enum ceph_osd_data_type type;
+	union {
+		struct {
+			struct page **pages;
+			u64 pos;
+		};
+		struct ceph_bvec_iter bvec_it;
+#ifdef CONFIG_BLOCK
+		struct ceph_bio_iter bio_it;
+#endif
+		struct iov_iter iter;
+	};
+};
+
+static void ec_split_cursor_init(struct ec_split_cursor *cur,
+				 const struct ceph_osd_data *osd_data)
+{
+	cur->type = osd_data->type;
+	switch (cur->type) {
+	case CEPH_OSD_DATA_TYPE_PAGES:
+		cur->pages = osd_data->pages;
+		cur->pos = osd_data->alignment;
+		break;
+	case CEPH_OSD_DATA_TYPE_BVECS:
+		cur->bvec_it = osd_data->bvec_pos;
+		break;
+#ifdef CONFIG_BLOCK
+	case CEPH_OSD_DATA_TYPE_BIO:
+		cur->bio_it = osd_data->bio_pos;
+		break;
+#endif
+	case CEPH_OSD_DATA_TYPE_ITER:
+		cur->iter = osd_data->iter;
+		break;
+	default:
+		WARN_ON_ONCE(1);
+	}
+}
+
+/* Copy @len bytes at @src_off of @pages to @cur and move @cur past them. */
+static void ec_copy_to_cursor(struct ec_split_cursor *cur,
+			      struct page **pages, u64 src_off, u64 len)
+{
+	switch (cur->type) {
+	case CEPH_OSD_DATA_TYPE_PAGES:
+		while (len) {
+			struct page *page = cur->pages[cur->pos >> PAGE_SHIFT];
+			u32 poff = offset_in_page(cur->pos);
+			u32 n = min_t(u64, len, PAGE_SIZE - poff);
+			void *p = kmap_local_page(page);
+
+			ec_copy_from_pages(pages, p + poff, src_off, n);
+			kunmap_local(p);
+			flush_dcache_page(page);
+			cur->pos += n;
+			src_off += n;
+			len -= n;
+		}
+		break;
+	case CEPH_OSD_DATA_TYPE_BVECS:
+		ceph_bvec_iter_advance_step(&cur->bvec_it, len, ({
+			void *p = bvec_kmap_local(&bv);
+
+			ec_copy_from_pages(pages, p, src_off, bv.bv_len);
+			kunmap_local(p);
+			flush_dcache_page(bv.bv_page);
+			src_off += bv.bv_len;
+		}));
+		break;
+#ifdef CONFIG_BLOCK
+	case CEPH_OSD_DATA_TYPE_BIO:
+		ceph_bio_iter_advance_step(&cur->bio_it, len, ({
+			void *p = bvec_kmap_local(&bv);
+
+			ec_copy_from_pages(pages, p, src_off, bv.bv_len);
+			kunmap_local(p);
+			flush_dcache_page(bv.bv_page);
+			src_off += bv.bv_len;
+		}));
+		break;
+#endif
+	case CEPH_OSD_DATA_TYPE_ITER:
+		while (len) {
+			u32 poff = offset_in_page(src_off);
+			u32 n = min_t(u64, len, PAGE_SIZE - poff);
+
+			copy_page_to_iter(pages[src_off >> PAGE_SHIFT], poff, n,
+					  &cur->iter);
+			src_off += n;
+			len -= n;
+		}
+		break;
+	default:
+		break;
+	}
+}
+
+/* The version of @shard in @req's internal_versions_v2_response_t. */
+static int ec_shard_version(struct ceph_osd_request *req, int shard,
+			    struct ec_version *v)
+{
+	struct ceph_osd_req_op *op = &req->r_ops[1];
+	void *base, *p, *end;
+	u32 struct_len, n, i;
+	u8 struct_v;
+	int ret;
+
+	if (op->outdata_len > PAGE_SIZE)
+		return -EINVAL;
+
+	base = kmap_local_page(op->raw_data_in.pages[0]);
+	p = base;
+	end = p + op->outdata_len;
+	ret = ceph_start_decoding(&p, end, 1, "internal_versions_v2_response_t",
+				  &struct_v, &struct_len);
+	if (ret)
+		goto out;
+
+	ret = -ENOENT;
+	ceph_decode_32_safe(&p, end, n, e_inval);
+	for (i = 0; i < n; i++) {
+		ceph_decode_need(&p, end, 1 + 8 + 4, e_inval);
+		if ((s8)ceph_decode_8(&p) != shard) {
+			p += 8 + 4;
+			continue;
+		}
+
+		v->version = ceph_decode_64(&p);
+		v->epoch = ceph_decode_32(&p);
+		ret = 0;
+		break;
+	}
+out:
+	kunmap_local(base);
+	return ret;
+
+e_inval:
+	ret = -EINVAL;
+	goto out;
+}
+
+static int ec_version_cmp(const struct ec_version *lhs,
+			  const struct ec_version *rhs)
+{
+	if (lhs->epoch != rhs->epoch)
+		return cmp_int(lhs->epoch, rhs->epoch);
+	return cmp_int(lhs->version, rhs->version);
+}
+
+/*
+ * The sub-read whose shard has the newest version is the reference: every
+ * other shard must have the version that the reference has for it.
+ */
+static bool ec_split_versions_match(struct ceph_ec_split *sp)
+{
+	struct ec_split_sub *ref = NULL;
+	struct ec_version v;
+	int i;
+
+	for (i = 0; i < sp->num_subs; i++) {
+		struct ec_split_sub *sub = &sp->subs[i];
+
+		if (ec_shard_version(sub->req, sub->shard, &sub->version))
+			return false;
+		if (!ref || ec_version_cmp(&sub->version, &ref->version) > 0)
+			ref = sub;
+	}
+
+	for (i = 0; i < sp->num_subs; i++) {
+		struct ec_split_sub *sub = &sp->subs[i];
+
+		if (sub == ref)
+			continue;
+		if (ec_shard_version(ref->req, sub->shard, &v) ||
+		    ec_version_cmp(&sub->version, &v))
+			return false;
+	}
+	return true;
+}
+
+/*
+ * Put the shards' data together in the request's buffer, in chunk order.
+ * The first chunk a shard ran short on ends the read: the object ends
+ * there.  Returns the length read.
+ */
+static u64 ec_split_assemble(struct ceph_ec_split *sp)
+{
+	struct ceph_osd_req_op *op = &sp->req->r_ops[0];
+	u64 off = op->extent.offset, end = off + op->extent.length;
+	struct ec_split_cursor cur;
+	u64 c, len = 0;
+
+	ec_split_cursor_init(&cur, &op->extent.osd_data);
+	for (c = div_u64(off, sp->chunk); c * sp->chunk < end; c++) {
+		u64 s = max(off, c * sp->chunk);
+		u64 n = min(end, (c + 1) * sp->chunk) - s;
+		u64 r = c;
+		struct ec_split_sub *sub;
+		struct ceph_osd_req_op *sop;
+		u64 avail;
+
+		sub = &sp->subs[sp->raw_sub[do_div(r, sp->k)]];
+		sop = &sub->req->r_ops[0];
+		avail = sop->outdata_len - sub->used;
+		if (!avail)
+			break;
+
+		/* at s - off of the data, where the last chunk ended */
+		ec_copy_to_cursor(&cur, sop->extent.osd_data.pages, sub->used,
+				  min(n, avail));
+		sub->used += min(n, avail);
+		len = s - off + min(n, avail);
+		if (avail < n)
+			break;
+	}
+	return len;
+}
+
+/* Zero @len bytes at @cur and move @cur past them. */
+static void ec_zero_to_cursor(struct ec_split_cursor *cur, u64 len)
+{
+	switch (cur->type) {
+	case CEPH_OSD_DATA_TYPE_PAGES:
+		while (len) {
+			u32 poff = offset_in_page(cur->pos);
+			u32 n = min_t(u64, len, PAGE_SIZE - poff);
+
+			memzero_page(cur->pages[cur->pos >> PAGE_SHIFT], poff,
+				     n);
+			cur->pos += n;
+			len -= n;
+		}
+		break;
+	case CEPH_OSD_DATA_TYPE_BVECS:
+		ceph_bvec_iter_advance_step(&cur->bvec_it, len, ({
+			memzero_bvec(&bv);
+		}));
+		break;
+#ifdef CONFIG_BLOCK
+	case CEPH_OSD_DATA_TYPE_BIO:
+		ceph_bio_iter_advance_step(&cur->bio_it, len, ({
+			memzero_bvec(&bv);
+		}));
+		break;
+#endif
+	case CEPH_OSD_DATA_TYPE_ITER:
+		iov_iter_zero(len, &cur->iter);
+		break;
+	default:
+		break;
+	}
+}
+
+/* An extent of one of the sub-reads of an EC split sparse read. */
+struct ec_split_piece {
+	u64 off;
+	u64 len;
+	int sub;
+};
+
+/*
+ * The extents of an EC split sparse read: those of its shards in the order
+ * of their offsets, and the read's own map, in which extents that touch
+ * are one.
+ */
+struct ec_split_map {
+	struct ec_split_piece *pieces;
+	int num_pieces;
+	struct ceph_sparse_extent *ext;
+	int cnt;
+	u64 datalen;
+};
+
+static void ec_split_map_free(struct ec_split_map *map)
+{
+	kfree(map->pieces);
+	kfree(map->ext);
+	memset(map, 0, sizeof(*map));
+}
+
+/*
+ * Whether @ext can be data of sub-read @sub in a read that has got to @pos
+ * and ends at @end: not empty, and within one chunk of its own shard.
+ */
+static bool ec_split_extent_ok(const struct ceph_ec_split *sp, int sub,
+			       const struct ceph_sparse_extent *ext,
+			       u64 pos, u64 end)
+{
+	u64 c = ext->off;
+	u32 in_chunk;
+
+	if (!ext->len || ext->off < pos || ext->off >= end ||
+	    ext->len > end - ext->off)
+		return false;
+
+	in_chunk = do_div(c, sp->chunk);
+	if (ext->len > sp->chunk - in_chunk)
+		return false;
+
+	return sp->raw_sub[do_div(c, sp->k)] == sub;
+}
+
+/*
+ * Each shard has said where it has data in its chunks of the range, in the
+ * object's offsets: merge that into one map.  A shard has data in its own
+ * chunks only, so the extents don't overlap and those of one shard add up
+ * to no more than its sub-read's buffer holds, which is what
+ * ec_split_assemble_sparse() relies on.  Extents that say otherwise fail
+ * the split read.  So does a map that is not all of what the shard sent:
+ * one that was never filled in, which is all zeros, and one that the reply
+ * parser gave up on, which leaves the shard looking like a hole.
+ */
+static int ec_split_merge_extents(struct ceph_ec_split *sp,
+				  struct ec_split_map *map)
+{
+	struct ceph_osd_req_op *op = &sp->subs[0].req->r_ops[0];
+	u64 pos = op->extent.offset;
+	u64 end = pos + op->extent.length;
+	u64 bytes[CEPH_PG_MAX_SIZE] = {};
+	int idx[CEPH_PG_MAX_SIZE] = {};
+	int i, n, total = 0;
+
+	memset(map, 0, sizeof(*map));
+	for (i = 0; i < sp->num_subs; i++)
+		total += sp->subs[i].req->r_ops[0].extent.sparse_ext_cnt;
+
+	if (total) {
+		map->pieces = kmalloc_objs(*map->pieces, total, EC_SPLIT_GFP);
+		map->ext = kmalloc_objs(*map->ext, total, EC_SPLIT_GFP);
+		if (!map->pieces || !map->ext)
+			goto err;
+	}
+
+	for (n = 0; n < total; n++) {
+		struct ceph_sparse_extent *best = NULL;
+		int sub = 0;
+
+		for (i = 0; i < sp->num_subs; i++) {
+			struct ceph_osd_req_op *sop =
+			    &sp->subs[i].req->r_ops[0];
+			struct ceph_sparse_extent *e;
+
+			if (idx[i] == sop->extent.sparse_ext_cnt)
+				continue;
+			e = &sop->extent.sparse_ext[idx[i]];
+			if (!best || e->off < best->off) {
+				best = e;
+				sub = i;
+			}
+		}
+		if (!ec_split_extent_ok(sp, sub, best, pos, end))
+			goto err;
+
+		idx[sub]++;
+		bytes[sub] += best->len;
+		pos = best->off + best->len;
+		map->pieces[map->num_pieces].off = best->off;
+		map->pieces[map->num_pieces].len = best->len;
+		map->pieces[map->num_pieces++].sub = sub;
+		if (map->cnt && map->ext[map->cnt - 1].off +
+				map->ext[map->cnt - 1].len == best->off)
+			map->ext[map->cnt - 1].len += best->len;
+		else
+			map->ext[map->cnt++] = *best;
+		map->datalen += best->len;
+	}
+
+	/* the extents, then their data: that is all of a shard's answer */
+	for (i = 0; i < sp->num_subs; i++) {
+		struct ceph_osd_req_op *sop = &sp->subs[i].req->r_ops[0];
+
+		if (sop->outdata_len != 2 * sizeof(u32) + bytes[i] +
+		    sop->extent.sparse_ext_cnt * sizeof(*sop->extent.sparse_ext))
+			goto err;
+	}
+	return 0;
+
+err:
+	ec_split_map_free(map);
+	return -EIO;
+}
+
+/*
+ * Put the shards' data where it belongs in the request's buffer, with zeros
+ * between two extents, and give the request the map: what the messenger
+ * leaves of a sparse read that one OSD answered.  Returns the length of
+ * such an answer.
+ */
+static u64 ec_split_assemble_sparse(struct ceph_ec_split *sp,
+				    struct ec_split_map *map)
+{
+	struct ceph_osd_req_op *op = &sp->req->r_ops[0];
+	struct ec_split_cursor cur;
+	u64 pos = op->extent.offset;
+	int i;
+
+	ec_split_cursor_init(&cur, &op->extent.osd_data);
+	for (i = 0; i < map->num_pieces; i++) {
+		struct ec_split_piece *piece = &map->pieces[i];
+		struct ec_split_sub *sub = &sp->subs[piece->sub];
+
+		if (piece->off > pos)
+			ec_zero_to_cursor(&cur, piece->off - pos);
+		ec_copy_to_cursor(&cur,
+				  sub->req->r_ops[0].extent.osd_data.pages,
+				  sub->used, piece->len);
+		sub->used += piece->len;
+		pos = piece->off + piece->len;
+	}
+
+	kfree(op->extent.sparse_ext);
+	op->extent.sparse_ext = map->ext;
+	op->extent.sparse_ext_cnt = map->cnt;
+	map->ext = NULL;
+
+	return sizeof(u32) + map->cnt * sizeof(*op->extent.sparse_ext) +
+	       sizeof(u32) + map->datalen;
+}
+
+static struct ceph_ec_split *alloc_ec_split(struct ceph_osd_request *req,
+					    u32 chunk, u32 k, int num_subs)
+{
+	struct ceph_ec_split *sp;
+	int i;
+
+	sp = kzalloc_flex(*sp, subs, num_subs, EC_SPLIT_GFP);
+	if (!sp)
+		return NULL;
+
+	sp->num_subs = num_subs;
+	sp->osdc = req->r_osdc;
+	sp->req = req;
+	sp->chunk = chunk;
+	sp->k = k;
+	atomic_set(&sp->pending, num_subs);
+	for (i = 0; i < num_subs; i++)
+		sp->subs[i].split = sp;
+	return sp;
+}
+
+static void ec_split_release(struct ceph_ec_split *sp)
+{
+	int i;
+
+	for (i = 0; i < sp->num_subs; i++) {
+		if (sp->subs[i].req)
+			ceph_osdc_put_request(sp->subs[i].req);
+	}
+	kfree(sp);
+}
+
+static void ec_split_complete(struct ceph_osd_request *req, int result)
+{
+	struct ceph_osd_req_op *op = &req->r_ops[0];
+
+	if (result >= 0) {
+		op->rval = 0;
+		op->outdata_len = result;
+	} else {
+		op->rval = result;
+	}
+
+	req->r_result = result;
+	req->r_ec_split = NULL;
+	finish_request(req);
+}
+
+static void ec_split_finish(struct ceph_ec_split *sp)
+{
+	struct ceph_osd_client *osdc = sp->osdc;
+	struct ceph_osd_request *req = sp->req;
+	bool sparse = sp->subs[0].req->r_ops[0].op == CEPH_OSD_OP_SPARSE_READ;
+	struct ec_split_map map = {};
+	int i, ok = 0, enoent = 0, abort_err;
+	bool done, absent, resend;
+
+	for (i = 0; i < sp->num_subs; i++) {
+		struct ceph_osd_request *sreq = sp->subs[i].req;
+
+		dout("%s req %p sub %d shard %d result %d rval %d/%d len %u\n",
+		     __func__, req, i, sp->subs[i].shard, sreq->r_result,
+		     sreq->r_ops[0].rval, sreq->r_ops[1].rval,
+		     sreq->r_ops[0].outdata_len);
+		if (sreq->r_result >= 0 && !sreq->r_ops[0].rval &&
+		    !sreq->r_ops[1].rval)
+			ok++;
+		else if (sreq->r_result == -ENOENT)
+			enoent++;
+	}
+
+	done = ok == sp->num_subs && ec_split_versions_match(sp);
+	/* extents that can't be merged send the read to the primary too */
+	if (done && sparse && ec_split_merge_extents(sp, &map))
+		done = false;
+	absent = enoent == sp->num_subs;
+	resend = !done && !absent;
+
+	/*
+	 * ceph_osdc_cancel_request() cancels the read either before this or
+	 * after it has been completed or resent to the primary.  Resending
+	 * takes osdc->lock for write, so that it can't be promoted to it.
+	 */
+	if (resend)
+		down_write(&osdc->lock);
+	else
+		down_read(&osdc->lock);
+
+	/*
+	 * A sub-read that libceph aborted or timed out, not one that an OSD
+	 * failed: the read would have been aborted or timed out as well, so
+	 * it fails with that error.  So does a read that an abort of the
+	 * client's requests didn't find, because none of its sub-reads was
+	 * linked to an OSD at the time, also if the abort is over.  Both are
+	 * checked under osdc->lock, which an abort holds for write.
+	 */
+	abort_err = READ_ONCE(sp->abort_err);
+	if (!abort_err && sp->abort_seq != osdc->abort_seq)
+		abort_err = osdc->last_abort_err;
+
+	/* a cancelled read may have been freed already */
+	if (atomic_cmpxchg(&sp->state, EC_SPLIT_RUNNING,
+			   EC_SPLIT_FINISHING) != EC_SPLIT_RUNNING) {
+		req = NULL;
+	} else if (abort_err) {
+		ec_split_complete(req, abort_err);
+	} else if (done) {
+		ec_split_complete(req, sparse ?
+				  ec_split_assemble_sparse(sp, &map) :
+				  ec_split_assemble(sp));
+	} else if (absent) {
+		ec_split_complete(req, -ENOENT);
+	} else {
+		dout("%s req %p to the primary\n", __func__, req);
+		req->r_ec_split = NULL;
+		req->r_flags &= ~(CEPH_OSD_FLAG_BALANCE_READS |
+				  CEPH_OSD_FLAG_LOCALIZE_READS);
+		req->r_t.pgid.pool = 0;
+		req->r_t.pgid.seed = 0;
+		__submit_request(req, true);
+		req = NULL;
+	}
+
+	if (resend)
+		up_write(&osdc->lock);
+	else
+		up_read(&osdc->lock);
+	if (req)
+		__complete_request(req);
+	ec_split_map_free(&map);
+	ec_split_release(sp);
+}
+
+static void ec_split_sub_cb(struct ceph_osd_request *sreq)
+{
+	struct ec_split_sub *sub = sreq->r_priv;
+
+	if (atomic_dec_and_test(&sub->split->pending))
+		ec_split_finish(sub->split);
+}
+
+static void ec_split_cancel(struct ceph_osd_request *req)
+{
+	struct ceph_ec_split *sp = req->r_ec_split;
+	int i, cancelled = 0;
+
+	verify_osdc_wrlocked(req->r_osdc);
+
+	if (atomic_cmpxchg(&sp->state, EC_SPLIT_RUNNING,
+			   EC_SPLIT_CANCELLED) != EC_SPLIT_RUNNING)
+		return;
+
+	req->r_ec_split = NULL;
+	cancel_request(req);
+
+	/*
+	 * Nothing of a cancelled request may stay in flight, so cancel the
+	 * sub-reads that are still linked to an OSD as well.  The others
+	 * have completed: their callbacks have dropped sp->pending or are
+	 * about to, and the last of them releases the split.
+	 */
+	for (i = 0; i < sp->num_subs; i++) {
+		struct ceph_osd_request *sreq = sp->subs[i].req;
+
+		if (sreq->r_osd) {
+			cancel_request(sreq);
+			cancelled++;
+		}
+	}
+	if (cancelled && atomic_sub_and_test(cancelled, &sp->pending))
+		ec_split_release(sp);
+}
+
+/*
+ * A sub-read of @req's range from a shard, with its versions.  The shard
+ * is chosen when the split read is submitted.
+ */
+static int init_ec_split_sub(struct ceph_osd_request *req,
+			     struct ec_split_sub *sub)
+{
+	struct ceph_osd_req_op *op = &req->r_ops[0];
+	struct ceph_osd_request *sreq;
+	struct page **pages;
+
+	sreq = ceph_osdc_alloc_request(req->r_osdc, NULL, 2, false,
+				       EC_SPLIT_GFP);
+	if (!sreq)
+		return -ENOMEM;
+
+	/*
+	 * Both ops first: ceph_osdc_alloc_request() doesn't clear them, and
+	 * ec_split_release() releases their data if anything below fails.
+	 */
+	osd_req_op_extent_init(sreq, 0, op->op, op->extent.offset,
+			       op->extent.length, op->extent.truncate_size,
+			       op->extent.truncate_seq);
+	osd_req_op_init(sreq, 1, CEPH_OSD_OP_GET_INTERNAL_VERSIONS_V2, 0);
+
+	sub->req = sreq;
+	sreq->r_abort_ctx = ceph_abort_ctx_get(req->r_abort_ctx);
+	ceph_oid_copy(&sreq->r_base_oid, &req->r_base_oid);
+	ceph_oloc_copy(&sreq->r_base_oloc, &req->r_base_oloc);
+	sreq->r_flags = CEPH_OSD_FLAG_READ | CEPH_OSD_FLAG_EC_DIRECT_READ |
+			CEPH_OSD_FLAG_FAIL_ON_EAGAIN | CEPH_OSD_FLAG_FORCE_OSD;
+	sreq->r_multi_data = true;
+	sreq->r_callback = ec_split_sub_cb;
+	sreq->r_priv = sub;
+
+	pages = ceph_alloc_page_vector(calc_pages_for(0, sub->len),
+				       EC_SPLIT_GFP);
+	if (IS_ERR(pages))
+		return PTR_ERR(pages);
+
+	osd_req_op_extent_osd_data_pages(sreq, 0, pages, sub->len, 0, false,
+					 true);
+
+	if (op->op == CEPH_OSD_OP_SPARSE_READ) {
+		struct ceph_osd_req_op *sop = &sreq->r_ops[0];
+		int cnt;
+
+		/*
+		 * The shard says where it has data, in the object's
+		 * offsets, and sends just that data.  The buffer holds
+		 * the shard's part of the range and no more, so the data
+		 * is taken back to back as it comes.  Room for an extent
+		 * per chunk, so that the reply seldom has to make more.
+		 */
+		cnt = max_t(u64, div_u64(sub->len, sub->split->chunk) + 2,
+			    CEPH_SPARSE_EXT_ARRAY_INITIAL);
+		sop->extent.sparse_ext =
+			kzalloc_objs(*sop->extent.sparse_ext, cnt, EC_SPLIT_GFP);
+		if (!sop->extent.sparse_ext)
+			return -ENOMEM;
+		sop->extent.sparse_ext_cnt = cnt;
+		sop->extent.sparse_packed = true;
+	}
+
+	/* zeroed: a reply that brings no versions has none */
+	pages = ceph_alloc_page_vector(1, EC_SPLIT_GFP | __GFP_ZERO);
+	if (IS_ERR(pages))
+		return PTR_ERR(pages);
+
+	osd_req_op_raw_data_in_pages(sreq, 1, pages, PAGE_SIZE, 0, false,
+				     true);
+
+	return ceph_osdc_alloc_messages(sreq, EC_SPLIT_GFP);
+}
+
+/* What the EC split read of a request is made of. */
+struct ec_split_plan {
+	u32 chunk;
+	u32 k;
+	u32 count;			/* sub-reads */
+	u64 first;			/* the chunk that the read starts in */
+	int shards[CEPH_PG_MAX_SIZE];	/* data shard -> shard to read */
+};
+
+/* Whether @req is to be sent as an EC split read, and how. */
+static bool plan_ec_split_read(struct ceph_osd_request *req,
+			       struct ec_split_plan *plan)
+{
+	struct ceph_osd_client *osdc = req->r_osdc;
+	struct ceph_osd_request_target *t = &req->r_t;
+	struct ceph_pg_pool_info *pi;
+	u64 off, len, last;
+	u32 i;
+
+	verify_osdc_locked(osdc);
+
+	if (!(t->flags & (CEPH_OSD_FLAG_BALANCE_READS |
+			  CEPH_OSD_FLAG_LOCALIZE_READS)))
+		return false;
+
+	init_ec_read_extent(req);
+	off = t->ec_read_off;
+	len = t->ec_read_len;
+	if (!len || req->r_linger || osdc->abort_err ||
+	    !ec_split_data_ok(&req->r_ops[0].extent.osd_data, len))
+		return false;
+
+	/* a pool that isn't EC and sends reads nowhere else is never split */
+	pi = ceph_pg_pool_by_id(osdc->osdmap, t->base_oloc.pool);
+	if (!pi || (pi->type != CEPH_POOL_TYPE_EC && pi->read_tier < 0 &&
+		    pi->migration_target < 0 && pi->migration_root < 0))
+		return false;
+
+	/*
+	 * Any change of the acting set: a read for the primary otherwise
+	 * keeps the acting set of the map it was first planned in, and the
+	 * sub-reads would be forced to the shards' OSDs of that map.
+	 */
+	if (calc_target(osdc, t, true) == CALC_TARGET_POOL_DNE || t->paused)
+		return false;
+
+	pi = ceph_pg_pool_by_id(osdc->osdmap, t->target_oloc.pool);
+	if (!pi || !ec_direct_read_pool(t, pi))
+		return false;
+
+	plan->k = ec_data_shards(pi);
+	if (plan->k > CEPH_PG_MAX_SIZE || !pi->stripe_width ||
+	    pi->stripe_width % plan->k)
+		return false;
+
+	plan->chunk = pi->stripe_width / plan->k;
+	plan->first = div_u64(off, plan->chunk);
+	last = div_u64(off + len - 1, plan->chunk);
+	if (plan->first == last)
+		return false;	/* a direct read of one chunk */
+
+	plan->count = min_t(u64, plan->k, last - plan->first + 1);
+	for (i = 0; i < plan->count; i++) {
+		u64 c = plan->first + i;
+		u32 raw = do_div(c, plan->k);
+		int shard = ec_raw_to_shard(pi, raw);
+
+		if (shard < 0 || shard >= t->acting.size ||
+		    t->acting.osds[shard] == CRUSH_ITEM_NONE)
+			return false;
+		plan->shards[raw] = shard;
+	}
+	return true;
+}
+
+/*
+ * The split and the sub-requests of @plan for @req, or NULL.  This
+ * allocates the buffers that the shards are read into, which can wait for
+ * memory, so it isn't done under osdc->lock: the map updates and the
+ * replies (those of writeback among them) that take the lock would be
+ * held up behind it.
+ */
+static struct ceph_ec_split *
+prepare_ec_split_read(struct ceph_osd_request *req,
+		      const struct ec_split_plan *plan)
+{
+	u64 off = req->r_t.ec_read_off, len = req->r_t.ec_read_len;
+	struct ceph_ec_split *sp;
+	u32 i;
+
+	sp = alloc_ec_split(req, plan->chunk, plan->k, plan->count);
+	if (!sp)
+		return NULL;
+
+	for (i = 0; i < plan->count; i++) {
+		struct ec_split_sub *sub = &sp->subs[i];
+		u64 c = plan->first + i;
+		u32 raw = do_div(c, plan->k);
+
+		sp->raw_sub[raw] = i;
+		sub->len = ec_shard_bytes(off, len, plan->chunk, plan->k, raw);
+		if (init_ec_split_sub(req, sub)) {
+			ec_split_release(sp);
+			return NULL;
+		}
+	}
+	return sp;
+}
+
+/*
+ * Send @req as the EC split read @sp that was prepared for it, rather
+ * than submit it.  The osdmap may have changed since: the shards are
+ * chosen here, and if the read would no longer be split the same way,
+ * @sp is dropped and @req is submitted as usual.
+ */
+static bool submit_ec_split_read(struct ceph_osd_request *req,
+				 struct ceph_ec_split *sp, bool wrlocked)
+{
+	struct ceph_osd_request_target *t = &req->r_t;
+	struct ec_split_plan plan;
+	u32 i;
+
+	if (!plan_ec_split_read(req, &plan) || plan.chunk != sp->chunk ||
+	    plan.k != sp->k || plan.count != sp->num_subs) {
+		ec_split_release(sp);
+		return false;
+	}
+
+	for (i = 0; i < plan.count; i++) {
+		struct ec_split_sub *sub = &sp->subs[i];
+		u64 c = plan.first + i;
+		u32 raw = do_div(c, plan.k);
+
+		sub->shard = plan.shards[raw];
+		sub->req->r_t.ec_forced_shard = sub->shard;
+		sub->req->r_t.ec_forced_osd = t->acting.osds[sub->shard];
+		sub->req->r_t.ec_forced_pool = t->target_oloc.pool;
+	}
+
+	dout("%s req %p %llu~%llu over %u shards\n", __func__, req,
+	     t->ec_read_off, t->ec_read_len, plan.count);
+	sp->abort_seq = req->r_osdc->abort_seq;
+	req->r_ec_split = sp;
+	for (i = 0; i < plan.count; i++)
+		submit_request(sp->subs[i].req, NULL, wrlocked);
+	return true;
+}
+
 static void abort_request(struct ceph_osd_request *req, int err)
 {
 	dout("%s req %p tid %llu err %d\n", __func__, req, req->r_tid, err);
 
+	/* its split read is not linked to an OSD: it goes with its sub-read */
+	if (req->r_callback == ec_split_sub_cb) {
+		struct ec_split_sub *sub = req->r_priv;
+
+		if (!READ_ONCE(sub->split->abort_err))
+			WRITE_ONCE(sub->split->abort_err, err);
+	}
 	cancel_map_check(req);
 	complete_request(req, err);
 }
@@ -3155,6 +4105,8 @@ void ceph_osdc_abort_requests(struct ceph_osd_client *osdc, int err)
 	down_write(&osdc->lock);
 	for_each_request(osdc, abort_fn, &err);
 	osdc->abort_err = err;
+	osdc->abort_seq++;
+	osdc->last_abort_err = err;
 	up_write(&osdc->lock);
 }
 EXPORT_SYMBOL(ceph_osdc_abort_requests);
@@ -3770,7 +4722,7 @@ static void send_linger(struct ceph_osd_linger_request *lreq)
 	lreq->reg_req = req;
 	mutex_unlock(&lreq->lock);
 
-	submit_request(req, true);
+	submit_request(req, NULL, true);
 }
 
 static void linger_ping_cb(struct ceph_osd_request *req)
@@ -5640,8 +6592,16 @@ static void handle_watch_notify(struct ceph_osd_client *osdc,
 void ceph_osdc_start_request(struct ceph_osd_client *osdc,
 			     struct ceph_osd_request *req)
 {
+	struct ceph_ec_split *sp = NULL;
+	struct ec_split_plan plan;
+
 	down_read(&osdc->lock);
-	submit_request(req, false);
+	if (plan_ec_split_read(req, &plan)) {
+		up_read(&osdc->lock);
+		sp = prepare_ec_split_read(req, &plan);
+		down_read(&osdc->lock);
+	}
+	submit_request(req, sp, false);
 	up_read(&osdc->lock);
 }
 EXPORT_SYMBOL(ceph_osdc_start_request);
@@ -5662,6 +6622,8 @@ void ceph_osdc_cancel_request(struct ceph_osd_request *req)
 	down_write(&osdc->lock);
 	if (req->r_osd)
 		cancel_request(req);
+	else if (req->r_ec_split)
+		ec_split_cancel(req);
 	up_write(&osdc->lock);
 }
 EXPORT_SYMBOL(ceph_osdc_cancel_request);
@@ -6508,10 +7470,12 @@ static u64 sparse_data_requested(struct ceph_osd_request *req)
 		for (i = 0; i < req->r_num_ops; ++i) {
 			struct ceph_osd_req_op *op = &req->r_ops[i];
 
-			if (op->op == CEPH_OSD_OP_SPARSE_READ)
-				len += op->extent.length;
-			else
+			if (op->op != CEPH_OSD_OP_SPARSE_READ)
 				len += plain_op_data_len(op);
+			else if (op->extent.sparse_packed)
+				len += ceph_osd_data_length(&op->extent.osd_data);
+			else
+				len += op->extent.length;
 		}
 	} else if (req->r_flags & CEPH_OSD_FLAG_READ) {
 		int i;
@@ -6912,9 +7876,17 @@ static int prep_next_sparse_read(struct ceph_connection *con,
 		dout("%s: [%d] completed extent array len %d cursor->resid %zd\n",
 		     __func__, o->o_osd, op->extent.sparse_ext_cnt, cursor->resid);
 		/* Advance to end of data for this operation */
-		end = ceph_sparse_ext_map_end(op);
-		if (end < sr->sr_req_len)
-			advance_cursor(cursor, sr->sr_req_len - end, false);
+		if (sr->sr_packed) {
+			if (sr->sr_datalen < sr->sr_cap)
+				advance_cursor(cursor,
+					       sr->sr_cap - sr->sr_datalen,
+					       false);
+		} else {
+			end = ceph_sparse_ext_map_end(op);
+			if (end < sr->sr_req_len)
+				advance_cursor(cursor, sr->sr_req_len - end,
+					       false);
+		}
 	}
 
 	ceph_init_sparse_read(sr);
@@ -6960,6 +7932,8 @@ static int prep_next_sparse_read(struct ceph_connection *con,
 	sr->sr_req_off = op->extent.offset;
 	sr->sr_req_len = op->extent.length;
 	sr->sr_pos = sr->sr_req_off;
+	sr->sr_packed = op->extent.sparse_packed;
+	sr->sr_cap = ceph_osd_data_length(&op->extent.osd_data);
 	dout("%s: [%d] new sparse read op at idx %d 0x%llx~0x%llx\n", __func__,
 	     o->o_osd, o->o_sparse_op_idx, sr->sr_req_off, sr->sr_req_len);
 
@@ -7092,6 +8066,11 @@ static int osd_sparse_read(struct ceph_connection *con,
 					    sr->sr_datalen, len);
 			return -EREMOTEIO;
 		}
+		if (sr->sr_packed && len > sr->sr_cap) {
+			pr_warn_ratelimited("data len %llu > buffer %llu\n",
+					    len, sr->sr_cap);
+			return -EREMOTEIO;
+		}
 		sr->sr_state = CEPH_SPARSE_READ_DATA;
 		fallthrough;
 	case CEPH_SPARSE_READ_DATA:
@@ -7113,7 +8092,7 @@ static int osd_sparse_read(struct ceph_connection *con,
 		}
 
 		/* zero out anything from sr_pos to start of extent */
-		if (sr->sr_pos < eoff)
+		if (!sr->sr_packed && sr->sr_pos < eoff)
 			advance_cursor(cursor, eoff - sr->sr_pos, true);
 
 		/* Set position to end of extent */

-- 
Git-155)

