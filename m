From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 10 Dec 2026 04:03:29 +0100
Subject: [PATCH v3 3/5] libceph: get a full osdmap after failing to apply
 an incremental
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-libceph-upmap-primary-v3-3-8d0bedf164bf@clyso.com>
References: <20261210-b4-libceph-upmap-primary-v3-0-8d0bedf164bf@clyso.com>
In-Reply-To: <20261210-b4-libceph-upmap-primary-v3-0-8d0bedf164bf@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796872009; l=16990;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=tRunueJnz1jT/yaFZ0uC5eAPnyeO/YUeJLtlU4I4tT4=;
 b=BSi+3PMLGIumTNsW/jSJx7y82TJyE8FxJFilbYWtl2he9CN9f/BA4lO/dvJxw/YNjw9gohQrL
 xOvLGd2+emaBJYE4+f9FzwCsciOue2e8XqC8ml1gFH+zcCzK3dlbjZl
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

osdmap_apply_incremental() updates the map in place and advances its
epoch before it decodes new_pools, new_pg_temp, new_pg_upmap_items and
the like, each of which can fail, with -ENOMEM in particular.  On
failure the map is left half updated at the new epoch.  Any repeat of
that epoch is then ignored, the next incrementals are applied on top
of it, and whatever was missed stays missed until a full map happens
to replace it, while requests are routed with it.  This has been so
since incremental maps were first applied in place.

Instead, mark the map invalid when an incremental fails to apply, for
any error, also one hit before the map was changed.  While it is
invalid, pause new requests as for an epoch barrier, ignore
incrementals, and ask the monitor for its latest full map (subscribing
from epoch 0), taking it also at the epoch of the invalid one, but not
an older one.  Once it arrives, recalculate all requests as after a gap
in the maps.  If the full map cannot be decoded either, ask again from
the periodic timeout work, once per osd_keepalive_timeout, so that a
map that keeps failing does not turn into a request loop.

The invalid map must not be trusted to tell that a pool is gone
either.  Its epoch is already advanced, so a monitor reply to a pool
check names that epoch as the latest, and __decode_pools() removes a
pool whose new_pools entry it fails to decode, also one that exists.
Requests to such a pool failed with -ENOENT at once: rbd writes got
I/O errors, reads of an existing object returned zeroes, the header
watch could not be reestablished, and a map with an existing client
reported the pool as missing.  So, while the map is invalid:

  - check_pool_dne() and check_linger_pool_dne() decide nothing and
    leave it to scan_requests() once the full map is installed;
  - kick_requests() links a request whose pool is missing to the
    homeless OSD before it checks the pool, so that it is scanned
    again rather than left on no list at all, also if a map check
    for it completes while the map is invalid;
  - ceph_wait_for_latest_osdmap() does not take the invalid map as
    the latest one, also if the monitor reported an older epoch as
    the newest.

Nor are its FULL flags trusted: with abort_on_full, a later message
whose incrementals were ignored made ceph_osdc_abort_on_full() fail
writes with -ENOSPC to a pool that was no longer full.

calc_target() also forgets the acting set when the pool is missing,
as for a new target: when the pool comes back with the full map and
its PG maps to the same OSDs, the request is otherwise left on the
homeless OSD forever.

Tested by injecting -ENOMEM into the decoding of a new
pg_upmap_primary entry (the next patch adds that decoder), then
reading the 31 objects of the PG from a krbd device:

  +-------------------------------------+--------------+---------+
  |                                     | before       | after   |
  +-------------------------------------+--------------+---------+
  | pg_upmap_primary in the kernel map  | missing      | present |
  | ... after a later incremental       | missing      | present |
  | reads completed                     | 0/31         | 31/31   |
  | OSD log                             | misdirected  | clean   |
  +-------------------------------------+--------------+---------+

Before, the reads went to the old primary, which dropped them as
misdirected, and they completed only after that OSD was marked down.
With every full map failing to decode as well, the client asked for
one every 5 seconds (3 failed full maps in 10 seconds), and took the
next one once the injection stopped.

