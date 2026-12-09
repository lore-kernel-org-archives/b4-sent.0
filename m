From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Wed, 09 Dec 2026 13:41:08 +0000
Subject: [PATCH 25/25] libceph: advertise SERVER_OCTOPUS and
 OSD_STRETCH_ZONES
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-libceph-ec-direct-reads-pool-migration-v1-25-855629aab191@uk.ibm.com>
References: <20261209-libceph-ec-direct-reads-pool-migration-v1-0-855629aab191@uk.ibm.com>
In-Reply-To: <20261209-libceph-ec-direct-reads-pool-migration-v1-0-855629aab191@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796823657; l=2544;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=V60bC8E5/C6VOGNCmW+R2OhAuwUvGfF+5uVT3W2U7Y4=;
 b=+PLTUKIthqpTYvtVlJYNM7u5SICurbLvvn8VZjViQIARj3ttboeSicPypCs1gUl2wOytTX/y4
 ip7R8Erf03UDR21AarZBYoqJPnURH3nckgx6MxFUOrY3K7ELZ5sXegv
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A client gets pg_pool_t v35, pool migration and EC direct reads for one
feature: OSD_STRETCH_ZONES, also known as POOL_MIGRATION.  It reuses
bit 54, OSD_HITSET_GMT until Octopus, in incarnation 4, marked by
SERVER_JEWEL, SERVER_MIMIC and SERVER_OCTOPUS, which the Luminous to
Nautilus clients that may still send the bit as OSD_HITSET_GMT lack.

Define it and advertise it, together with SERVER_OCTOPUS, which it
needs.

Written with the help of Claude Code, an AI coding assistant.

Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/ceph_features.h | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/include/linux/ceph/ceph_features.h b/include/linux/ceph/ceph_features.h
index 69b655543b8a..4aa0bffa0be4 100644
--- a/include/linux/ceph/ceph_features.h
+++ b/include/linux/ceph/ceph_features.h
@@ -10,6 +10,7 @@
 #define CEPH_FEATURE_INCARNATION_1 (0ull)
 #define CEPH_FEATURE_INCARNATION_2 (1ull<<57)              // SERVER_JEWEL
 #define CEPH_FEATURE_INCARNATION_3 ((1ull<<57)|(1ull<<28)) // SERVER_MIMIC
+#define CEPH_FEATURE_INCARNATION_4 ((1ull<<57)|(1ull<<28)|(1ull<<16)) // SERVER_OCTOPUS
 
 #define DEFINE_CEPH_FEATURE(bit, incarnation, name)			\
 	static const uint64_t __maybe_unused CEPH_FEATURE_##name = (1ULL<<bit);		\
@@ -161,6 +162,8 @@ DEFINE_CEPH_FEATURE_RETIRED(52, 1, OSD_PROXY_WRITE_FEATURES, MIMIC, OCTOPUS)
 DEFINE_CEPH_FEATURE(52, 2, SERVER_UMBRELLA)
 DEFINE_CEPH_FEATURE_RETIRED(53, 1, ERASURE_CODE_PLUGINS_V3, MIMIC, OCTOPUS)
 DEFINE_CEPH_FEATURE_RETIRED(54, 1, OSD_HITSET_GMT, MIMIC, OCTOPUS)
+DEFINE_CEPH_FEATURE(54, 4, OSD_STRETCH_ZONES)
+DEFINE_CEPH_FEATURE(54, 4, POOL_MIGRATION) // overlap
 DEFINE_CEPH_FEATURE(55, 1, HAMMER_0_94_4)
 DEFINE_CEPH_FEATURE(56, 1, NEW_OSDOP_ENCODING)
 DEFINE_CEPH_FEATURE(57, 1, MON_STATEFUL_SUB)
@@ -207,6 +210,7 @@ DEFINE_CEPH_FEATURE_DEPRECATED(63, 1, RESERVED_BROKEN, LUMINOUS) // client-facin
 	 CEPH_FEATURE_PGPOOL3 |			\
 	 CEPH_FEATURE_OSDENC |			\
 	 CEPH_FEATURE_MONENC |			\
+	 CEPH_FEATURE_SERVER_OCTOPUS |		\
 	 CEPH_FEATURE_CRUSH_TUNABLES |		\
 	 CEPH_FEATURE_SERVER_LUMINOUS |		\
 	 CEPH_FEATURE_RESEND_ON_SPLIT |		\
@@ -230,6 +234,7 @@ DEFINE_CEPH_FEATURE_DEPRECATED(63, 1, RESERVED_BROKEN, LUMINOUS) // client-facin
 	 CEPH_FEATURE_OSD_POOLRESEND |		\
 	 CEPH_FEATURE_MDS_QUOTA |		\
 	 CEPH_FEATURE_CRUSH_V4 |		\
+	 CEPH_FEATUREMASK_OSD_STRETCH_ZONES |	\
 	 CEPH_FEATURE_NEW_OSDOP_ENCODING |	\
 	 CEPH_FEATURE_SERVER_JEWEL |		\
 	 CEPH_FEATURE_MON_STATEFUL_SUB |	\

-- 
Git-155)

