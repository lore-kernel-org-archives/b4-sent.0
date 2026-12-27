From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Sun, 27 Dec 2026 21:59:20 +0000
Subject: [PATCH v2 1/2] libceph: keep a watch while its pool is full
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-libceph-backoff-unblock-pause-v2-1-a05e326b8ab5@uk.ibm.com>
References: <20261227-libceph-backoff-unblock-pause-v2-0-a05e326b8ab5@uk.ibm.com>
In-Reply-To: <20261227-libceph-backoff-unblock-pause-v2-0-a05e326b8ab5@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798408772; l=7837;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=fhsha+jLDplsg5P2Ru+LV/oMbvye7QlaNHZH7hdNj+w=;
 b=Y0qPALcwlikEfAPdA7ScoEtzuAs6FUaiPcm0NR5ZLC6mai4Ja7sLq/ngAhMZWTLoeQ/fnOjUW
 MgzUasDqaG5DT5Pn4SOhAHJW4tz90/epX4Hdhcm6ZXayNtvyNJV5aCn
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

OSDs do take a RECONNECT on a full pool, because it adds no data.  Set
CEPH_OSD_FLAG_FULL_TRY on a watch when it is reconnected, so that the
RECONNECT is sent, and make target_should_be_paused() and
abort_on_full_fn() respect FULL_TRY and FULL_FORCE, as __submit_request()
already does.  Nothing else in the kernel sets these flags, so other
requests are handled as before.

Sending the RECONNECT without the flag would not be enough.  An OSD drops
a write without FULL_TRY or FULL_FORCE, and doesn't reply, if the client
sent it with an osdmap from before the pool was marked full.  A RECONNECT
dropped like that would not be sent again while the pool is full, and the
next ping would fail in the same way.

Don't set it while an older write to the object waits for space, such as
rbd's request for the exclusive lock.  The write keeps its tid when it is
sent, after the RECONNECT, and OSDs expect the writes of a client to an
object in the order of their tids: with osd_debug_op_order set, as in
teuthology, they abort with "out of order op".  The write can't have a
new tid, because an OSD that has applied it already recognises it by its
tid.  So in that case the RECONNECT waits behind the write, and the watch
can still be lost, as before.

Set the flag on pings too, as OSDs order a ping like a write and can drop
it as well.  A ping also copies ->paused from the watch.  Clear that, as a
ping never waits for space, so that the next patch doesn't leave a ping
unsent when a backoff is lifted.

A new watch still waits for space, and "rbd map" can be killed while it
waits.  If the new watch were sent, "rbd map" of an image with the
exclusive-lock feature would go on to take the lock, which is a write and
is held as well.  Killed there, it would hang until the pool has space,
because rbd_add_acquire_lock() waits for the lock work to finish.

Claude Code, an AI coding assistant, wrote this patch and its description
and ran the tests, with the Claude Opus 5.6 model.

Reported-by: Xiubo Li <xiubo.li@clyso.com>
Link: https://lore.kernel.org/r/553611cd-21a4-4d6c-a2cc-1b0d4a870543@clyso.com
Fixes: 922dab613417 ("libceph, rbd: ceph_osd_linger_request, watch/notify v2")
Cc: stable@vger.kernel.org
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/osd_client.c | 67 +++++++++++++++++++++++++++++++++++++++++++++------
 1 file changed, 60 insertions(+), 7 deletions(-)

diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 683695e38ffb..8ef462b7051f 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -1528,6 +1528,17 @@ static bool pool_full(struct ceph_osd_client *osdc, s64 pool_id)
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
@@ -1537,13 +1548,14 @@ static bool target_should_be_paused(struct ceph_osd_client *osdc,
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
 
@@ -2500,9 +2512,7 @@ static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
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
@@ -2730,7 +2740,7 @@ static int abort_on_full_fn(struct ceph_osd_request *req, void *arg)
 	struct ceph_osd_client *osdc = req->r_osdc;
 	bool *victims = arg;
 
-	if ((req->r_flags & CEPH_OSD_FLAG_WRITE) &&
+	if (target_respects_full(&req->r_t) &&
 	    (ceph_osdmap_flag(osdc, CEPH_OSDMAP_FULL) ||
 	     pool_full(osdc, req->r_t.base_oloc.pool))) {
 		if (!*victims) {
@@ -3203,6 +3213,33 @@ static void linger_reconnect_cb(struct ceph_osd_request *req)
 	linger_put(lreq);
 }
 
+/*
+ * Returns whether a write to the object of @t is waiting on @osd.  It keeps
+ * its tid when it is sent, and OSDs expect the writes of a client to an
+ * object in the order of their tids.
+ */
+static bool has_paused_write(struct ceph_osd *osd,
+			     const struct ceph_osd_request_target *t)
+{
+	struct rb_node *n;
+	bool found = false;
+
+	mutex_lock(&osd->lock);
+	for (n = rb_first(&osd->o_requests); n && !found; n = rb_next(n)) {
+		const struct ceph_osd_request *req =
+		    rb_entry(n, struct ceph_osd_request, r_node);
+
+		found = !req->r_linger && req->r_t.paused &&
+			(req->r_t.flags & CEPH_OSD_FLAG_WRITE) &&
+			!ceph_pg_compare(&req->r_t.pgid, &t->pgid) &&
+			req->r_t.target_oloc.pool_ns ==
+						t->target_oloc.pool_ns &&
+			!strcmp(req->r_t.target_oid.name, t->target_oid.name);
+	}
+	mutex_unlock(&osd->lock);
+	return found;
+}
+
 static void send_linger(struct ceph_osd_linger_request *lreq)
 {
 	struct ceph_osd_client *osdc = lreq->osdc;
@@ -3222,6 +3259,19 @@ static void send_linger(struct ceph_osd_linger_request *lreq)
 		ceph_osdc_put_request(req);
 	}
 
+	/*
+	 * A reconnect adds no data, so OSDs take it on a full pool.  If it
+	 * waited for space, the pings would still go out and the OSD would
+	 * fail them.  But it must not overtake a write to the object that
+	 * waits for space.
+	 */
+	if (lreq->is_watch && lreq->committed) {
+		if (has_paused_write(lreq->osd, &lreq->t))
+			lreq->t.flags &= ~CEPH_OSD_FLAG_FULL_TRY;
+		else
+			lreq->t.flags |= CEPH_OSD_FLAG_FULL_TRY;
+	}
+
 	req = ceph_osdc_alloc_request(osdc, NULL, 1, true, GFP_NOIO);
 	BUG_ON(!req);
 
@@ -3313,6 +3363,9 @@ static void send_linger_ping(struct ceph_osd_linger_request *lreq)
 	BUG_ON(!req);
 
 	target_copy(&req->r_t, &lreq->t);
+	/* a ping never waits for space, whatever lreq->t says */
+	req->r_flags |= CEPH_OSD_FLAG_FULL_TRY;
+	req->r_t.paused = false;
 	osd_req_op_watch_init(req, 0, CEPH_OSD_WATCH_OP_PING, lreq->linger_id,
 			      lreq->register_gen);
 	req->r_callback = linger_ping_cb;

-- 
Git-155)

