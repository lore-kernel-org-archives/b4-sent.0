From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:27 +0000
Subject: [PATCH v3 26/30] libceph: name a migrated pool's stub by the pool
 that holds its data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-26-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955784; l=1730;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=9jpL4JhkPyuMcZ0ESdyM2aTvdnWoSG+JwfK71gwj3Hg=;
 b=Jp5Ft2NPciL+JeWetuEXF2468XJ+dMoDrc3EjcGmVKMXQ1SwIIkKnvF0C2XysdskgBQBnwIr+
 qgcWTmiedVwDrAQiE0znVhbUJRCgZGHYaErFRam/6PK2Ek8grzWeaME
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a pool migration the pool's name belongs to the migration target,
and the source keeps its id as a stub named .migrate-N.  Ids stored
before the migration are the stub's: a CephFS file layout's pool and an
RBD clone's parent pool.  So the ceph.file.layout and ceph.dir.layout
xattrs, and the pool_name in an rbd device's parent attribute, showed
.migrate-N instead of the pool's name.

Name a stub by its migration target in ceph_pg_pool_name_by_id(), whose
callers are those.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/osdmap.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index 53745f7aa9f4..aa09cadedc60 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -790,6 +790,12 @@ migration_tip(struct ceph_osdmap *map, struct ceph_pg_pool_info *pi)
 	return tpi ?: pi;
 }
 
+/*
+ * After a pool migration the pool's name belongs to the migration target
+ * and a source stub is named .migrate-N, while ids stored before it (a
+ * file layout's, a clone's parent's) are the stub's: name a stub by the
+ * pool that holds its data now.
+ */
 const char *ceph_pg_pool_name_by_id(struct ceph_osdmap *map, u64 id)
 {
 	struct ceph_pg_pool_info *pi;
@@ -801,7 +807,7 @@ const char *ceph_pg_pool_name_by_id(struct ceph_osdmap *map, u64 id)
 		return NULL;
 
 	pi = lookup_pg_pool(&map->pg_pools, id);
-	return pi ? pi->name : NULL;
+	return pi ? migration_tip(map, pi)->name : NULL;
 }
 EXPORT_SYMBOL(ceph_pg_pool_name_by_id);
 

-- 
Git-155)

