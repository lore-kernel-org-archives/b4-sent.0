From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:26 +0000
Subject: [PATCH v3 25/30] libceph: count a migration target's full flags in
 ceph_pg_pool_flags()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-25-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955784; l=2673;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=h9pwGjxazXqZO9b4iMQADtqK5ly6Ly7UBXafmit4EBc=;
 b=ZcRszPLKZqZ4Hpm/Ahyb9oJDSYtn7UgcIiQSjtpttWjrstTSn3yXXuAaEH+74cuqGm3dVIFWo
 cIpRXGjuyXmBpDr3NvEU0zy2Hqo2srk0QCpX0EfHhS4wxrjfmC316xh
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_write_iter() fails a write with -ENOSPC up front, and makes it
synchronous when near full, by the flags of the pool in the file's
layout.  After a pool migration that pool is the source stub: it keeps
its id but none of the data, and never gets a full flag, which the pool
that holds the data now, the migration target, gets instead.  So while
the target is full a buffered write still goes into the page cache and
fails only at writeback, where on a pool that has not migrated write()
fails.

Every stub of a migration chain names the newest pool as its migration
target.  Add that pool's full flags to the stub's in
ceph_pg_pool_flags(), whose only caller is that check.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/osdmap.c | 27 ++++++++++++++++++++++++++-
 1 file changed, 26 insertions(+), 1 deletion(-)

diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index 4cd5799e18dd..53745f7aa9f4 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -775,6 +775,21 @@ struct ceph_pg_pool_info *ceph_pg_pool_by_id(struct ceph_osdmap *map, u64 id)
 	return lookup_pg_pool(&map->pg_pools, id);
 }
 
+/*
+ * The pool that holds the data of pool @pi now: a pool migration source
+ * stub keeps its id but none of the data, and every stub of a migration
+ * chain names the newest pool as its target.
+ */
+static struct ceph_pg_pool_info *
+migration_tip(struct ceph_osdmap *map, struct ceph_pg_pool_info *pi)
+{
+	struct ceph_pg_pool_info *tpi = NULL;
+
+	if (pi->migration_target >= 0)
+		tpi = lookup_pg_pool(&map->pg_pools, pi->migration_target);
+	return tpi ?: pi;
+}
+
 const char *ceph_pg_pool_name_by_id(struct ceph_osdmap *map, u64 id)
 {
 	struct ceph_pg_pool_info *pi;
@@ -804,12 +819,22 @@ int ceph_pg_poolid_by_name(struct ceph_osdmap *map, const char *name)
 }
 EXPORT_SYMBOL(ceph_pg_poolid_by_name);
 
+/*
+ * The flags of pool @id, with the full flags of the pool that holds its
+ * data if it has migrated: a file layout keeps the id of the pool it was
+ * made for, which is then a stub that never gets full.
+ */
 u64 ceph_pg_pool_flags(struct ceph_osdmap *map, u64 id)
 {
 	struct ceph_pg_pool_info *pi;
 
 	pi = lookup_pg_pool(&map->pg_pools, id);
-	return pi ? pi->flags : 0;
+	if (!pi)
+		return 0;
+
+	return pi->flags | (migration_tip(map, pi)->flags &
+			    (CEPH_POOL_FLAG_FULL | CEPH_POOL_FLAG_FULL_QUOTA |
+			     CEPH_POOL_FLAG_NEARFULL));
 }
 EXPORT_SYMBOL(ceph_pg_pool_flags);
 

-- 
Git-155)

