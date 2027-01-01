From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 18:08:16 +0000
Subject: [PATCH v3 1/2] libceph: keep a watch while its pool is full
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-backoff-unblock-pause-v3-1-6e43c5bee322@uk.ibm.com>
References: <20270101-libceph-backoff-unblock-pause-v3-0-6e43c5bee322@uk.ibm.com>
In-Reply-To: <20270101-libceph-backoff-unblock-pause-v3-0-6e43c5bee322@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798826909; l=9349;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=3xPnmlFcgz09Fk4emjvASR2NXf/cdtX9Z3Qg7TGlWh4=;
 b=cjiZpQpUf6zdVTrbrMy+2dHX6DDvLntoG3QaCgBkr7zUwmt0F/4USGsOxoJmSJ+VJXnJrof5l
 ODJONk/FoeSBD46N5TPLaP6ly5i2a1lEHHtnionmAvR0rR54nG6+nGK
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the PG of a watched object starts a new interval, or the connection
to its OSD is reset, the client has to reconnect the watch, so
send_linger() submits a RECONNECT.  A watch is a write, so while the
cluster or the pool is full, __submit_request() holds the RECONNECT until
there is space again.  send_linger_ping() stops only for PAUSERD, so the
next ping goes out.  For the OSD the watch has not reconnected, so it
fails the ping with -ETIMEDOUT and the watch is lost:

  rbd: rbd0: encountered watch error: -110

rbd then registers a new watch, but that is held as well, so the image
has no watch until the pool has space.  Until then rbd isn't told that
another client wants the exclusive lock or has removed a snapshot.

"rbd unmap" of an image with the exclusive lock hangs for as long as the
pool is full, too: ceph_cls_unlock() is a write without a time limit.

None of these requests has to wait.  They add no data, and an OSD refuses
a write with CEPH_OSD_FLAG_FULL_TRY to a full pool only if it does.  Set
the flag on watches, with their reconnects and pings, on unwatch and on
the calls that take, release, break and update a lock.  Make
target_should_be_paused() and abort_on_full_fn() respect FULL_TRY and
FULL_FORCE, as __submit_request() already does.  Nothing else in the
kernel sets these flags, so other requests are handled as before.

The flag also matters to the OSD.  It drops a write without it, and
doesn't reply, if the client sent the write with an osdmap from before
the pool was marked full.  A RECONNECT dropped like that would not be
sent again while the pool is full.

These are all the writes that rbd sends to a watched object, and all of
them need the flag, not only the RECONNECT.  A request that waits keeps
its tid when it is sent, and OSDs expect the writes of a client to an
object in the order of their tids: with osd_debug_op_order set, as in
teuthology, they abort with "out of order op".  So a lock request must
not be held for space while a RECONNECT passes it, nor a new watch while
an unlock does.

A ping also copies ->paused from the watch.  Clear that, as a ping is
sent right away, so that the next patch doesn't leave a ping unsent when
a backoff is lifted.

Written with the help of Claude Code, an AI coding assistant.

Reported-by: Xiubo Li <xiubo.li@clyso.com>
Closes: https://lore.kernel.org/r/553611cd-21a4-4d6c-a2cc-1b0d4a870543@clyso.com
Suggested-by: Xiubo Li <xiubo.li@clyso.com>
Link: https://lore.kernel.org/r/4e4b04a4-6d2d-4245-b518-926466e88c6e@clyso.com
Fixes: 922dab613417 ("libceph, rbd: ceph_osd_linger_request, watch/notify v2")
Cc: stable@vger.kernel.org
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/cls_lock_client.c | 20 ++++++++++++--------
 net/ceph/osd_client.c      | 36 +++++++++++++++++++++++++++---------
 2 files changed, 39 insertions(+), 17 deletions(-)

