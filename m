From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 23:40:28 +0000
Subject: [PATCH 4/6] libceph: find CRUSH MSR rules for replicated and
 erasure pools
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-crush-msr-v1-4-6ac953081b7b@uk.ibm.com>
References: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
In-Reply-To: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Alejandro Pacheco <ale@alepacheco.dev>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798846836; l=1786;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=THQrDqk6hQOmp5u8DRqZXivqXOs7IGz7G24YULZv0kQ=;
 b=VNqKL3SwDDt4A1GZ67N5FKJ13LdyIteJrRfP/fysdOiSnBvTGmj7N8XIOt/MYdtQ+LRpjlqpF
 4XKcsZOpuwuBN8eRUhLfXJfdbD9dNAxKddVKahZesWq1n+Vwr9u+YAh
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

crush_find_rule() wants the rule type to equal the pool type, but a
replicated pool may use an MSR_FIRSTN rule and an erasure coded pool
an MSR_INDEP one (CrushWrapper::rule_valid_for_pool_type()).  The PGs
of such a pool map to no OSDs, with "no crush rule" logged.

Accept those pairs too.

Written with the help of Claude Code, an AI coding assistant.

Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/crush/mapper.c | 17 ++++++++++++++++-
 1 file changed, 16 insertions(+), 1 deletion(-)

diff --git a/net/ceph/crush/mapper.c b/net/ceph/crush/mapper.c
index 6a1f5c9615b1..bffe0859b2af 100644
--- a/net/ceph/crush/mapper.c
+++ b/net/ceph/crush/mapper.c
@@ -32,6 +32,21 @@
  * Implement the core CRUSH mapping algorithm.
  */
 
+/*
+ * MSR_FIRSTN rules serve replicated pools and MSR_INDEP rules erasure
+ * coded ones, as CrushWrapper::rule_valid_for_pool_type() allows.
+ */
+static int rule_type_matches(int rule_type, int type)
+{
+	if (rule_type == type)
+		return 1;
+	if (type == CRUSH_RULE_TYPE_REPLICATED)
+		return rule_type == CRUSH_RULE_TYPE_MSR_FIRSTN;
+	if (type == CRUSH_RULE_TYPE_ERASURE)
+		return rule_type == CRUSH_RULE_TYPE_MSR_INDEP;
+	return 0;
+}
+
 /**
  * crush_find_rule - find a crush_rule id for a given ruleset, type, and size.
  * @map: the crush_map
@@ -46,7 +61,7 @@ int crush_find_rule(const struct crush_map *map, int ruleset, int type, int size
 	for (i = 0; i < map->max_rules; i++) {
 		if (map->rules[i] &&
 		    map->rules[i]->mask.ruleset == ruleset &&
-		    map->rules[i]->mask.type == type &&
+		    rule_type_matches(map->rules[i]->mask.type, type) &&
 		    map->rules[i]->mask.min_size <= size &&
 		    map->rules[i]->mask.max_size >= size)
 			return i;

-- 
Git-155)

