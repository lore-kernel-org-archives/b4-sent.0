From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 23 Dec 2026 11:14:19 +0000
Subject: [PATCH nf] ipvs: use a keyed hash for the LBLC and LBLCR caches
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-ipvs-lblc-siphash-v1-1-148742b106ab@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBAFf6W8swvpFhX9FfGQpluzUmLI1iKU/
 nujHmdgZoVJUTFcmxVFFjV9pQrtoUGIPj2EdKgMdnxqmTvSvBhN/RTINEdvkdzx4s7Oh45ZULt
 cZNTP73lDGnH/O3v3Twnzd4Zt2wHjKsYjeQAAAA==
X-Change-ID: 20261223-ipvs-lblc-siphash-059070ac322e
To: Simon Horman <horms@verge.net.au>, Julian Anastasov <ja@ssi.bg>, 
 Pablo Neira Ayuso <pablo@netfilter.org>, Florian Westphal <fw@strlen.de>, 
 Phil Sutter <phil@nwl.cc>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>
Cc: Simon Horman <horms@kernel.org>, netdev@vger.kernel.org, 
 lvs-devel@vger.kernel.org, netfilter-devel@vger.kernel.org, 
 coreteam@netfilter.org, linux-kernel@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798024458; l=7350;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=mgdkBgESiyTOIrxRzoPMW940RA4FocA2ImOiH1DtNcs=;
 b=7xfgiLizjx/WfXtFgc3npj/DM22x6/FL67+azY+EoNbYVsHypaF2lfDND91aDzsu/eJx0sOrO
 CgHKxNgkDD1BkkuO3KyqdYydztTrsz88FeWy5A+cn++hdkcIjU9p9l1
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ip_vs_lblc_hashkey() and ip_vs_lblcr_hashkey() pick the cache bucket
with hash_32() of the packet's destination address. hash_32() has no
key, and an IPv6 address is first folded by XOR-ing its four words, so
anyone who can send traffic through a fwmark LBLC/LBLCR service can
choose destinations that all land in one of the 1024 buckets. Commit
2a3c3de660f9 ("ipvs: bound LBLCR and LBLC cache growth") caps the cache
at max_size * 3 / 2 = 24576 entries, but one bucket can hold all of
them.

A packet for an uncached destination walks its bucket twice: in
ip_vs_lblc_get() under RCU and again in ip_vs_lblc_new() under
svc->sched_lock. Once the cache is full no entry is added, so the same
uncached destinations can be sent again and again.

Measured on a 2 vCPU x86_64 VM running a 7.0 stable kernel that has the
cap, with the modules rebuilt from v7.0 sources plus the cap (and plus
this patch for the "patched" rows). The service is fwmark-based with the
usual "local 0/0" policy route, the cache is pre-filled with 24576
entries, and each figure is the mean ip_vs_*_schedule() time over 2000
new destinations:

                   spread over buckets   all in one bucket
  LBLC                     4.2 us              970 us
  LBLC, patched            5.2 us              5.4 us
  LBLCR                    6.1 us             1028 us
  LBLCR, patched           6.3 us              6.6 us

Unpatched, about 1000 one-byte UDP datagrams per second keep a CPU busy
in softirq.

Hash the whole address with siphash and a random per-table key, as the
connection table already does.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 net/netfilter/ipvs/ip_vs_lblc.c  | 21 ++++++++++++---------
 net/netfilter/ipvs/ip_vs_lblcr.c | 21 ++++++++++++---------
 2 files changed, 24 insertions(+), 18 deletions(-)

diff --git a/net/netfilter/ipvs/ip_vs_lblc.c b/net/netfilter/ipvs/ip_vs_lblc.c
index e1111c3b2721..949cb270664f 100644
--- a/net/netfilter/ipvs/ip_vs_lblc.c
+++ b/net/netfilter/ipvs/ip_vs_lblc.c
@@ -42,7 +42,8 @@
 #include <linux/kernel.h>
 #include <linux/skbuff.h>
 #include <linux/jiffies.h>
-#include <linux/hash.h>
+#include <linux/random.h>
+#include <linux/siphash.h>
 
 /* for sysctl */
 #include <linux/fs.h>
