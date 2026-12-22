From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:21 +0000
Subject: [PATCH v3 20/30] libceph: support one-shot requests to a given
 shard
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-20-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955784; l=6674;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=YYWfsb6romAwVg0wJ0xVvR5gGhcPQe0muxy64wELEbU=;
 b=4VgCxxnvuq1O/yOcNTLz0kSycfum2/kz2ArabNnCGnOc70UJ5ZNhOusmYS8H3eREa1HQvfM8q
 PSjuDJOc7GQASLpd6JEy55Nqxq873YApt4WFHzK4FB64wRhjCAsRzSt
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The sub-reads of an EC split read each go to a given shard and must not
be retried elsewhere: if the shard has no OSD, its PG changes or its OSD
fails the read with -EAGAIN, the split read gives up and reads from the
primary instead.  Let CEPH_OSD_FLAG_FORCE_OSD send a request to shard
r_t.ec_forced_shard, and CEPH_OSD_FLAG_FAIL_ON_EAGAIN complete it with
-EAGAIN in those cases rather than retry it, as Objecter does.  Such a
request keeps CEPH_OSD_FLAG_EC_DIRECT_READ when its PG changes.

A read that is planned for one shard is good only where it was planned:
r_t.ec_forced_osd and r_t.ec_forced_pool name the OSD and the pool that
the shard was chosen in, and calc_target() leaves the request homeless,
to fail with -EAGAIN, unless that OSD still has that shard in that
pool.  A redirect fails it with -EAGAIN as well.  For the redirect of a
pool migration that is what Objecter does, and the migration watermark
is left alone: the primary's redirect of the retry moves it.  Other
redirects, which Objecter follows, don't reach such a read: tiers allow
no reads from shards.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/osd_client.h |  3 +++
 net/ceph/osd_client.c           | 56 ++++++++++++++++++++++++++++++++++++++---
 2 files changed, 56 insertions(+), 3 deletions(-)

diff --git a/include/linux/ceph/osd_client.h b/include/linux/ceph/osd_client.h
index 58f58d122ff2..07af094228a0 100644
--- a/include/linux/ceph/osd_client.h
+++ b/include/linux/ceph/osd_client.h
@@ -236,6 +236,9 @@ struct ceph_osd_request_target {
 	bool used_replica;
 	u64 ec_read_off;                   /* the read of a 1-op request */
 	u64 ec_read_len;                   /* ditto */
+	int ec_forced_shard;               /* for CEPH_OSD_FLAG_FORCE_OSD */
+	int ec_forced_osd;                 /* ditto: the OSD it was on */
+	s64 ec_forced_pool;                /* ditto: the pool it was in */
 	bool paused;
 	bool ask_source;                   /* see calc_migration_target() */
 
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 8ca03482791d..e26f18553385 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -468,6 +468,9 @@ static void target_copy(struct ceph_osd_request_target *dest,
 	dest->used_replica = src->used_replica;
 	dest->ec_read_off = src->ec_read_off;
 	dest->ec_read_len = src->ec_read_len;
+	dest->ec_forced_shard = src->ec_forced_shard;
+	dest->ec_forced_osd = src->ec_forced_osd;
+	dest->ec_forced_pool = src->ec_forced_pool;
 	dest->paused = src->paused;
 	dest->ask_source = src->ask_source;
 
@@ -1905,7 +1908,8 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 	ceph_pg_to_up_acting_osds(osdc->osdmap, pi, &pgid, &up, &acting);
 	/* OSDs drop direct and replica reads sent in an earlier interval */
 	if ((any_change || t->used_replica ||
-	     (t->flags & CEPH_OSD_FLAG_EC_DIRECT_READ)) &&
+	     (t->flags & (CEPH_OSD_FLAG_EC_DIRECT_READ |
+			  CEPH_OSD_FLAG_FORCE_OSD))) &&
 	    ceph_is_new_interval(&t->acting,
 				 &acting,
 				 &t->up,
@@ -1967,7 +1971,8 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 		t->peering_crush = pi->peering_crush; /* struct */
 
 		/* a direct read whose PG changed goes to the primary */
-		if (t->flags & CEPH_OSD_FLAG_EC_DIRECT_READ)
+		if ((t->flags & CEPH_OSD_FLAG_EC_DIRECT_READ) &&
+		    !(t->flags & CEPH_OSD_FLAG_FORCE_OSD))
 			t->flags &= ~(CEPH_OSD_FLAG_BALANCE_READS |
 				      CEPH_OSD_FLAG_LOCALIZE_READS |
 				      CEPH_OSD_FLAG_EC_DIRECT_READ);
@@ -1986,6 +1991,24 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 			}
 			t->osd = acting.osds[pos];
 			t->used_replica = t->osd != acting.primary;
+		} else if (t->flags & CEPH_OSD_FLAG_FORCE_OSD) {
+			int shard = t->ec_forced_shard;
+
+			/*
+			 * That shard only, and only where the read was
+			 * planned for it, as in Objecter: homeless, to
+			 * be failed with -EAGAIN, if the object is in
+			 * another pool by now or the shard is on
+			 * another OSD.
+			 */
+			if (pi->id == t->ec_forced_pool &&
+			    shard < acting.size &&
+			    acting.osds[shard] == t->ec_forced_osd)
+				t->osd = acting.osds[shard];
+			else
+				t->osd = CEPH_HOMELESS_OSD;
+			t->spgid.shard = shard;
+			t->used_replica = true;
 		} else {
 			int shard = ec_direct_read_shard(t, pi, &acting);
 
@@ -2827,6 +2850,9 @@ static void __submit_request(struct ceph_osd_request *req, bool wrlocked)
 		}
 	} else if (!osd_homeless(osd)) {
 		need_send = true;
+	} else if (req->r_flags & CEPH_OSD_FLAG_FAIL_ON_EAGAIN) {
+		dout("req %p fail_on_eagain homeless\n", req);
+		err = -EAGAIN;
 	} else {
 		maybe_request_map(osdc);
 	}
