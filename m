From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:17 +0000
Subject: [PATCH v3 16/30] libceph: add GET_INTERNAL_VERSIONS_V2 op and EC
 direct read flags
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-16-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955784; l=1752;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=6/ABn3rI4uDa06xX8PAsDneDlBI/mAVIrrMYrBbffT8=;
 b=LTBIHBujlsdXkUUFuhzMv+rLFKfavb3ScrzOYsB5C0u8BUs3h8pKWtI4CwfPbGniAJzD2wrBW
 xPGoxLCdAt0CwpTbTMSOYo8TGcgfAQ9FqMYVUpJtJ4ZynlRRsBhvJ/k
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Mirror ceph.git: GET_INTERNAL_VERSIONS_V2 returns the versions an
object's shard has, so that a read split across the shards of an
erasure coded pool can check that all of its parts are from the same
write.  CEPH_OSD_FLAG_EC_DIRECT_READ marks a read sent to a shard
directly, rather than to the primary; FAIL_ON_EAGAIN and FORCE_OSD are
set on the sub-reads of such a split read.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/rados.h | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/include/linux/ceph/rados.h b/include/linux/ceph/rados.h
index 5b5c33845301..31006b1ac54a 100644
--- a/include/linux/ceph/rados.h
+++ b/include/linux/ceph/rados.h
@@ -226,6 +226,9 @@ extern const char *ceph_osd_state_name(int s);
 									    \
 	f(LIST_SNAPS,	__CEPH_OSD_OP(RD, DATA, 10),	"list-snaps")	    \
 									    \
+	f(GET_INTERNAL_VERSIONS_V2, __CEPH_OSD_OP(RD, DATA, 34),	    \
+	  "get-internal-versions-v2")					    \
+									    \
 	/* sync */							    \
 	f(SYNC_READ,	__CEPH_OSD_OP(RD, DATA, 11),	"sync_read")	    \
 									    \
@@ -413,6 +416,9 @@ enum {
 	CEPH_OSD_FLAG_KNOWN_REDIR = 0x400000,  /* redirect bit is authoritative */
 	CEPH_OSD_FLAG_FULL_TRY =    0x800000,  /* try op despite full flag */
 	CEPH_OSD_FLAG_FULL_FORCE = 0x1000000,  /* force op despite full flag */
+	CEPH_OSD_FLAG_EC_DIRECT_READ = 0x10000000, /* EC read of one shard */
+	CEPH_OSD_FLAG_FAIL_ON_EAGAIN = 0x20000000, /* fail op on -EAGAIN */
+	CEPH_OSD_FLAG_FORCE_OSD = 0x40000000,  /* target OSD is forced */
 };
 
 enum {

-- 
Git-155)