@@ -99,6 +100,7 @@ struct ip_vs_lblc_entry {
  */
 struct ip_vs_lblc_table {
 	struct rcu_head		rcu_head;
+	siphash_key_t		hash_key;	/* hash key for bucket */
 	struct hlist_head	bucket[IP_VS_LBLC_TAB_SIZE];  /* hash bucket */
 	struct timer_list       periodic_timer; /* collect stale entries */
 	struct ip_vs_service	*svc;		/* pointer back to service */
@@ -145,16 +147,16 @@ static inline void ip_vs_lblc_del(struct ip_vs_lblc_entry *en)
  *	Returns hash value for IPVS LBLC entry
  */
 static inline unsigned int
-ip_vs_lblc_hashkey(int af, const union nf_inet_addr *addr)
+ip_vs_lblc_hashkey(const struct ip_vs_lblc_table *tbl, int af,
+		   const union nf_inet_addr *addr)
 {
-	__be32 addr_fold = addr->ip;
-
 #ifdef CONFIG_IP_VS_IPV6
 	if (af == AF_INET6)
-		addr_fold = addr->ip6[0]^addr->ip6[1]^
-			    addr->ip6[2]^addr->ip6[3];
+		return siphash(&addr->in6, sizeof(addr->in6), &tbl->hash_key) &
+		       IP_VS_LBLC_TAB_MASK;
 #endif
-	return hash_32(ntohl(addr_fold), IP_VS_LBLC_TAB_BITS);
+	return siphash_1u32((__force u32)addr->ip, &tbl->hash_key) &
+	       IP_VS_LBLC_TAB_MASK;
 }
 
 
@@ -165,7 +167,7 @@ ip_vs_lblc_hashkey(int af, const union nf_inet_addr *addr)
 static void
 ip_vs_lblc_hash(struct ip_vs_lblc_table *tbl, struct ip_vs_lblc_entry *en)
 {
-	unsigned int hash = ip_vs_lblc_hashkey(en->af, &en->addr);
+	unsigned int hash = ip_vs_lblc_hashkey(tbl, en->af, &en->addr);
 
 	hlist_add_head_rcu(&en->list, &tbl->bucket[hash]);
 	atomic_inc(&tbl->entries);
@@ -177,7 +179,7 @@ static inline struct ip_vs_lblc_entry *
 ip_vs_lblc_get(int af, struct ip_vs_lblc_table *tbl,
 	       const union nf_inet_addr *addr)
 {
-	unsigned int hash = ip_vs_lblc_hashkey(af, addr);
+	unsigned int hash = ip_vs_lblc_hashkey(tbl, af, addr);
 	struct ip_vs_lblc_entry *en;
 
 	hlist_for_each_entry_rcu(en, &tbl->bucket[hash], list)
@@ -356,6 +358,7 @@ static int ip_vs_lblc_init_svc(struct ip_vs_service *svc)
 		return -ENOMEM;
 
 	svc->sched_data = tbl;
+	get_random_bytes(&tbl->hash_key, sizeof(tbl->hash_key));
 	IP_VS_DBG(6, "LBLC hash table (memory=%zdbytes) allocated for "
 		  "current service\n", sizeof(*tbl));
 
diff --git a/net/netfilter/ipvs/ip_vs_lblcr.c b/net/netfilter/ipvs/ip_vs_lblcr.c
index dfb5bf83750d..61df7b323c3f 100644
--- a/net/netfilter/ipvs/ip_vs_lblcr.c
+++ b/net/netfilter/ipvs/ip_vs_lblcr.c
@@ -41,7 +41,8 @@
 #include <linux/jiffies.h>
 #include <linux/list.h>
 #include <linux/slab.h>
-#include <linux/hash.h>
+#include <linux/random.h>
+#include <linux/siphash.h>
 
 /* for sysctl */
 #include <linux/fs.h>
@@ -269,6 +270,7 @@ struct ip_vs_lblcr_entry {
  */
 struct ip_vs_lblcr_table {
 	struct rcu_head		rcu_head;
+	siphash_key_t		hash_key;	/* hash key for bucket */
 	struct hlist_head	bucket[IP_VS_LBLCR_TAB_SIZE];  /* hash bucket */
 	atomic_t                entries;        /* number of entries */
 	int                     max_size;       /* maximum size of entries */
@@ -308,16 +310,16 @@ static inline void ip_vs_lblcr_free(struct ip_vs_lblcr_entry *en)
  *	Returns hash value for IPVS LBLCR entry
  */
 static inline unsigned int
-ip_vs_lblcr_hashkey(int af, const union nf_inet_addr *addr)
+ip_vs_lblcr_hashkey(const struct ip_vs_lblcr_table *tbl, int af,
+		    const union nf_inet_addr *addr)
 {
-	__be32 addr_fold = addr->ip;
-
 #ifdef CONFIG_IP_VS_IPV6
 	if (af == AF_INET6)
-		addr_fold = addr->ip6[0]^addr->ip6[1]^
-			    addr->ip6[2]^addr->ip6[3];
+		return siphash(&addr->in6, sizeof(addr->in6), &tbl->hash_key) &
+		       IP_VS_LBLCR_TAB_MASK;
 #endif
-	return hash_32(ntohl(addr_fold), IP_VS_LBLCR_TAB_BITS);
+	return siphash_1u32((__force u32)addr->ip, &tbl->hash_key) &
+	       IP_VS_LBLCR_TAB_MASK;
 }
 
 
@@ -328,7 +330,7 @@ ip_vs_lblcr_hashkey(int af, const union nf_inet_addr *addr)
 static void
 ip_vs_lblcr_hash(struct ip_vs_lblcr_table *tbl, struct ip_vs_lblcr_entry *en)
 {
-	unsigned int hash = ip_vs_lblcr_hashkey(en->af, &en->addr);
+	unsigned int hash = ip_vs_lblcr_hashkey(tbl, en->af, &en->addr);
 
 	hlist_add_head_rcu(&en->list, &tbl->bucket[hash]);
 	atomic_inc(&tbl->entries);
@@ -340,7 +342,7 @@ static inline struct ip_vs_lblcr_entry *
 ip_vs_lblcr_get(int af, struct ip_vs_lblcr_table *tbl,
 		const union nf_inet_addr *addr)
 {
-	unsigned int hash = ip_vs_lblcr_hashkey(af, addr);
+	unsigned int hash = ip_vs_lblcr_hashkey(tbl, af, addr);
 	struct ip_vs_lblcr_entry *en;
 
 	hlist_for_each_entry_rcu(en, &tbl->bucket[hash], list)
@@ -518,6 +520,7 @@ static int ip_vs_lblcr_init_svc(struct ip_vs_service *svc)
 		return -ENOMEM;
 
 	svc->sched_data = tbl;
+	get_random_bytes(&tbl->hash_key, sizeof(tbl->hash_key));
 	IP_VS_DBG(6, "LBLCR hash table (memory=%zdbytes) allocated for "
 		  "current service\n", sizeof(*tbl));
 

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261223-ipvs-lblc-siphash-059070ac322e

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