@@ -4432,6 +4458,20 @@ static void handle_reply(struct ceph_osd *osd, struct ceph_msg *msg)
 		WARN_ON(1); /* MOSDOpReply v4 is assumed */
 	}
 
+	if ((req->r_flags & CEPH_OSD_FLAG_FAIL_ON_EAGAIN) &&
+	    (m.redirect.migration_wm || !ceph_oloc_empty(&m.redirect.oloc))) {
+		/*
+		 * A read that was planned for one shard isn't sent
+		 * anywhere else: it fails with -EAGAIN, as in Objecter.
+		 * The watermark of a pool migration is left alone, the
+		 * primary's redirect of the retry moves it on.
+		 */
+		dout("req %p tid %llu redirect, fail_on_eagain\n", req,
+		     req->r_tid);
+		complete_request(req, -EAGAIN);
+		goto out_unlock_session;
+	}
+
 	if (m.redirect.migration_wm) {
 		struct ceph_pg pgid = m.pgid; /* struct */
 		struct migration_wm *mw;
@@ -4475,7 +4515,8 @@ static void handle_reply(struct ceph_osd *osd, struct ceph_msg *msg)
 		goto out_unlock_osdc;
 	}
 
-	if (m.result == -EAGAIN) {
+	if (m.result == -EAGAIN &&
+	    !(req->r_flags & CEPH_OSD_FLAG_FAIL_ON_EAGAIN)) {
 		dout("req %p tid %llu EAGAIN\n", req, req->r_tid);
 		unlink_request(osd, req);
 		mutex_unlock(&osd->lock);
@@ -4667,10 +4708,19 @@ static void scan_requests(struct ceph_osd *osd,
 			fallthrough;
 		case CALC_TARGET_NEED_RESEND:
 			cancel_map_check(req);
+			if (req->r_flags & CEPH_OSD_FLAG_FAIL_ON_EAGAIN) {
+				complete_request(req, -EAGAIN);
+				break;
+			}
 			unlink_request(osd, req);
 			insert_request(need_resend, req);
 			break;
 		case CALC_TARGET_POOL_DNE:
+			if (req->r_flags & CEPH_OSD_FLAG_FAIL_ON_EAGAIN) {
+				cancel_map_check(req);
+				complete_request(req, -EAGAIN);
+				break;
+			}
 			check_pool_dne(req);
 			break;
 		}

-- 
Git-155)