diff --git a/net/ceph/cls_lock_client.c b/net/ceph/cls_lock_client.c
index d321da1cd524..8b2dd26362f1 100644
--- a/net/ceph/cls_lock_client.c
+++ b/net/ceph/cls_lock_client.c
@@ -75,8 +75,9 @@ int ceph_cls_lock(struct ceph_osd_client *osdc,
 	dout("%s lock_name %s type %d cookie %s tag %s desc %s flags 0x%x\n",
 	     __func__, lock_name, type, cookie, tag, desc, flags);
 	ret = ceph_osdc_call(osdc, oid, oloc, "lock", "lock",
-			     CEPH_OSD_FLAG_WRITE, lock_op_page,
-			     lock_op_buf_size, NULL, NULL, abort_ctx);
+			     CEPH_OSD_FLAG_WRITE | CEPH_OSD_FLAG_FULL_TRY,
+			     lock_op_page, lock_op_buf_size, NULL, NULL,
+			     abort_ctx);
 
 	dout("%s: status %d\n", __func__, ret);
 	__free_page(lock_op_page);
@@ -127,8 +128,9 @@ int ceph_cls_unlock(struct ceph_osd_client *osdc,
 
 	dout("%s lock_name %s cookie %s\n", __func__, lock_name, cookie);
 	ret = ceph_osdc_call(osdc, oid, oloc, "lock", "unlock",
-			     CEPH_OSD_FLAG_WRITE, unlock_op_page,
-			     unlock_op_buf_size, NULL, NULL, abort_ctx);
+			     CEPH_OSD_FLAG_WRITE | CEPH_OSD_FLAG_FULL_TRY,
+			     unlock_op_page, unlock_op_buf_size, NULL, NULL,
+			     abort_ctx);
 
 	dout("%s: status %d\n", __func__, ret);
 	__free_page(unlock_op_page);
@@ -184,8 +186,9 @@ int ceph_cls_break_lock(struct ceph_osd_client *osdc,
 	dout("%s lock_name %s cookie %s locker %s%llu\n", __func__, lock_name,
 	     cookie, ENTITY_NAME(*locker));
 	ret = ceph_osdc_call(osdc, oid, oloc, "lock", "break_lock",
-			     CEPH_OSD_FLAG_WRITE, break_op_page,
-			     break_op_buf_size, NULL, NULL, abort_ctx);
+			     CEPH_OSD_FLAG_WRITE | CEPH_OSD_FLAG_FULL_TRY,
+			     break_op_page, break_op_buf_size, NULL, NULL,
+			     abort_ctx);
 
 	dout("%s: status %d\n", __func__, ret);
 	__free_page(break_op_page);
@@ -236,8 +239,9 @@ int ceph_cls_set_cookie(struct ceph_osd_client *osdc,
 	dout("%s lock_name %s type %d old_cookie %s tag %s new_cookie %s\n",
 	     __func__, lock_name, type, old_cookie, tag, new_cookie);
 	ret = ceph_osdc_call(osdc, oid, oloc, "lock", "set_cookie",
-			     CEPH_OSD_FLAG_WRITE, cookie_op_page,
-			     cookie_op_buf_size, NULL, NULL, abort_ctx);
+			     CEPH_OSD_FLAG_WRITE | CEPH_OSD_FLAG_FULL_TRY,
+			     cookie_op_page, cookie_op_buf_size, NULL, NULL,
+			     abort_ctx);
 
 	dout("%s: status %d\n", __func__, ret);
 	__free_page(cookie_op_page);
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 61f0f46866cf..8712b85d94c4 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -1530,6 +1530,17 @@ static bool pool_full(struct ceph_osd_client *osdc, s64 pool_id)
 	return __pool_full(pi);
 }
 
