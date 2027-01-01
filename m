From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 23:40:30 +0000
Subject: [PATCH 6/6] libceph: advertise SERVER_TENTACLE and SERVER_UMBRELLA
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-crush-msr-v1-6-6ac953081b7b@uk.ibm.com>
References: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
In-Reply-To: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Alejandro Pacheco <ale@alepacheco.dev>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798846836; l=1571;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=5PEmtoJ0pRJUTj9lmqnPvq4+D52NZKmnKzHQ9LpRFAk=;
 b=66CUR/O/y8QIPeikGHTVS7DTMHU21xSHez8aWKUTLQlbSiDyk46J82c1iXrrBe+g37qWc6UlP
 snBV0In/rFWCTZgt0EX2CehSiwO8y/GaDkjlIFuHmt6XLwH4N05bK90
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither adds a message or map field that the kernel doesn't handle.

They follow SERVER_SQUID and CRUSH_MSR, so that libceph advertises a
release only once it has the features of the releases before it, CRUSH
MSR rules among them.

With them, the OSDMap encodes pools in at least the Tentacle (v32) or
Umbrella (v33) format, which the kernel decodes, instead of stepping
down to the pre-Tentacle format whenever OSD_STRETCH_ZONES isn't among
the map's encoding features.  An OSD then takes the EC shard of a
request as computed the current way, with the primary-first pg_temp
order of optimized EC pools undone, as the kernel does once the pool
carries its non-primary shards, rather than correcting it as for an
older client.

Written with the help of Claude Code, an AI coding assistant.

Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/ceph_features.h | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/include/linux/ceph/ceph_features.h b/include/linux/ceph/ceph_features.h
index fbe9d5541dc8..51965f0c6bd7 100644
--- a/include/linux/ceph/ceph_features.h
+++ b/include/linux/ceph/ceph_features.h
@@ -214,6 +214,8 @@ DEFINE_CEPH_FEATURE_DEPRECATED(63, 1, RESERVED_BROKEN, LUMINOUS) // client-facin
 	 CEPH_FEATURE_SERVER_PACIFIC |		\
 	 CEPH_FEATURE_SERVER_QUINCY |		\
 	 CEPH_FEATURE_SERVER_SQUID |		\
+	 CEPH_FEATURE_SERVER_TENTACLE |		\
+	 CEPH_FEATURE_SERVER_UMBRELLA |		\
 	 CEPH_FEATURE_CRUSH_TUNABLES |		\
 	 CEPH_FEATURE_SERVER_LUMINOUS |		\
 	 CEPH_FEATURE_RESEND_ON_SPLIT |		\

-- 
Git-155)

