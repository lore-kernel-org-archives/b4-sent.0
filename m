From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:09 +0000
Subject: [PATCH v3 08/30] libceph: decode pg_pool_t v34
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-8-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955783; l=3998;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=cFg54Lwhhizndc77e2Csl4iq9tH8q/qlDWLVR3+KfqE=;
 b=77+Y7RUw2bPsMf0KtdqOnUFHLLOX5AwiUUtaFoL0HL3MTZhktbv7IJcZ+c+otCuuZPA2aiXbl
 RAZwWqwP9m9B7ByuA1kxgetXi0zCO+EjmFYWjBJGeb2OsXYN8cmWcEp
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Decode the pool migration state that v34 adds: the source, the target
and the root of the pool's migration chain, each optional, the PGs that
are migrating now, in ascending order, and the lowest PG that has
migrated.  Pools encoded before v34 take part in no migration.

The monitors encode v34 only for clients with SERVER_VAMPIRE, or with
OSD_STRETCH_ZONES (bit 54) once ceph PR 73794 is in, which encodes v35
for it.  libceph advertises bit 54 at the end of this series.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/osdmap.h |  7 ++++
 net/ceph/osdmap.c           | 80 +++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 87 insertions(+)

diff --git a/include/linux/ceph/osdmap.h b/include/linux/ceph/osdmap.h
index b7ab2969ca41..ef7ad5ba605d 100644
--- a/include/linux/ceph/osdmap.h
+++ b/include/linux/ceph/osdmap.h
@@ -80,6 +80,13 @@ struct ceph_pg_pool_info {
 	s8 shard_mapping[CEPH_PG_MAX_SIZE];
 	u8 ec_data_shard_count; /* 0 if not set */
 
+	s64 migration_src; /* -1 if none */
+	s64 migration_target; /* ditto */
+	s64 migration_root; /* ditto */
+	u32 *migrating_pgs; /* PG seeds, ascending */
+	u32 num_migrating_pgs;
+	u32 lowest_migrated_pg;
+
 	struct ceph_peering_crush peering_crush;
 
 	bool was_full;  /* for handle_one_map() */
diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index 63152e030368..82c5735ec57d 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -817,6 +817,7 @@ static void __remove_pg_pool(struct rb_root *root, struct ceph_pg_pool_info *pi)
 {
 	erase_pg_pool(root, pi);
 	kfree(pi->name);
+	kvfree(pi->migrating_pgs);
 	kfree(pi);
 }
 
@@ -835,6 +836,57 @@ static int decode_shard_id_set(void **p, void *end, unsigned long *bits)
 	return 0;
 }
 
+static int decode_optional_pool_id(void **p, void *end, s64 *id)
+{
+	u8 present;
+
+	ceph_decode_8_safe(p, end, present, e_inval);
+	if (present)
+		ceph_decode_64_safe(p, end, *id, e_inval);
+	else
+		*id = -1;
+	return 0;
+
+e_inval:
+	return -EINVAL;
+}
+
+static int decode_migrating_pgs(void **p, void *end,
+				struct ceph_pg_pool_info *pi)
+{
+	u32 *pgs = NULL;
+	u32 len, i;
+	int ret;
+
+	ceph_decode_32_safe(p, end, len, e_inval);
+	/* no more PGs than the buffer holds, before allocating for them */
+	if (len > (size_t)(end - *p) / CEPH_PGID_ENCODING_LEN)
+		goto e_inval;
+	if (len) {
+		pgs = kvmalloc_array(len, sizeof(*pgs), GFP_NOIO);
+		if (!pgs)
+			return -ENOMEM;
+	}
+	for (i = 0; i < len; i++) {
+		struct ceph_pg pgid;
+
+		ret = ceph_decode_pgid(p, end, &pgid);
+		if (ret) {
+			kvfree(pgs);
+			return ret;
+		}
+		pgs[i] = pgid.seed;
+	}
+
+	kvfree(pi->migrating_pgs);
+	pi->migrating_pgs = pgs;
+	pi->num_migrating_pgs = len;
+	return 0;
+
+e_inval:
+	return -EINVAL;
+}
+
 /* pool_opts_t::type_t, and the one option the client needs */
 #define POOL_OPT_STR		0
 #define POOL_OPT_INT		1
@@ -1135,6 +1187,34 @@ static int decode_pool(void **p, void *end, struct ceph_pg_pool_info *pi)
 		pi->ec_data_shard_count = 0;
 	}
 
+	if (ev >= 34) {
+		ret = decode_optional_pool_id(p, end, &pi->migration_src);
+		if (ret)
+			return ret;
+
+		ret = decode_optional_pool_id(p, end, &pi->migration_target);
+		if (ret)
+			return ret;
+
+		ret = decode_migrating_pgs(p, end, pi);
+		if (ret)
+			return ret;
+
+		ceph_decode_32_safe(p, end, pi->lowest_migrated_pg, bad);
+
+		ret = decode_optional_pool_id(p, end, &pi->migration_root);
+		if (ret)
+			return ret;
+	} else {
+		pi->migration_src = -1;
+		pi->migration_target = -1;
+		pi->migration_root = -1;
+		kvfree(pi->migrating_pgs);
+		pi->migrating_pgs = NULL;
+		pi->num_migrating_pgs = 0;
+		pi->lowest_migrated_pg = 0;
+	}
+
 	/* ignore the rest */
 
 	*p = pool_end;

-- 
Git-155)