And by injecting -ENOMEM into the new_pools entry of the pool of a
mapped krbd image ("ceph osd pool set-quota"), with the next 3 full
maps failing too:

  +--------------------------------------+-------------+-------------+
  | while the map is invalid             | without the | with them   |
  |                                      | pool checks |             |
  +--------------------------------------+-------------+-------------+
  | new read of written data             | zeroes      | data, ~14s  |
  | new write                            | EIO         | ok, ~14s    |
  | read in flight, inc N-1 moves its PG | zeroes      | data, ~18s  |
  | primary, inc N fails (same message)  |             |             |
  | header watch reconnect               | lost for    | back after  |
  |                                      | good        | the full map|
  | map another image of the pool        | ENOENT      | ok, ~15s    |
  +--------------------------------------+-------------+-------------+

And with abort_on_full, a pool whose FULL flag a failed incremental
did not get to clear, and "ceph osd pause" so that incrementals keep
coming while the map is invalid: a write after the flag was cleared
in the cluster failed with ENOSPC before, and completed once the full
map was installed after.

A pool really deleted still fails I/O with ENOENT within a second.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Link: https://lore.kernel.org/all/20261202131101.582425-1-amarkuze@redhat.com/
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 include/linux/ceph/osd_client.h |   1 +
 net/ceph/ceph_common.c          |  27 ++++++++-
 net/ceph/debugfs.c              |   5 +-
 net/ceph/osd_client.c           | 121 ++++++++++++++++++++++++++++++++--------
 4 files changed, 125 insertions(+), 29 deletions(-)

