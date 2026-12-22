From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:31 +0000
Subject: [PATCH v3 30/30] libceph: advertise SERVER_PACIFIC and
 SERVER_QUINCY
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-30-a0d2eba46bc1@uk.ibm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955785; l=1542;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=euFO/nNV+7lTZT+ffMRYJVsgG4KuQ7x86ipox6L+49Q=;
 b=UBTXiUdn31UDkynj2+O+XftzmJleLlspP89RDoV5ZwhaGoaVfwuzddKv8HSs5UvsfIL24vwyc
 UxifUpeHuF8AozTue+bF3Rb9FKk2wf8MSpRG04M7CFfqIX0R8yafj9w
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither release changes anything a client decodes or sends.  The OSDMap
is encoded for a client with no more than OSDMap::SIGNIFICANT_FEATURES,
which has neither bit, so the maps libceph gets are the same with them
as without; SERVER_PACIFIC otherwise gates manager and monitor paths.
Nor do they change how the cluster sees the client: ceph_release_features()
asks the same of a Luminous through a Quincy client, so
"ceph osd set-require-min-compat-client quincy" accepts libceph either
way.

Advertise both: they claim nothing that libceph doesn't do, and the
release bits libceph advertises no longer skip Pacific and Quincy.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/ceph_features.h | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/include/linux/ceph/ceph_features.h b/include/linux/ceph/ceph_features.h
index 4aa0bffa0be4..9b6285b034f3 100644
--- a/include/linux/ceph/ceph_features.h
+++ b/include/linux/ceph/ceph_features.h
@@ -211,6 +211,8 @@ DEFINE_CEPH_FEATURE_DEPRECATED(63, 1, RESERVED_BROKEN, LUMINOUS) // client-facin
 	 CEPH_FEATURE_OSDENC |			\
 	 CEPH_FEATURE_MONENC |			\
 	 CEPH_FEATURE_SERVER_OCTOPUS |		\
+	 CEPH_FEATURE_SERVER_PACIFIC |		\
+	 CEPH_FEATURE_SERVER_QUINCY |		\
 	 CEPH_FEATURE_CRUSH_TUNABLES |		\
 	 CEPH_FEATURE_SERVER_LUMINOUS |		\
 	 CEPH_FEATURE_RESEND_ON_SPLIT |		\

-- 
Git-155)

