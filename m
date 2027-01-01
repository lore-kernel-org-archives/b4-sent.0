From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 23:40:25 +0000
Subject: [PATCH 1/6] libceph: define CRUSH MSR rule opcodes, types and map
 tunables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-crush-msr-v1-1-6ac953081b7b@uk.ibm.com>
References: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
In-Reply-To: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Alejandro Pacheco <ale@alepacheco.dev>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798846836; l=1970;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=yYlMMYacY0SEJJLACdl/yRsQvHuE1ejVkVtALNV4u1s=;
 b=x/1V6aMHKp4Hy1YB4oGJnzfRFThWGRJWrvbAZ5EMTBw5TsYKpWh2NC2CTUrAGNzfs5ENwYReY
 BZBXg38k/wUAiLvqre90+W1BPxq1rUa1NvXJYQRBsjasDmQJPJvhoUA
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CRUSH multi-step-retry (MSR) rules, used by erasure-coded and stretch
placement, add three rule step opcodes (SET_MSR_DESCENTS,
SET_MSR_COLLISION_TRIES, CHOOSE_MSR), two rule types (MSR_FIRSTN,
MSR_INDEP) and two crush_map tunables (msr_descents, msr_collision_tries).
Define them in crush.h to match the userspace CRUSH; the decoder
(osdmap.c) and the mapper follow in later patches.

Written with the help of Claude Code, an AI coding assistant.

Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/crush/crush.h | 20 +++++++++++++++++++-
 1 file changed, 19 insertions(+), 1 deletion(-)

diff --git a/include/linux/crush/crush.h b/include/linux/crush/crush.h
index 7d243b9b1093..8e52fe745a5f 100644
--- a/include/linux/crush/crush.h
+++ b/include/linux/crush/crush.h
@@ -62,7 +62,13 @@ enum {
 	CRUSH_RULE_SET_CHOOSE_LOCAL_TRIES = 10,
 	CRUSH_RULE_SET_CHOOSE_LOCAL_FALLBACK_TRIES = 11,
 	CRUSH_RULE_SET_CHOOSELEAF_VARY_R = 12,
-	CRUSH_RULE_SET_CHOOSELEAF_STABLE = 13
+	CRUSH_RULE_SET_CHOOSELEAF_STABLE = 13,
+
+	CRUSH_RULE_SET_MSR_DESCENTS = 14,
+	CRUSH_RULE_SET_MSR_COLLISION_TRIES = 15,
+
+	/* choose variant without FIRSTN|INDEP */
+	CRUSH_RULE_CHOOSE_MSR = 16
 };
 
 /*
@@ -95,6 +101,13 @@ struct crush_rule {
 
 
 
+enum crush_rule_type {
+	CRUSH_RULE_TYPE_REPLICATED = 1,
+	CRUSH_RULE_TYPE_ERASURE = 3,
+	CRUSH_RULE_TYPE_MSR_FIRSTN = 4,
+	CRUSH_RULE_TYPE_MSR_INDEP = 5
+};
+
 /*
  * A bucket is a named container of other items (either devices or
  * other buckets).  Items within a bucket are chosen using one of a
@@ -268,6 +281,11 @@ struct crush_map {
 	 * device fails. */
 	__u8 chooseleaf_stable;
 
+	/* total descents for MSR rules */
+	__u32 msr_descents;
+	/* local collision retries for MSR rules */
+	__u32 msr_collision_tries;
+
 	/*
 	 * This value is calculated after decode or construction by
 	 * the builder. It is exposed here (rather than having a

-- 
Git-155)