diff --git a/include/linux/ceph/osd_client.h b/include/linux/ceph/osd_client.h
index ba4618ac38b0..4e4091f6e68f 100644
--- a/include/linux/ceph/osd_client.h
+++ b/include/linux/ceph/osd_client.h
@@ -411,6 +411,7 @@ struct ceph_osd_client {
 	struct list_head       osd_lru;       /* idle osds */
 	spinlock_t             osd_lru_lock;
 	u32		       epoch_barrier;
+	bool		       osdmap_invalid; /* need a full map */
 	struct ceph_osd        homeless_osd;
 	atomic64_t             last_tid;      /* tid of last request */
 	u64                    last_linger_id;
diff --git a/net/ceph/ceph_common.c b/net/ceph/ceph_common.c
index 67e88f30409d..316c21b3606a 100644
--- a/net/ceph/ceph_common.c
+++ b/net/ceph/ceph_common.c
@@ -862,18 +862,39 @@ EXPORT_SYMBOL(ceph_open_session);
 int ceph_wait_for_latest_osdmap(struct ceph_client *client,
 				unsigned long timeout)
 {
+	struct ceph_osd_client *osdc = &client->osdc;
 	u64 newest_epoch;
+	bool have;
 	int ret;
 
 	ret = ceph_monc_get_version(&client->monc, "osdmap", &newest_epoch);
 	if (ret)
 		return ret;
 
-	if (client->osdc.osdmap->epoch >= newest_epoch)
+	/* an invalid map can be at the newest epoch without its contents */
+	down_read(&osdc->lock);
+	have = osdc->osdmap->epoch >= newest_epoch && !osdc->osdmap_invalid;
+	up_read(&osdc->lock);
+	if (have)
 		return 0;
 
-	ceph_osdc_maybe_request_map(&client->osdc);
-	return ceph_monc_wait_osdmap(&client->monc, newest_epoch, timeout);
+	ceph_osdc_maybe_request_map(osdc);
+	ret = ceph_monc_wait_osdmap(&client->monc, newest_epoch, timeout);
+	if (ret)
+		return ret;
+
+	/*
+	 * monc is told of a map only once it is valid, but the newest
+	 * epoch can be older than an invalid map, e.g. if the monitor
+	 * replied before the epoch that failed to apply was committed:
+	 * wait for the full map to replace it then.
+	 */
+	ret = wait_event_interruptible_timeout(client->auth_wq,
+					       !READ_ONCE(osdc->osdmap_invalid),
+					       ceph_timeout_jiffies(timeout));
+	if (ret < 0)
+		return ret;
+	return ret ? 0 : -ETIMEDOUT;
 }
 EXPORT_SYMBOL(ceph_wait_for_latest_osdmap);
 
diff --git a/net/ceph/debugfs.c b/net/ceph/debugfs.c
index 20674e5d2711..79c9714cfda9 100644
--- a/net/ceph/debugfs.c
+++ b/net/ceph/debugfs.c
@@ -71,8 +71,9 @@ static int osdmap_show(struct seq_file *s, void *p)
 	if (map == NULL)
 		goto out_unlock;
 
-	seq_printf(s, "epoch %u barrier %u flags 0x%x\n", map->epoch,
-			osdc->epoch_barrier, map->flags);
+	seq_printf(s, "epoch %u barrier %u flags 0x%x%s\n", map->epoch,
+		   osdc->epoch_barrier, map->flags,
+		   osdc->osdmap_invalid ? " invalid" : "");
 
 	for (n = rb_first(&map->pg_pools); n; n = rb_next(n)) {
 		struct ceph_pg_pool_info *pi =
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 66c19fe0c53e..8d415c46cd08 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -1544,7 +1544,8 @@ static bool target_should_be_paused(struct ceph_osd_client *osdc,
 	WARN_ON(pi->id != t->target_oloc.pool);
 	return ((t->flags & CEPH_OSD_FLAG_READ) && pauserd) ||
 	       ((t->flags & CEPH_OSD_FLAG_WRITE) && pausewr) ||
-	       (osdc->osdmap->epoch < osdc->epoch_barrier);
+	       (osdc->osdmap->epoch < osdc->epoch_barrier) ||
+	       osdc->osdmap_invalid;
 }
 
 static int pick_random_replica(const struct ceph_osds *acting)
@@ -1639,11 +1640,8 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 
 	t->epoch = osdc->osdmap->epoch;
 	pi = ceph_pg_pool_by_id(osdc->osdmap, t->base_oloc.pool);
-	if (!pi) {
-		t->osd = CEPH_HOMELESS_OSD;
-		ct_res = CALC_TARGET_POOL_DNE;
-		goto out;
-	}
+	if (!pi)
+		goto pool_dne;
 
 	force_resend = target_force_resend(osdc, t, pi);
 
@@ -1657,11 +1655,8 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 			t->target_oloc.pool = pi->write_tier;
 
 		pi = ceph_pg_pool_by_id(osdc->osdmap, t->target_oloc.pool);
-		if (!pi) {
-			t->osd = CEPH_HOMELESS_OSD;
-			ct_res = CALC_TARGET_POOL_DNE;
-			goto out;
-		}
+		if (!pi)
+			goto pool_dne;
 
 		/*
 		 * The monitor bumps the resend epoch of the pool whose
@@ -1760,6 +1755,18 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 		ct_res = CALC_TARGET_NEED_RESEND;
 	else
 		ct_res = CALC_TARGET_NO_ACTION;
+	goto out;
+
+pool_dne:
+	/*
+	 * Forget the mapping as well, as for a new target.  A pool that
+	 * is missing only from an invalid map (see osdmap_invalid) comes
+	 * back with the full map, and the request must then be sent
+	 * again, also if its PG still maps to the same OSDs.
+	 */
+	t->osd = CEPH_HOMELESS_OSD;
+	ceph_osds_init(&t->acting);
+	ct_res = CALC_TARGET_POOL_DNE;
 
 out:
 	dout("%s t %p -> %d%d%d%d ct_res %d osd%d\n", __func__, t, unpaused,
@@ -2411,6 +2418,7 @@ static void send_request(struct ceph_osd_request *req)
 static void maybe_request_map(struct ceph_osd_client *osdc)
 {
 	bool continuous = false;
+	u32 epoch;
 
 	verify_osdc_locked(osdc);
 	WARN_ON(!osdc->osdmap->epoch);
@@ -2424,8 +2432,10 @@ static void maybe_request_map(struct ceph_osd_client *osdc)
 		dout("%s osdc %p onetime\n", __func__, osdc);
 	}
 
-	if (ceph_monc_want_map(&osdc->client->monc, CEPH_SUB_OSDMAP,
-			       osdc->osdmap->epoch + 1, continuous))
+	/* epoch 0 asks for the latest full map */
+	epoch = osdc->osdmap_invalid ? 0 : osdc->osdmap->epoch + 1;
+	if (ceph_monc_want_map(&osdc->client->monc, CEPH_SUB_OSDMAP, epoch,
+			       continuous))
 		ceph_monc_renew_subs(&osdc->client->monc);
 }
 
@@ -2458,9 +2468,11 @@ static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
 	if (osdc->abort_err) {
 		dout("req %p abort_err %d\n", req, osdc->abort_err);
 		err = osdc->abort_err;
-	} else if (osdc->osdmap->epoch < osdc->epoch_barrier) {
-		dout("req %p epoch %u barrier %u\n", req, osdc->osdmap->epoch,
-		     osdc->epoch_barrier);
+	} else if (osdc->osdmap->epoch < osdc->epoch_barrier ||
+		   osdc->osdmap_invalid) {
+		dout("req %p epoch %u barrier %u invalid %d\n", req,
+		     osdc->osdmap->epoch, osdc->epoch_barrier,
+		     osdc->osdmap_invalid);
 		req->r_t.paused = true;
 		maybe_request_map(osdc);
 	} else if ((req->r_flags & CEPH_OSD_FLAG_WRITE) &&
@@ -2739,6 +2751,19 @@ static void check_pool_dne(struct ceph_osd_request *req)
 	verify_osdc_wrlocked(osdc);
 	WARN_ON(!map->epoch);
 
+	/*
+	 * An invalid map may lack the pool only because the incremental
+	 * that failed to apply did not get to it, while its epoch is
+	 * already the one the monitor reports as the latest.  Decide
+	 * once the full map has replaced it: scan_requests() gets back
+	 * here then.
+	 */
+	if (osdc->osdmap_invalid) {
+		dout("%s req %p tid %llu map invalid\n", __func__, req,
+		     req->r_tid);
+		return;
+	}
+
 	if (req->r_attempts) {
 		/*
 		 * We sent a request earlier, which means that
@@ -3382,6 +3407,13 @@ static void check_linger_pool_dne(struct ceph_osd_linger_request *lreq)
 	verify_osdc_wrlocked(osdc);
 	WARN_ON(!map->epoch);
 
+	/* see check_pool_dne() */
+	if (osdc->osdmap_invalid) {
+		dout("%s lreq %p linger_id %llu map invalid\n", __func__,
+		     lreq, lreq->linger_id);
+		return;
+	}
+
 	if (lreq->register_gen) {
 		lreq->map_dne_bound = map->epoch;
 		dout("%s lreq %p linger_id %llu pool disappeared\n", __func__,
@@ -3574,6 +3606,16 @@ static void handle_timeout(struct work_struct *work)
 	if (atomic_read(&osdc->num_homeless) || !list_empty(&slow_osds))
 		maybe_request_map(osdc);
 
+	/*
+	 * Ask for the full map again if the last one could not be
+	 * decoded either, once per tick rather than right away, so a
+	 * map that keeps failing does not turn into a request loop.
+	 */
+	if (osdc->osdmap_invalid) {
+		maybe_request_map(osdc);
+		ceph_monc_renew_subs(&osdc->client->monc);
+	}
+
 	while (!list_empty(&slow_osds)) {
 		struct ceph_osd *osd = list_first_entry(&slow_osds,
 							struct ceph_osd,
@@ -4130,14 +4172,16 @@ static int handle_one_map(struct ceph_osd_client *osdc,
 				WARN_ON(pi->was_full);
 		}
 
-		if (osdc->osdmap->epoch &&
-		    osdc->osdmap->epoch + 1 < newmap->epoch) {
+		if ((osdc->osdmap->epoch &&
+		     osdc->osdmap->epoch + 1 < newmap->epoch) ||
+		    osdc->osdmap_invalid) {
 			WARN_ON(incremental);
 			skipped_map = true;
 		}
 
 		ceph_osdmap_destroy(osdc->osdmap);
 		osdc->osdmap = newmap;
+		WRITE_ONCE(osdc->osdmap_invalid, false);
 	}
 
 	was_full &= !ceph_osdmap_flag(osdc, CEPH_OSDMAP_FULL);
@@ -4180,6 +4224,14 @@ static void kick_requests(struct ceph_osd_client *osdc,
 			ct_res = calc_target(osdc, &req->r_t, false);
 			if (ct_res == CALC_TARGET_POOL_DNE) {
 				erase_request(need_resend, req);
+				/*
+				 * Link it to the homeless OSD, so that it is
+				 * scanned again if check_pool_dne() does not
+				 * complete it.
+				 */
+				link_request(lookup_create_osd(osdc,
+							       req->r_t.osd,
+							       true), req);
 				check_pool_dne(req);
 			}
 		}
@@ -4254,14 +4306,27 @@ void ceph_osdc_handle_map(struct ceph_osd_client *osdc, struct ceph_msg *msg)
 		epoch = ceph_decode_32(&p);
 		maplen = ceph_decode_32(&p);
 		ceph_decode_need(&p, end, maplen, bad);
-		if (osdc->osdmap->epoch &&
+		if (osdc->osdmap->epoch && !osdc->osdmap_invalid &&
 		    osdc->osdmap->epoch + 1 == epoch) {
 			dout("applying incremental map %u len %d\n",
 			     epoch, maplen);
 			err = handle_one_map(osdc, p, p + maplen, true,
 					     &need_resend, &need_resend_linger);
-			if (err)
+			if (err) {
+				/*
+				 * The map may have been changed in part,
+				 * and a repeat of this epoch would not be
+				 * applied: stop routing requests with it
+				 * until a full map replaces it.  This is
+				 * done for any error, also for one hit
+				 * before the map was changed.
+				 */
+				pr_err("osdc failed to apply incremental map %u, requesting a full map\n",
+				       epoch);
+				WRITE_ONCE(osdc->osdmap_invalid, true);
+				maybe_request_map(osdc);
 				goto bad;
+			}
 			handled_incremental = true;
 		} else {
 			dout("ignoring incremental map %u len %d\n",
@@ -4284,7 +4349,9 @@ void ceph_osdc_handle_map(struct ceph_osd_client *osdc, struct ceph_msg *msg)
 		if (nr_maps > 1) {
 			dout("skipping non-latest full map %u len %d\n",
 			     epoch, maplen);
-		} else if (osdc->osdmap->epoch >= epoch) {
+		} else if (osdc->osdmap->epoch > epoch ||
+			   (osdc->osdmap->epoch == epoch &&
+			    !osdc->osdmap_invalid)) {
 			dout("skipping full map %u len %d, "
 			     "older than our %u\n", epoch, maplen,
 			     osdc->osdmap->epoch);
@@ -4315,9 +4382,15 @@ void ceph_osdc_handle_map(struct ceph_osd_client *osdc, struct ceph_msg *msg)
 
 	kick_requests(osdc, &need_resend, &need_resend_linger);
 
-	ceph_osdc_abort_on_full(osdc);
-	ceph_monc_got_map(&osdc->client->monc, CEPH_SUB_OSDMAP,
-			  osdc->osdmap->epoch);
+	/*
+	 * Keep asking for the full map while the current one is invalid,
+	 * and do not take FULL flags from it either.
+	 */
+	if (!osdc->osdmap_invalid) {
+		ceph_osdc_abort_on_full(osdc);
+		ceph_monc_got_map(&osdc->client->monc, CEPH_SUB_OSDMAP,
+				  osdc->osdmap->epoch);
+	}
 	up_write(&osdc->lock);
 	wake_up_all(&osdc->client->auth_wq);
 	return;

-- 
2.53.0

