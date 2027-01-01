From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 23:40:29 +0000
Subject: [PATCH 5/6] libceph: advertise SERVER_SQUID and CRUSH_MSR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-crush-msr-v1-5-6ac953081b7b@uk.ibm.com>
References: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
In-Reply-To: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Alejandro Pacheco <ale@alepacheco.dev>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798846836; l=2120;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=cDgpIwLDWCNgkmw1WjwiEaQvMfs7DW9AJV6OKaNEX2A=;
 b=wKdv4GdTPedVMpt3G7/J26zcU26DJ8wfOVgbUPe2NaOnr66jhmTZA/kG2Ry39XcLFSLp1UEM5
 afSKixJuN2mAegrq5c9DG3YPZP4kkkiiIUlcAp3KLn7n/jh04QYkgCb
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OSDMap encodes the CRUSH MSR tunables for clients with CRUSH_MSR,
and a pool can use an MSR rule only once every client has it.  The
kernel decodes the tunables and maps MSR rules since the previous
patches.

Bit 38, retired as OSD_ERASURE_CODES, is CRUSH_MSR in its second
incarnation; define it so and advertise it with SERVER_SQUID, which
adds nothing else for a client.

Written with the help of Claude Code, an AI coding assistant.

Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/ceph/ceph_features.h | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/include/linux/ceph/ceph_features.h b/include/linux/ceph/ceph_features.h
index 990878710a5b..fbe9d5541dc8 100644
--- a/include/linux/ceph/ceph_features.h
+++ b/include/linux/ceph/ceph_features.h
@@ -133,8 +133,8 @@ DEFINE_CEPH_FEATURE_RETIRED(34, 1, OSD_PACKED_RECOVERY, JEWEL, LUMINOUS)
 DEFINE_CEPH_FEATURE(35, 1, OSD_CACHEPOOL)
 DEFINE_CEPH_FEATURE(36, 1, CRUSH_V2)
 DEFINE_CEPH_FEATURE(37, 1, EXPORT_PEER)
-DEFINE_CEPH_FEATURE(38, 1, OSD_ERASURE_CODES)
-DEFINE_CEPH_FEATURE(38, 1, OSD_OSD_TMAP2OMAP) // overlap
+DEFINE_CEPH_FEATURE_RETIRED(38, 1, OSD_ERASURE_CODES, MIMIC, OCTOPUS)
+DEFINE_CEPH_FEATURE(38, 2, CRUSH_MSR)
 DEFINE_CEPH_FEATURE(39, 1, OSDMAP_ENC)
 DEFINE_CEPH_FEATURE(40, 1, MDS_INLINE_DATA)
 DEFINE_CEPH_FEATURE(41, 1, CRUSH_TUNABLES3)
@@ -213,6 +213,7 @@ DEFINE_CEPH_FEATURE_DEPRECATED(63, 1, RESERVED_BROKEN, LUMINOUS) // client-facin
 	 CEPH_FEATURE_SERVER_OCTOPUS |		\
 	 CEPH_FEATURE_SERVER_PACIFIC |		\
 	 CEPH_FEATURE_SERVER_QUINCY |		\
+	 CEPH_FEATURE_SERVER_SQUID |		\
 	 CEPH_FEATURE_CRUSH_TUNABLES |		\
 	 CEPH_FEATURE_SERVER_LUMINOUS |		\
 	 CEPH_FEATURE_RESEND_ON_SPLIT |		\
@@ -237,6 +238,7 @@ DEFINE_CEPH_FEATURE_DEPRECATED(63, 1, RESERVED_BROKEN, LUMINOUS) // client-facin
 	 CEPH_FEATURE_OSD_POOLRESEND |		\
 	 CEPH_FEATURE_MDS_QUOTA |		\
 	 CEPH_FEATURE_CRUSH_V4 |		\
+	 CEPH_FEATURE_CRUSH_MSR |		\
 	 CEPH_FEATUREMASK_OSD_STRETCH_ZONES |	\
 	 CEPH_FEATURE_NEW_OSDOP_ENCODING |	\
 	 CEPH_FEATURE_SERVER_JEWEL |		\

-- 
Git-155)

