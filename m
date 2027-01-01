From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 18:19:40 +0000
Subject: [PATCH v4 13/30] libceph: keep the migration watermarks of
 redirected requests
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-ec-direct-reads-pool-migration-v4-13-21712ffd582b@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798827588; l=13603;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=tRu7w6xZkkiFpBykdCofnquVFQTf7pAQJrdCRzed55w=;
 b=NCR2RYlEQMynsdS4N6uukCQDBwAqO4I4NygXNlc6hhA7E+k4gt8xDv8KyQlLQ5N1XqLMFHlV5
 bWnT3my7RvOAziiw7QGhyr5MmNdnBWAcOjYuHKXiQzKLxVqE0BjqF2X
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A source redirects a request whose object has migrated, together with
the PG's migration watermark: objects that sort below it are in the
target.  Record the watermark per PG and send requests for objects below
it straight to the target.  On a redirect, resend in tid order all the
requests for objects between the previous watermark and the new one, so
that they reach the target in the order they were sent.  They keep their
tids, as in a resend for a new osdmap: the source may have applied one
whose reply is still to come, and the target knows the requests applied
to an object that it was given by their ids (copy-get returns them and
copy-from logs them).  A reply to the earlier attempt that still arrives
is dropped by the retry_attempt check.  The requests of every OSD are
resent: an OSD can redirect a request before the client has the osdmap
in which the PG migrates, and the client's reads from replicas are on
other OSDs then.  Watermarks of PGs that are no longer migrating are
dropped with each new map.

The entry for a PG's first watermark is allocated before osdc->lock is
taken for write.  Without it, the redirected request fails with -ENOMEM
rather than going back to the source to be redirected again.

Written with the help of Claude Code, an AI coding assistant.

Link: https://github.com/ceph/ceph/pull/69112
Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/osd_client.h |   1 +
 net/ceph/osd_client.c           | 250 +++++++++++++++++++++++++++++++++++++++-
 2 files changed, 245 insertions(+), 6 deletions(-)

