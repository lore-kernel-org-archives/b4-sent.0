From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 18:19:37 +0000
Subject: [PATCH v4 10/30] libceph: treat enabling EC optimizations on a
 pool as a new interval
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-ec-direct-reads-pool-migration-v4-10-21712ffd582b@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798827587; l=4664;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=n7s0htHzBlxHFOvc1oIoB2MtNFIBFbTZM6CoCkmT3oU=;
 b=Pggemz3ISK31WBF6LX3hKU8Db+ICric8mxEgwEDacGhXWw5BaoqAOpvGXB8PpuprIXoQodJfs
 LLLdG6JlsLMDGOYWJPZgUkhHmJT7s49/6p4mo2UCKXAVzg1ELaZZdcr
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

OSDs start a new interval for the PGs of a pool when EC optimizations
are enabled on it, see PastIntervals::is_new_interval() in ceph.git.
Resend requests then, as for the other new interval conditions.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/osd_client.h | 1 +
 include/linux/ceph/osdmap.h     | 2 ++
 net/ceph/osd_client.c           | 6 ++++++
 net/ceph/osdmap.c               | 3 +++
 4 files changed, 12 insertions(+)

diff --git a/include/linux/ceph/osd_client.h b/include/linux/ceph/osd_client.h
index 6c09c6efac77..f70989c6886d 100644
--- a/include/linux/ceph/osd_client.h
+++ b/include/linux/ceph/osd_client.h
@@ -222,6 +222,7 @@ struct ceph_osd_request_target {
 	int min_size;
 	bool sort_bitwise;
 	bool recovery_deletes;
+	bool ec_optimizations;
 	struct ceph_peering_crush peering_crush;
 
 	unsigned int flags;                /* CEPH_OSD_FLAG_* */
diff --git a/include/linux/ceph/osdmap.h b/include/linux/ceph/osdmap.h
index 20061559b1f0..78800994a383 100644
--- a/include/linux/ceph/osdmap.h
+++ b/include/linux/ceph/osdmap.h
@@ -323,6 +323,8 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
 			  bool new_sort_bitwise,
 			  bool old_recovery_deletes,
 			  bool new_recovery_deletes,
+			  bool old_ec_optimizations,
+			  bool new_ec_optimizations,
 			  const struct ceph_peering_crush *old_peering_crush,
 			  const struct ceph_peering_crush *new_peering_crush,
 			  const struct ceph_pg *pgid);
diff --git a/net/ceph/osd_client.c b/net/ceph/osd_client.c
index 163f52242f69..accc30ef84ae 100644
--- a/net/ceph/osd_client.c
+++ b/net/ceph/osd_client.c
@@ -454,6 +454,7 @@ static void target_copy(struct ceph_osd_request_target *dest,
 	dest->min_size = src->min_size;
 	dest->sort_bitwise = src->sort_bitwise;
 	dest->recovery_deletes = src->recovery_deletes;
+	dest->ec_optimizations = src->ec_optimizations;
 	dest->peering_crush = src->peering_crush; /* struct */
 
 	dest->flags = src->flags;
@@ -1667,6 +1668,7 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 	bool sort_bitwise = ceph_osdmap_flag(osdc, CEPH_OSDMAP_SORTBITWISE);
 	bool recovery_deletes = ceph_osdmap_flag(osdc,
 						 CEPH_OSDMAP_RECOVERY_DELETES);
+	bool ec_optimizations;
 	enum calc_target_result ct_res;
 
 	t->epoch = osdc->osdmap->epoch;
@@ -1713,6 +1715,7 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 	__ceph_object_locator_to_pg(pi, &t->target_oid, &t->target_oloc, &pgid);
 	last_pgid.pool = pgid.pool;
 	last_pgid.seed = ceph_stable_mod(pgid.seed, t->pg_num, t->pg_num_mask);
+	ec_optimizations = pi->flags & CEPH_POOL_FLAG_EC_OPTIMIZATIONS;
 
 	ceph_pg_to_up_acting_osds(osdc->osdmap, pi, &pgid, &up, &acting);
 	/* an OSD drops a read that it got as a replica in an earlier interval */
@@ -1731,6 +1734,8 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 				 sort_bitwise,
 				 t->recovery_deletes,
 				 recovery_deletes,
+				 t->ec_optimizations,
+				 ec_optimizations,
 				 &t->peering_crush,
 				 &pi->peering_crush,
 				 &last_pgid))
@@ -1766,6 +1771,7 @@ static enum calc_target_result calc_target(struct ceph_osd_client *osdc,
 		t->pg_num_mask = pi->pg_num_mask;
 		t->sort_bitwise = sort_bitwise;
 		t->recovery_deletes = recovery_deletes;
+		t->ec_optimizations = ec_optimizations;
 		t->peering_crush = pi->peering_crush; /* struct */
 
 		if ((t->flags & (CEPH_OSD_FLAG_BALANCE_READS |
diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index 05fb221f7144..05c633a6fbb7 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -2651,6 +2651,8 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
 			  bool new_sort_bitwise,
 			  bool old_recovery_deletes,
 			  bool new_recovery_deletes,
+			  bool old_ec_optimizations,
+			  bool new_ec_optimizations,
 			  const struct ceph_peering_crush *old_peering_crush,
 			  const struct ceph_peering_crush *new_peering_crush,
 			  const struct ceph_pg *pgid)
@@ -2664,6 +2666,7 @@ bool ceph_is_new_interval(const struct ceph_osds *old_acting,
 	       ceph_pg_is_merge_target(pgid, old_pg_num, new_pg_num) ||
 	       old_sort_bitwise != new_sort_bitwise ||
 	       old_recovery_deletes != new_recovery_deletes ||
+	       old_ec_optimizations != new_ec_optimizations ||
 	       memcmp(old_peering_crush, new_peering_crush,
 		      sizeof(*old_peering_crush));
 }

-- 
Git-155)