+/*
+ * Returns whether a request has to wait (or fail, with abort_on_full)
+ * while the cluster or its pool is full.
+ */
+static bool target_respects_full(const struct ceph_osd_request_target *t)
+{
+	return (t->flags & CEPH_OSD_FLAG_WRITE) &&
+	       !(t->flags & (CEPH_OSD_FLAG_FULL_TRY |
+			     CEPH_OSD_FLAG_FULL_FORCE));
+}
+
 /*
  * Returns whether a request should be blocked from being sent
  * based on the current osdmap and osd_client settings.
@@ -1539,13 +1550,14 @@ static bool target_should_be_paused(struct ceph_osd_client *osdc,
 				    struct ceph_pg_pool_info *pi)
 {
 	bool pauserd = ceph_osdmap_flag(osdc, CEPH_OSDMAP_PAUSERD);
-	bool pausewr = ceph_osdmap_flag(osdc, CEPH_OSDMAP_PAUSEWR) ||
-		       ceph_osdmap_flag(osdc, CEPH_OSDMAP_FULL) ||
-		       __pool_full(pi);
+	bool pausewr = ceph_osdmap_flag(osdc, CEPH_OSDMAP_PAUSEWR);
+	bool full = ceph_osdmap_flag(osdc, CEPH_OSDMAP_FULL) ||
+		    __pool_full(pi);
 
 	WARN_ON(pi->id != t->target_oloc.pool);
 	return ((t->flags & CEPH_OSD_FLAG_READ) && pauserd) ||
 	       ((t->flags & CEPH_OSD_FLAG_WRITE) && pausewr) ||
+	       (target_respects_full(t) && full) ||
 	       (osdc->osdmap->epoch < osdc->epoch_barrier);
 }
 
@@ -2507,9 +2519,7 @@ static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
 		dout("req %p pauserd\n", req);
 		req->r_t.paused = true;
 		maybe_request_map(osdc);
-	} else if ((req->r_flags & CEPH_OSD_FLAG_WRITE) &&
-		   !(req->r_flags & (CEPH_OSD_FLAG_FULL_TRY |
-				     CEPH_OSD_FLAG_FULL_FORCE)) &&
+	} else if (target_respects_full(&req->r_t) &&
 		   (ceph_osdmap_flag(osdc, CEPH_OSDMAP_FULL) ||
 		    pool_full(osdc, req->r_t.base_oloc.pool))) {
 		dout("req %p full/pool_full\n", req);
@@ -2736,7 +2746,7 @@ static int abort_on_full_fn(struct ceph_osd_request *req, void *arg)
 	struct ceph_osd_client *osdc = req->r_osdc;
 	bool *victims = arg;
 
-	if ((req->r_flags & CEPH_OSD_FLAG_WRITE) &&
+	if (target_respects_full(&req->r_t) &&
 	    (ceph_osdmap_flag(osdc, CEPH_OSDMAP_FULL) ||
 	     pool_full(osdc, req->r_t.base_oloc.pool))) {
 		if (!*victims) {
@@ -3358,6 +3368,7 @@ static void send_linger_ping(struct ceph_osd_linger_request *lreq)
 	req->r_abort_ctx = ceph_abort_ctx_get(lreq->abort_ctx);
 
 	target_copy(&req->r_t, &lreq->t);
+	req->r_t.paused = false;	/* sent right away */
 	osd_req_op_watch_init(req, 0, CEPH_OSD_WATCH_OP_PING, lreq->linger_id,
 			      lreq->register_gen);
 	req->r_callback = linger_ping_cb;
@@ -4990,7 +5001,14 @@ ceph_osdc_watch(struct ceph_osd_client *osdc,
 
 	ceph_oid_copy(&lreq->t.base_oid, oid);
 	ceph_oloc_copy(&lreq->t.base_oloc, oloc);
-	lreq->t.flags = CEPH_OSD_FLAG_WRITE;
+	/*
+	 * This adds no data, so don't wait for a full pool: until the watch
+	 * is reconnected, OSDs fail its pings.  The other writes to a watched
+	 * object, see cls_lock_client.c, don't wait either.  If one did, it
+	 * would be sent behind a RECONNECT with an older tid, and OSDs expect
+	 * the writes of a client to an object in the order of their tids.
+	 */
+	lreq->t.flags = CEPH_OSD_FLAG_WRITE | CEPH_OSD_FLAG_FULL_TRY;
 	ktime_get_real_ts64(&lreq->mtime);
 
 	linger_submit(lreq);
@@ -5031,7 +5049,7 @@ int ceph_osdc_unwatch(struct ceph_osd_client *osdc,
 	req->r_abort_ctx = ceph_abort_ctx_get(lreq->abort_ctx);
 	ceph_oid_copy(&req->r_base_oid, &lreq->t.base_oid);
 	ceph_oloc_copy(&req->r_base_oloc, &lreq->t.base_oloc);
-	req->r_flags = CEPH_OSD_FLAG_WRITE;
+	req->r_flags = CEPH_OSD_FLAG_WRITE | CEPH_OSD_FLAG_FULL_TRY;
 	ktime_get_real_ts64(&req->r_mtime);
 	osd_req_op_watch_init(req, 0, CEPH_OSD_WATCH_OP_UNWATCH,
 			      lreq->linger_id, 0);

-- 
Git-155)