diff --git a/include/linux/ceph/osd_client.h b/include/linux/ceph/osd_client.h
index ccba43d69f23..2e698998400e 100644
--- a/include/linux/ceph/osd_client.h
+++ b/include/linux/ceph/osd_client.h
@@ -428,6 +428,7 @@ struct ceph_osd_client {
 	struct rb_root         linger_requests; /* lingering requests */
 	struct rb_root         map_checks;
 	struct rb_root         linger_map_checks;
+	struct rb_root         migration_wms; /* PG -> migration watermark */
 	bool                   asks_source; /* a request may have ->ask_pool */
 	atomic_t               num_requests;
 	atomic_t               num_homeless;
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index ae488c721702..e6d3eb177dcc 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -58,6 +58,10 @@ static void unlink_linger(struct ceph_osd *osd,
 			  struct ceph_osd_linger_request *lreq);
 static void clear_backoffs(struct ceph_osd *osd);
 static void kick_osd_requests(struct ceph_osd *osd);
+static bool below_migration_wm(struct ceph_osd_client *osdc,
+			       const struct ceph_osd_request_target *t,
+			       const struct ceph_pg *raw_pgid,
+			       const struct ceph_pg *pgid);
 
 #if 1
 static inline bool rwsem_is_wrlocked(struct rw_semaphore *sem)
@@ -1664,8 +1668,8 @@ static bool has_pg_migrated(const struct ceph_pg_pool_info *pi, u32 seed)
  * that holds the object, as Objecter does.  The tip of a migration chain
  * carries the pool's name, so go back to the chain's root first, then to
  * the latest source, and on to the target once the object's PG has
- * migrated.  Ops for a pool flagged EIO on the way are sent to it, for its
- * OSDs to fail them.
+ * migrated or the object sorts below the PG's watermark.  Ops for a pool
+ * flagged EIO on the way are sent to it, for its OSDs to fail them.
  *
  * @force_resend: the pool has @t sent again in this epoch, as the monitors
  * make it do each time a migration changes where requests go: send it to
@@ -1735,7 +1739,13 @@ static int calc_migration_target(struct ceph_osd_client *osdc,
 		pgid.pool = raw_pgid.pool;
 		pgid.seed = ceph_stable_mod(raw_pgid.seed, pi->pg_num,
 					    pi->pg_num_mask);
-		migrated = has_pg_migrated(pi, pgid.seed) && !force_resend;
+		if (has_pg_migrated(pi, pgid.seed))
+			migrated = !force_resend;
+		else if (is_pg_migrating(pi, pgid.seed))
+			migrated = below_migration_wm(osdc, t, &raw_pgid,
+						      &pgid);
+		else
+			migrated = false;
 	}
 	if (migrated)
 		pi = tpi;
@@ -2271,6 +2281,57 @@ static void hoid_fill_from_target(struct ceph_hobject_id *hoid,
 	ceph_hoid_build_hash_cache(hoid);
 }
 
+/*
+ * The migration watermark of a PG of a migration source: objects that
+ * sort below it are in the target pool.
+ */
+struct migration_wm {
+	struct rb_node node;
+	struct ceph_pg pgid;
+	struct ceph_hobject_id *wm;
+};
+
+static struct migration_wm *alloc_migration_wm(void)
+{
+	struct migration_wm *mw;
+
+	mw = kzalloc_obj(*mw, GFP_NOIO);
+	if (!mw)
+		return NULL;
+
+	RB_CLEAR_NODE(&mw->node);
+	return mw;
+}
+
+static void free_migration_wm(struct migration_wm *mw)
+{
+	WARN_ON(!RB_EMPTY_NODE(&mw->node));
+
+	free_hoid(mw->wm);
+	kfree(mw);
+}
+
+DEFINE_RB_FUNCS2(migration_wm, struct migration_wm, pgid, ceph_pg_compare,
+		 RB_BYPTR, const struct ceph_pg *, node)
+
+static bool below_migration_wm(struct ceph_osd_client *osdc,
+			       const struct ceph_osd_request_target *t,
+			       const struct ceph_pg *raw_pgid,
+			       const struct ceph_pg *pgid)
+{
+	struct migration_wm *mw;
+	struct ceph_hobject_id hoid;
+
+	mw = lookup_migration_wm(&osdc->migration_wms, pgid);
+	if (!mw)
+		return false;
+
+	hoid_fill_from_target(&hoid, t);
+	hoid.hash = raw_pgid->seed;
+	ceph_hoid_build_hash_cache(&hoid);
+	return hoid_compare(&hoid, mw->wm) < 0;
+}
+
 static bool should_plug_request(struct ceph_osd_request *req)
 {
 	struct ceph_osd *osd = req->r_osd;
@@ -2737,7 +2798,6 @@ static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
 	bool need_send = false;
 	bool promoted = false;
 
-	WARN_ON(req->r_tid);
 	dout("%s req %p wrlocked %d\n", __func__, req, wrlocked);
 
 again:
@@ -2806,9 +2866,11 @@ static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
 	/*
 	 * Assign the tid atomically with send_request() to protect
 	 * multiple writes to the same object from racing with each
-	 * other, resulting in out of order ops on the OSDs.
+	 * other, resulting in out of order ops on the OSDs.  A request
+	 * that a pool migration moves comes with its tid and keeps it.
 	 */
-	req->r_tid = atomic64_inc_return(&osdc->last_tid);
+	if (!req->r_tid)
+		req->r_tid = atomic64_inc_return(&osdc->last_tid);
 	link_request(osd, req);
 	if (need_send)
 		send_request(req);
@@ -2845,6 +2907,8 @@ static void account_request(struct ceph_osd_request *req)
 
 static void submit_request(struct ceph_osd_request *req, bool wrlocked)
 {
+	WARN_ON(req->r_tid);
+
 	ceph_osdc_get_request(req);
 	account_request(req);
 	__submit_request(req, wrlocked);
@@ -4200,6 +4264,145 @@ static int decode_MOSDOpReply(const struct ceph_msg *msg, struct MOSDOpReply *m)
 	return -EINVAL;
 }
 
+/* Compare @hoid with the head of the watermark @wm. */
+static int hoid_compare_wm(const struct ceph_hobject_id *hoid,
+			   const struct ceph_hobject_id *wm)
+{
+	struct ceph_hobject_id head = *wm;
+
+	head.snapid = CEPH_NOSNAP;
+	return hoid_compare(hoid, &head);
+}
+
+/*
+ * Move to @resend the requests on @osd for objects of PG @pgid between
+ * its watermark @mw, if it has one, and @wm, request @tid among them.
+ */
+static void collect_migrated_requests(struct ceph_osd *osd,
+				      const struct ceph_pg *pgid,
+				      const struct migration_wm *mw,
+				      const struct ceph_hobject_id *wm,
+				      u64 tid, struct rb_root *resend)
+{
+	struct rb_node *n;
+
+	mutex_lock(&osd->lock);
+	for (n = rb_first(&osd->o_requests); n; ) {
+		struct ceph_osd_request *req =
+		    rb_entry(n, struct ceph_osd_request, r_node);
+		struct ceph_hobject_id hoid;
+
+		n = rb_next(n); /* unlink_request() */
+
+		if (ceph_pg_compare(&req->r_t.spgid.pgid, pgid))
+			continue;
+
+		hoid_fill_from_target(&hoid, &req->r_t);
+		if (req->r_tid != tid &&
+		    ((mw && hoid_compare_wm(&hoid, mw->wm) < 0) ||
+		     hoid_compare_wm(&hoid, wm) >= 0))
+			continue;
+
+		dout("%s req %p tid %llu resend\n", __func__, req, req->r_tid);
+		if (req->r_tid == tid)
+			req->r_t.ask_pool = 0;	/* the source's answer */
+		cancel_map_check(req);
+		unlink_request(osd, req);
+		insert_request(resend, req);
+	}
+	mutex_unlock(&osd->lock);
+}
+
+/*
+ * The source of a pool migration redirected request @tid because its
+ * object has migrated, with PG @pgid's watermark @wm.  Resend, in tid
+ * order, the requests on any OSD for objects between the old watermark and
+ * @wm, @tid among them, so that they reach the target in the order they
+ * were sent.  They keep their tids, as in a resend for a new osdmap: the
+ * source may have applied one whose reply is still to come, and the target
+ * knows the requests applied to an object it was given by them.  A late
+ * reply to the earlier attempt is ignored as such.  @new_mw keeps the
+ * watermark of a PG that has none yet: without it, request @tid fails with
+ * -ENOMEM rather than going back to the source.  Takes ownership of @wm
+ * and @new_mw.
+ */
+static void handle_migration_redirect(struct ceph_osd_client *osdc,
+				      struct ceph_osd *osd,
+				      const struct ceph_pg *pgid,
+				      struct ceph_hobject_id *wm,
+				      struct migration_wm *new_mw, u64 tid)
+{
+	struct migration_wm *mw;
+	struct rb_root resend = RB_ROOT;
+	struct rb_node *n;
+
+	verify_osdc_wrlocked(osdc);
+
+	mw = lookup_migration_wm(&osdc->migration_wms, pgid);
+	if (!mw && !new_mw) {
+		struct ceph_osd_request *req;
+
+		mutex_lock(&osd->lock);
+		req = lookup_request(&osd->o_requests, tid);
+		if (req)
+			complete_request(req, -ENOMEM);
+		mutex_unlock(&osd->lock);
+		free_hoid(wm);
+		return;
+	}
+
+	/* a replica or direct read is on another OSD than the primary's */
+	for (n = rb_first(&osdc->osds); n; n = rb_next(n))
+		collect_migrated_requests(rb_entry(n, struct ceph_osd, o_node),
+					  pgid, mw, wm, tid, &resend);
+	collect_migrated_requests(&osdc->homeless_osd, pgid, mw, wm, tid,
+				  &resend);
+
+	if (!mw) {
+		mw = new_mw;
+		new_mw = NULL;
+		mw->pgid = *pgid;
+		swap(mw->wm, wm);
+		insert_migration_wm(&osdc->migration_wms, mw);
+	} else if (hoid_compare(wm, mw->wm) > 0) {
+		swap(mw->wm, wm);
+	}
+	free_hoid(wm);
+	if (new_mw)
+		free_migration_wm(new_mw);
+
+	for (n = rb_first(&resend); n; ) {
+		struct ceph_osd_request *req =
+		    rb_entry(n, struct ceph_osd_request, r_node);
+
+		n = rb_next(n); /* erase_request() */
+
+		erase_request(&resend, req);
+		__submit_request(req, true);
+	}
+}
+
+/* Forget the watermarks of PGs that are no longer migrating. */
+static void prune_migration_wms(struct ceph_osd_client *osdc)
+{
+	struct rb_node *n;
+
+	for (n = rb_first(&osdc->migration_wms); n; ) {
+		struct migration_wm *mw =
+		    rb_entry(n, struct migration_wm, node);
+		struct ceph_pg_pool_info *pi;
+
+		n = rb_next(n); /* erase_migration_wm() */
+
+		pi = ceph_pg_pool_by_id(osdc->osdmap, mw->pgid.pool);
+		if (pi && is_pg_migrating(pi, mw->pgid.seed))
+			continue;
+
+		erase_migration_wm(&osdc->migration_wms, mw);
+		free_migration_wm(mw);
+	}
+}
+
 /*
  * Handle MOSDOpReply.  Set ->r_result and call the callback if it is
  * specified.
@@ -4256,6 +4459,30 @@ static void handle_reply(struct ceph_osd *osd, struct ceph_msg *msg)
 		WARN_ON(1); /* MOSDOpReply v4 is assumed */
 	}
 
+	if (m.redirect.migration_wm) {
+		struct ceph_pg pgid = m.pgid; /* struct */
+		struct migration_wm *mw;
+
+		dout("req %p tid %llu migration redirect pool %lld\n", req,
+		     req->r_tid, m.redirect.oloc.pool);
+		mutex_unlock(&osd->lock);
+		up_read(&osdc->lock);
+
+		mw = alloc_migration_wm();
+		down_write(&osdc->lock);
+		if (osd_registered(osd)) {
+			handle_migration_redirect(osdc, osd, &pgid,
+						  m.redirect.migration_wm, mw,
+						  tid);
+		} else {
+			free_hoid(m.redirect.migration_wm);
+			if (mw)
+				free_migration_wm(mw);
+		}
+		up_write(&osdc->lock);
+		return;
+	}
+
 	if (!ceph_oloc_empty(&m.redirect.oloc)) {
 		dout("req %p tid %llu redirect pool %lld\n", req, req->r_tid,
 		     m.redirect.oloc.pool);
@@ -4551,6 +4778,7 @@ static int handle_one_map(struct ceph_osd_client *osdc,
 	}
 
 	was_full &= !ceph_osdmap_flag(osdc, CEPH_OSDMAP_FULL);
+	prune_migration_wms(osdc);
 	scan_requests(&osdc->homeless_osd, skipped_map, was_full, true,
 		      need_resend, need_resend_linger);
 
@@ -5885,6 +6113,7 @@ int ceph_osdc_init(struct ceph_osd_client *osdc, struct ceph_client *client)
 	osdc->linger_requests = RB_ROOT;
 	osdc->map_checks = RB_ROOT;
 	osdc->linger_map_checks = RB_ROOT;
+	osdc->migration_wms = RB_ROOT;
 	INIT_DELAYED_WORK(&osdc->timeout_work, handle_timeout);
 	INIT_DELAYED_WORK(&osdc->osds_timeout_work, handle_osds_timeout);
 
@@ -5962,6 +6191,15 @@ void ceph_osdc_stop(struct ceph_osd_client *osdc)
 	WARN_ON(atomic_read(&osdc->num_requests));
 	WARN_ON(atomic_read(&osdc->num_homeless));
 
+	while (!RB_EMPTY_ROOT(&osdc->migration_wms)) {
+		struct migration_wm *mw =
+		    rb_entry(rb_first(&osdc->migration_wms),
+			     struct migration_wm, node);
+
+		erase_migration_wm(&osdc->migration_wms, mw);
+		free_migration_wm(mw);
+	}
+
 	ceph_osdmap_destroy(osdc->osdmap);
 	mempool_destroy(osdc->req_mempool);
 	ceph_msgpool_destroy(&osdc->msgpool_op);

-- 
Git-155)

