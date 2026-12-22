From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:08 +0000
Subject: [PATCH v3 07/30] libceph: decode pg_pool_t v32 and v33
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-7-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955783; l=5107;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=HLBYDm7x8dN9fjVyNnfnWa2iaGpXDZLVeMbkaJqMcKM=;
 b=vt15o0k3nBvBYViomazyeVXNkzrzMvdGJ4rvwrUYAPes8MUHM70W7wjvTFu6hfWkHvHQMMJ9X
 EnNsT7u5haFAe6GDYyxtVh/yqWuSz3BflscDuVnlDB26KQQIOvfHfO9
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Decode the pool fields that later patches use: stripe_width, the
non-primary shards (v32), and the shard mapping and the number of data
shards of an optimized EC pool (v33).  A shard mapping longer than
CEPH_PG_MAX_SIZE is recorded only by its length, so that it is never
used.

Ceph main encodes v31 and later only for clients with SERVER_TENTACLE,
which libceph doesn't advertise; with ceph PR 73794, also for clients
with OSD_STRETCH_ZONES, which libceph advertises at the end of this
series.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/decode.h | 20 +++++++++++++++++
 include/linux/ceph/osdmap.h | 10 +++++++++
 net/ceph/osdmap.c           | 55 +++++++++++++++++++++++++++++++++++++++++++--
 3 files changed, 83 insertions(+), 2 deletions(-)

diff --git a/include/linux/ceph/decode.h b/include/linux/ceph/decode.h
index 8fc1aed64113..16d655130746 100644
--- a/include/linux/ceph/decode.h
+++ b/include/linux/ceph/decode.h
@@ -193,6 +193,26 @@ ceph_decode_skip_n(p, end, sizeof(u8), bad)
 		}						\
 	} while (0)
 
+/*
+ * denc varint: 7 bits per byte, least significant first, the high bit
+ * set in every byte but the last
+ */
+static inline int ceph_decode_varint64(void **p, void *end, u64 *v)
+{
+	int shift = 0;
+	u8 byte;
+
+	*v = 0;
+	do {
+		if (shift > 63 || !ceph_has_room(p, end, 1))
+			return -EINVAL;
+		byte = ceph_decode_8(p);
+		*v |= (u64)(byte & 0x7f) << shift;
+		shift += 7;
+	} while (byte & 0x80);
+	return 0;
+}
+
 /*
  * struct ceph_timespec <-> struct timespec64
  */
diff --git a/include/linux/ceph/osdmap.h b/include/linux/ceph/osdmap.h
index 5fb0f247f0ab..b7ab2969ca41 100644
--- a/include/linux/ceph/osdmap.h
+++ b/include/linux/ceph/osdmap.h
@@ -2,6 +2,7 @@
 #ifndef _FS_CEPH_OSDMAP_H
 #define _FS_CEPH_OSDMAP_H
 
+#include <linux/bitmap.h>
 #include <linux/rbtree.h>
 #include <linux/ceph/types.h>
 #include <linux/ceph/decode.h>
@@ -41,6 +42,8 @@ int ceph_spg_compare(const struct ceph_spg *lhs, const struct ceph_spg *rhs);
 							will set FULL too */
 #define CEPH_POOL_FLAG_NEARFULL		(1ULL << 11) /* pool is nearfull */
 
+#define CEPH_POOL_MAX_SHARDS		128 /* shard_id_set */
+
 /*
  * How a pool's PGs must span CRUSH buckets to peer.  Changing any of it
  * starts a new interval.
@@ -70,6 +73,13 @@ struct ceph_pg_pool_info {
 	bool has_tiers;
 	u64 flags; /* CEPH_POOL_FLAG_* */
 	char *name;
+	u32 stripe_width;
+
+	DECLARE_BITMAP(nonprimary_shards, CEPH_POOL_MAX_SHARDS);
+	u32 shard_mapping_len;
+	s8 shard_mapping[CEPH_PG_MAX_SIZE];
+	u8 ec_data_shard_count; /* 0 if not set */
+
 	struct ceph_peering_crush peering_crush;
 
 	bool was_full;  /* for handle_one_map() */
diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index 340f3e14bcdd..63152e030368 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -820,6 +820,21 @@ static void __remove_pg_pool(struct rb_root *root, struct ceph_pg_pool_info *pi)
 	kfree(pi);
 }
 
+/* shard_id_set: two varint-encoded words */
+static int decode_shard_id_set(void **p, void *end, unsigned long *bits)
+{
+	u64 words[CEPH_POOL_MAX_SHARDS / 64];
+	int i, ret;
+
+	for (i = 0; i < ARRAY_SIZE(words); i++) {
+		ret = ceph_decode_varint64(p, end, &words[i]);
+		if (ret)
+			return ret;
+	}
+	bitmap_from_arr64(bits, words, CEPH_POOL_MAX_SHARDS);
+	return 0;
+}
+
 /* pool_opts_t::type_t, and the one option the client needs */
 #define POOL_OPT_STR		0
 #define POOL_OPT_INT		1
@@ -986,8 +1001,9 @@ static int decode_pool(void **p, void *end, struct ceph_pg_pool_info *pi)
 	}
 
 	if (ev >= 12)
-		/* stripe_width */
-		ceph_decode_skip_32(p, end, bad);
+		ceph_decode_32_safe(p, end, pi->stripe_width, bad);
+	else
+		pi->stripe_width = 0;
 
 	if (ev >= 13)
 		/* target_max_*, cache_target_*, cache_min_* */
@@ -1084,6 +1100,41 @@ static int decode_pool(void **p, void *end, struct ceph_pg_pool_info *pi)
 		}
 	}
 
+	if (ev >= 32) {
+		ret = decode_shard_id_set(p, end, pi->nonprimary_shards);
+		if (ret)
+			return ret;
+	} else {
+		bitmap_zero(pi->nonprimary_shards, CEPH_POOL_MAX_SHARDS);
+	}
+
+	if (ev >= 33) {
+		u8 present;
+
+		ceph_decode_32_safe(p, end, pi->shard_mapping_len, bad);
+		ceph_decode_need(p, end, pi->shard_mapping_len, bad);
+		if (pi->shard_mapping_len <= CEPH_PG_MAX_SIZE)
+			ceph_decode_copy(p, pi->shard_mapping,
+					 pi->shard_mapping_len);
+		else
+			*p += pi->shard_mapping_len;
+
+		ceph_decode_8_safe(p, end, present, bad);
+		if (present)
+			ceph_decode_8_safe(p, end, pi->ec_data_shard_count,
+					   bad);
+		else
+			pi->ec_data_shard_count = 0;
+
+		/* ec_coding_shard_count */
+		ceph_decode_8_safe(p, end, present, bad);
+		if (present)
+			ceph_decode_skip_8(p, end, bad);
+	} else {
+		pi->shard_mapping_len = 0;
+		pi->ec_data_shard_count = 0;
+	}
+
 	/* ignore the rest */
 
 	*p = pool_end;

-- 
Git-155)

