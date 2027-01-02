From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 00:24:53 -0600
Subject: [PATCH RFC net-next] udp: split connected hash4 sockets from
 hslot2 and fix early demux
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-udp-hash4-split-v1-1-150e7369e20a@gmail.com>
X-B4-Tracking: v=1; b=H4sIADWYOGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDI3MDQwMj3dKUAt2MxOIME93igpzMEl3DVGMzI3MLMzOD1CQloK6CotS0zAq
 widFKQW7OILG81BLdvNSKEqXY2loAWtRuh3IAAAA=
To: pabeni@redhat.com, kuba@kernel.org, davem@davemloft.net, 
 Eric Dumazet <edumazet@kernel.org>
Cc: willemb@google.com, linux-kernel@vger.kernel.org, kuniyu@google.com, 
 netdev@vger.kernel.org
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798871093; l=34093;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=xDe06ASepnF5H6KRmn81G01reufKEGfSE8aqfCgbjSo=;
 b=KmkpkbiMxZNXUGWt/0utujV1HyKB8IgdSoqO0lpbHfJw27a8PRyf/4OM/xv/xUDFsHI8juCiO
 h7PU6WLYzARB0QZ7ZMlKpoNzAbD00CzySp4gMbFR34Ii4qjjtBX+RGz
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When connected UDP sockets are inserted into udptable->hash4 via
udp_lib_hash4(), they remain linked in hslot2->head (and primary
hslot->head). On workloads with a SO_REUSEPORT listener and N connected
UDP sockets bound to the same (local_ip, port) -- e.g. QUIC/HTTP3,
DTLS, or WireGuard servers -- this causes three scaling issues:

1. Every unconnected / handshake / migrated packet misses lookup4 in
   O(1) and then linearly traverses all N connected sockets in
   hslot2->head inside udp{4,6}_lib_lookup2(), even though none of
   those hash4 sockets can match.
2. udp_reuseport_add_sock() linearly walks hslot->head past all N-1
   connected sockets (whose sk_reuseport_cb was cleared by
   reuseport_detach_sock()) under spin_lock_bh(&hslot->lock), making
   bulk SO_REUSEPORT bind() O(N^2).
3. __udp{4,6}_lib_demux_lookup() inspects only the first socket on
   hslot2->head and does not consult hash4, causing early demux to miss
   almost all connected sockets.

Split connected hash4 sockets out of hslot2->nulls_head into a second
hlist_nulls_head head_hash4 placed in the existing 12 bytes of tail
padding in struct udp_hslot_main (zero size growth in both struct sock
and struct udp_hslot_main), converting skc_portaddr_node / hslot2 to
hlist_nulls. Keep unconnected/listener lookups and
udp_reuseport_add_sock() on the short nulls_head list, walk primary
hslot->head in multicast delivery to avoid cross-list races, preserve
lookup4/lookup2 ordering on concurrent connect/disconnect with memory
barriers and retry, update bpf_iter_udp and udp_lib_lport_inuse2 to
cover both lists, and consult hash4 first in early demux.

Tested on Linux 7.4.0 x86_64 KVM (AMD Ryzen 9 7950X, 4 vCPU, LOCKDEP=y,
0 warnings) with 1 SO_REUSEPORT listener + N connected sockets on
127.0.0.1:4433, measuring bind+connect time and 2,000 unconnected
packets delivered to the listener (verifying connected RX and AF_UNSPEC
disconnect):

  N = 10,000:
    Before: bind+conn =  1387.42 ms | 2k RX = 226.45 ms (113.22 us/pkt)
    After:  bind+conn =   565.70 ms | 2k RX =  16.28 ms (  8.14 us/pkt)
            (2.45x faster bind+conn, 13.9x faster RX)

  N = 25,000:
    Before: bind+conn = 10042.89 ms | 2k RX = 527.17 ms (263.58 us/pkt)
    After:  bind+conn =  3326.16 ms | 2k RX =  16.39 ms (  8.20 us/pkt)
            (3.02x faster bind+conn, 32.2x faster RX, flat O(1))

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
Sending as RFC during the merge window for early feedback; happy to
split into a multi-patch series and add a net selftest for non-RFC
resubmission once net-next reopens after v7.5-rc1.
---
 include/linux/udp.h |  11 +-
 include/net/sock.h  |   2 +-
 include/net/udp.h   |  51 +++++++-
 net/ipv4/udp.c      | 341 ++++++++++++++++++++++++++++++++++------------------
 net/ipv6/udp.c      |  82 ++++++++-----
 5 files changed, 332 insertions(+), 155 deletions(-)

diff --git a/include/linux/udp.h b/include/linux/udp.h
index 998906ec3..d8bca1f1a 100644
--- a/include/linux/udp.h
+++ b/include/linux/udp.h
@@ -243,14 +243,11 @@ static inline void udp_allow_gso(struct sock *sk)
 	udp_set_bit(ACCEPT_FRAGLIST, sk);
 }
 
-#define udp_portaddr_for_each_entry(__sk, list) \
-	hlist_for_each_entry(__sk, list, __sk_common.skc_portaddr_node)
+#define udp_portaddr_for_each_entry(__sk, node, list) \
+	hlist_nulls_for_each_entry(__sk, node, list, __sk_common.skc_portaddr_node)
 
-#define udp_portaddr_for_each_entry_from(__sk) \
-	hlist_for_each_entry_from(__sk, __sk_common.skc_portaddr_node)
-
-#define udp_portaddr_for_each_entry_rcu(__sk, list) \
-	hlist_for_each_entry_rcu(__sk, list, __sk_common.skc_portaddr_node)
+#define udp_portaddr_for_each_entry_rcu(__sk, node, list) \
+	hlist_nulls_for_each_entry_rcu(__sk, node, list, __sk_common.skc_portaddr_node)
 
 #if !IS_ENABLED(CONFIG_BASE_SMALL)
 #define udp_lrpa_for_each_entry_rcu(__up, node, list) \
diff --git a/include/net/sock.h b/include/net/sock.h
index cf1aa5750..6f7e47131 100644
--- a/include/net/sock.h
+++ b/include/net/sock.h
@@ -186,7 +186,7 @@ struct sock_common {
 	int			skc_bound_dev_if;
 	union {
 		struct hlist_node	skc_bind_node;
-		struct hlist_node	skc_portaddr_node;
+		struct hlist_nulls_node	skc_portaddr_node;
 	};
 	struct proto		*skc_prot;
 	possible_net_t		skc_net;
diff --git a/include/net/udp.h b/include/net/udp.h
index 5bc25dcf2..94db28197 100644
--- a/include/net/udp.h
+++ b/include/net/udp.h
@@ -69,17 +69,21 @@ struct udp_hslot {
 /**
  *	struct udp_hslot_main - UDP hash slot used by udp_table.hash2
  *
- *	@hslot:	basic hash slot
+ *	@hslot:	basic hash slot (unconnected / non-hash4 sockets)
  *	@hash4_cnt: number of sockets in hslot4 of the same
  *		    (local port, local address)
+ *	@head_hash4: connected sockets hashed in hash4, split from hslot
+ *		     so lookup2 and reuseport scans skip them
  */
 struct udp_hslot_main {
 	struct udp_hslot	hslot; /* must be the first member */
 #if !IS_ENABLED(CONFIG_BASE_SMALL)
 	u32			hash4_cnt;
+	struct hlist_nulls_head	head_hash4;
 #endif
 } __aligned(2 * sizeof(long));
 #define UDP_HSLOT_MAIN(__hslot) ((struct udp_hslot_main *)(__hslot))
+#define UDP_HASH2_HASH4_NULLS_BIT	BIT(29)
 
 /**
  *	struct udp_table - UDP table
@@ -136,6 +140,11 @@ static inline bool udp_hashed4(const struct sock *sk)
 	return false;
 }
 
+static inline bool udp_hashed4_lockless(const struct sock *sk)
+{
+	return false;
+}
+
 static inline unsigned int udp_hash4_slot_size(void)
 {
 	return 0;
@@ -153,6 +162,17 @@ static inline void udp_hash4_inc(struct udp_hslot *hslot2)
 static inline void udp_hash4_dec(struct udp_hslot *hslot2)
 {
 }
+
+static inline struct hlist_nulls_head *
+udp_hslot2_hash4_head(struct udp_hslot *hslot2)
+{
+	return NULL;
+}
+
+static inline bool udp_hslot2_empty(const struct udp_hslot *hslot2)
+{
+	return hlist_nulls_empty(&hslot2->nulls_head);
+}
 #else /* !CONFIG_BASE_SMALL */
 
 /* Must be called with table->hash2 initialized */
@@ -161,6 +181,8 @@ static inline void udp_table_hash4_init(struct udp_table *table)
 	table->hash4 = (void *)(table->hash2 + (table->mask + 1));
 	for (int i = 0; i <= table->mask; i++) {
 		table->hash2[i].hash4_cnt = 0;
+		INIT_HLIST_NULLS_HEAD(&table->hash2[i].head_hash4,
+				      i | UDP_HASH2_HASH4_NULLS_BIT);
 
 		INIT_HLIST_NULLS_HEAD(&table->hash4[i].nulls_head, i);
 		table->hash4[i].count = 0;
@@ -179,6 +201,11 @@ static inline bool udp_hashed4(const struct sock *sk)
 	return !hlist_nulls_unhashed(&udp_sk(sk)->udp_lrpa_node);
 }
 
+static inline bool udp_hashed4_lockless(const struct sock *sk)
+{
+	return !hlist_nulls_unhashed_lockless(&udp_sk(sk)->udp_lrpa_node);
+}
+
 static inline unsigned int udp_hash4_slot_size(void)
 {
 	return sizeof(struct udp_hslot);
@@ -186,17 +213,33 @@ static inline unsigned int udp_hash4_slot_size(void)
 
 static inline bool udp_has_hash4(const struct udp_hslot *hslot2)
 {
-	return UDP_HSLOT_MAIN(hslot2)->hash4_cnt;
+	return READ_ONCE(UDP_HSLOT_MAIN(hslot2)->hash4_cnt);
 }
 
 static inline void udp_hash4_inc(struct udp_hslot *hslot2)
 {
-	UDP_HSLOT_MAIN(hslot2)->hash4_cnt++;
+	struct udp_hslot_main *main = UDP_HSLOT_MAIN(hslot2);
+
+	WRITE_ONCE(main->hash4_cnt, main->hash4_cnt + 1);
 }
 
 static inline void udp_hash4_dec(struct udp_hslot *hslot2)
 {
-	UDP_HSLOT_MAIN(hslot2)->hash4_cnt--;
+	struct udp_hslot_main *main = UDP_HSLOT_MAIN(hslot2);
+
+	WRITE_ONCE(main->hash4_cnt, main->hash4_cnt - 1);
+}
+
+static inline struct hlist_nulls_head *
+udp_hslot2_hash4_head(struct udp_hslot *hslot2)
+{
+	return &UDP_HSLOT_MAIN(hslot2)->head_hash4;
+}
+
+static inline bool udp_hslot2_empty(const struct udp_hslot *hslot2)
+{
+	return hlist_nulls_empty(&hslot2->nulls_head) &&
+	       hlist_nulls_empty(&UDP_HSLOT_MAIN(hslot2)->head_hash4);
 }
 #endif /* CONFIG_BASE_SMALL */
 
diff --git a/net/ipv4/udp.c b/net/ipv4/udp.c
index ba87a6281..c7478cb03 100644
--- a/net/ipv4/udp.c
+++ b/net/ipv4/udp.c
@@ -176,20 +176,14 @@ static int udp_lib_lport_inuse(struct net *net, __u16 num,
 	return 0;
 }
 
-/*
- * Note: we still hold spinlock of primary hash chain, so no other writer
- * can insert/delete a socket with local_port == num
- */
-static int udp_lib_lport_inuse2(struct net *net, __u16 num,
-				struct udp_hslot *hslot2,
-				struct sock *sk)
+static int udp_lib_lport_inuse2_head(struct net *net, __u16 num,
+				     struct hlist_nulls_head *head,
+				     struct sock *sk, kuid_t uid)
 {
-	kuid_t uid = sk_uid(sk);
+	struct hlist_nulls_node *node;
 	struct sock *sk2;
-	int res = 0;
 
-	spin_lock(&hslot2->lock);
-	udp_portaddr_for_each_entry(sk2, &hslot2->head) {
+	udp_portaddr_for_each_entry(sk2, node, head) {
 		if (net_eq(sock_net(sk2), net) &&
 		    sk2 != sk &&
 		    (udp_sk(sk2)->udp_port_hash == num) &&
@@ -200,27 +194,50 @@ static int udp_lib_lport_inuse2(struct net *net, __u16 num,
 			if (sk2->sk_reuseport && sk->sk_reuseport &&
 			    !rcu_access_pointer(sk->sk_reuseport_cb) &&
 			    uid_eq(uid, sk_uid(sk2))) {
-				if (udp_sk_reuseport_match(sk, sk2)) {
-					res = 0;
-					break;
-				}
+				if (udp_sk_reuseport_match(sk, sk2))
+					return 0;
 				continue;
 			}
-			res = 1;
-			break;
+			return 1;
 		}
 	}
+	return -1;
+}
+
+/*
+ * Note: we still hold spinlock of primary hash chain, so no other writer
+ * can insert/delete a socket with local_port == num
+ */
+static int udp_lib_lport_inuse2(struct net *net, __u16 num,
+				struct udp_hslot *hslot2,
+				struct sock *sk)
+{
+	struct hlist_nulls_head *head4 = udp_hslot2_hash4_head(hslot2);
+	kuid_t uid = sk_uid(sk);
+	int res;
+
+	spin_lock(&hslot2->lock);
+	res = udp_lib_lport_inuse2_head(net, num, &hslot2->nulls_head, sk, uid);
+	if (res < 0 && head4)
+		res = udp_lib_lport_inuse2_head(net, num, head4, sk, uid);
 	spin_unlock(&hslot2->lock);
-	return res;
+	return res > 0 ? 1 : 0;
 }
 
-static int udp_reuseport_add_sock(struct sock *sk, struct udp_hslot *hslot)
+static int udp_reuseport_add_sock(struct sock *sk, struct udp_hslot *hslot2)
 {
 	struct sock *sk2, *match = NULL;
+	struct hlist_nulls_node *node;
 	struct net *net = sock_net(sk);
 	kuid_t uid = sk_uid(sk);
 
-	sk_for_each(sk2, &hslot->head) {
+	/*
+	 * Connected hash4 sockets detach from their reuseport group and live
+	 * in head_hash4; scan only hslot2->nulls_head so bind() stays O(1).
+	 * Primary hslot->lock is held by caller, pinning any found match.
+	 */
+	spin_lock(&hslot2->lock);
+	udp_portaddr_for_each_entry(sk2, node, &hslot2->nulls_head) {
 		if (net_eq(sock_net(sk2), net) &&
 		    sk2 != sk &&
 		    sk2->sk_family == sk->sk_family &&
@@ -242,6 +259,7 @@ static int udp_reuseport_add_sock(struct sock *sk, struct udp_hslot *hslot)
 				match = sk2;
 		}
 	}
+	spin_unlock(&hslot2->lock);
 
 	if (match)
 		return reuseport_add_sock(sk, match, inet_rcv_saddr_any(sk));
@@ -341,8 +359,9 @@ int udp_lib_get_port(struct sock *sk, unsigned short snum,
 	udp_sk(sk)->udp_port_hash = snum;
 	udp_sk(sk)->udp_portaddr_hash ^= snum;
 	if (sk_unhashed(sk)) {
+		hslot2 = udp_hashslot2(udptable, udp_sk(sk)->udp_portaddr_hash);
 		if (sk->sk_reuseport &&
-		    udp_reuseport_add_sock(sk, hslot)) {
+		    udp_reuseport_add_sock(sk, hslot2)) {
 			inet_sk(sk)->inet_num = 0;
 			udp_sk(sk)->udp_port_hash = 0;
 			udp_sk(sk)->udp_portaddr_hash ^= snum;
@@ -355,15 +374,14 @@ int udp_lib_get_port(struct sock *sk, unsigned short snum,
 		hslot->count++;
 		sock_prot_inuse_add(sock_net(sk), sk->sk_prot, 1);
 
-		hslot2 = udp_hashslot2(udptable, udp_sk(sk)->udp_portaddr_hash);
 		spin_lock(&hslot2->lock);
 		if (IS_ENABLED(CONFIG_IPV6) && sk->sk_reuseport &&
 		    sk->sk_family == AF_INET6)
-			hlist_add_tail_rcu(&udp_sk(sk)->udp_portaddr_node,
-					   &hslot2->head);
+			hlist_nulls_add_tail_rcu(&udp_sk(sk)->udp_portaddr_node,
+						 &hslot2->nulls_head);
 		else
-			hlist_add_head_rcu(&udp_sk(sk)->udp_portaddr_node,
-					   &hslot2->head);
+			hlist_nulls_add_head_rcu(&udp_sk(sk)->udp_portaddr_node,
+						 &hslot2->nulls_head);
 		hslot2->count++;
 		spin_unlock(&hslot2->lock);
 	}
@@ -489,15 +507,23 @@ static struct sock *udp4_lib_lookup2(const struct net *net,
 				     __be32 daddr, unsigned int hnum,
 				     int dif, int sdif,
 				     struct udp_hslot *hslot2,
+				     unsigned int slot,
 				     struct sk_buff *skb)
 {
+	const struct hlist_nulls_node *node;
 	struct sock *sk, *result;
+	bool restarted = false;
 	int score, badness;
 	bool need_rescore;
 
+begin:
 	result = NULL;
 	badness = 0;
-	udp_portaddr_for_each_entry_rcu(sk, &hslot2->head) {
+	udp_portaddr_for_each_entry_rcu(sk, node, &hslot2->nulls_head) {
+		if (unlikely(udp_hashed4_lockless(sk)) && !restarted) {
+			restarted = true;
+			goto begin;
+		}
 		need_rescore = false;
 rescore:
 		score = compute_score(need_rescore ? result : sk, net, saddr,
@@ -538,6 +564,10 @@ static struct sock *udp4_lib_lookup2(const struct net *net,
 			goto rescore;
 		}
 	}
+
+	if (get_nulls_value(node) != slot)
+		goto begin;
+
 	return result;
 }
 
@@ -556,7 +586,8 @@ static void udp_rehash4(struct udp_table *udptable, struct sock *sk,
 {
 }
 
-static void udp_unhash4(struct udp_table *udptable, struct sock *sk)
+static void udp_unhash4(struct udp_table *udptable, struct sock *sk,
+			bool reinsert)
 {
 }
 #else /* !CONFIG_BASE_SMALL */
@@ -620,7 +651,8 @@ static void udp_rehash4(struct udp_table *udptable, struct sock *sk,
 	}
 }
 
-static void udp_unhash4(struct udp_table *udptable, struct sock *sk)
+static void udp_unhash4(struct udp_table *udptable, struct sock *sk,
+			bool reinsert)
 {
 	struct udp_hslot *hslot2, *hslot4;
 
@@ -628,14 +660,24 @@ static void udp_unhash4(struct udp_table *udptable, struct sock *sk)
 		hslot2 = udp_hashslot2(udptable, udp_sk(sk)->udp_portaddr_hash);
 		hslot4 = udp_hashslot4(udptable, udp_sk(sk)->udp_lrpa_hash);
 
+		spin_lock(&hslot2->lock);
+		if (reinsert) {
+			hlist_nulls_del_init_rcu(&udp_sk(sk)->udp_portaddr_node);
+			hlist_nulls_add_head_rcu(&udp_sk(sk)->udp_portaddr_node,
+						 &hslot2->nulls_head);
+			/*
+			 * Ensure sk is visible in hslot2->nulls_head before
+			 * decrementing hash4_cnt and removing from hslot4.
+			 */
+			smp_wmb();
+		}
+		udp_hash4_dec(hslot2);
+		spin_unlock(&hslot2->lock);
+
 		spin_lock(&hslot4->lock);
 		hlist_nulls_del_init_rcu(&udp_sk(sk)->udp_lrpa_node);
 		hslot4->count--;
 		spin_unlock(&hslot4->lock);
-
-		spin_lock(&hslot2->lock);
-		udp_hash4_dec(hslot2);
-		spin_unlock(&hslot2->lock);
 	}
 }
 
@@ -678,6 +720,14 @@ void udp_lib_hash4(struct sock *sk, u16 hash)
 
 	spin_lock(&hslot2->lock);
 	udp_hash4_inc(hslot2);
+	/*
+	 * Ensure concurrent lookups observe hash4_cnt > 0 before sk leaves
+	 * hslot2->nulls_head for head_hash4.
+	 */
+	smp_wmb();
+	hlist_nulls_del_init_rcu(&udp_sk(sk)->udp_portaddr_node);
+	hlist_nulls_add_head_rcu(&udp_sk(sk)->udp_portaddr_node,
+				 &UDP_HSLOT_MAIN(hslot2)->head_hash4);
 	spin_unlock(&hslot2->lock);
 
 	spin_unlock_bh(&hslot->lock);
@@ -708,6 +758,7 @@ struct sock *__udp4_lib_lookup(const struct net *net, __be32 saddr,
 {
 	struct udp_table *udptable = net->ipv4.udp_table;
 	unsigned short hnum = ntohs(dport);
+	bool checked_hash4 = false;
 	struct udp_hslot *hslot2;
 	struct sock *result, *sk;
 	unsigned int hash2;
@@ -716,19 +767,40 @@ struct sock *__udp4_lib_lookup(const struct net *net, __be32 saddr,
 	hslot2 = udp_hashslot2(udptable, hash2);
 
 	if (udp_has_hash4(hslot2)) {
+		checked_hash4 = true;
 		result = udp4_lib_lookup4(net, saddr, sport, daddr, hnum,
 					  dif, sdif, udptable);
 		if (result) /* udp4_lib_lookup4 return sk or NULL */
 			return result;
+	} else {
+		/*
+		 * Pairs with smp_wmb() in udp_unhash4() before hash4_cnt
+		 * decrement so disconnecting sockets are visible in nulls_head.
+		 */
+		smp_rmb();
 	}
 
 	/* Lookup connected or non-wildcard socket */
 	result = udp4_lib_lookup2(net, saddr, sport,
 				  daddr, hnum, dif, sdif,
-				  hslot2, skb);
+				  hslot2, hash2 & udptable->mask, skb);
 	if (!IS_ERR_OR_NULL(result) && result->sk_state == TCP_ESTABLISHED)
 		goto done;
 
+	if (!checked_hash4) {
+		/*
+		 * Pairs with smp_wmb() in udp_lib_hash4(): recheck hash4 if a
+		 * socket transitioned into hash4 while walking nulls_head.
+		 */
+		smp_rmb();
+		if (udp_has_hash4(hslot2)) {
+			sk = udp4_lib_lookup4(net, saddr, sport, daddr, hnum,
+					      dif, sdif, udptable);
+			if (sk)
+				return sk;
+		}
+	}
+
 	/* Lookup redirect from BPF */
 	if (static_branch_unlikely(&bpf_sk_lookup_enabled)) {
 		sk = inet_lookup_run_sk_lookup(net, IPPROTO_UDP, skb, sizeof(struct udphdr),
@@ -750,7 +822,7 @@ struct sock *__udp4_lib_lookup(const struct net *net, __be32 saddr,
 
 	result = udp4_lib_lookup2(net, saddr, sport,
 				  htonl(INADDR_ANY), hnum, dif, sdif,
-				  hslot2, skb);
+				  hslot2, hash2 & udptable->mask, skb);
 	if (!IS_ERR_OR_NULL(result))
 		goto done;
 
@@ -2277,7 +2349,7 @@ static void udp_unhash4_on_disconnect(struct sock *sk)
 	hslot = udp_hashslot(udptable, net, udp_sk(sk)->udp_port_hash);
 
 	spin_lock_bh(&hslot->lock);
-	udp_unhash4(udptable, sk);
+	udp_unhash4(udptable, sk, true);
 	spin_unlock_bh(&hslot->lock);
 }
 
@@ -2311,11 +2383,11 @@ void udp_lib_unhash(struct sock *sk)
 			sock_prot_inuse_add(net, sk->sk_prot, -1);
 
 			spin_lock(&hslot2->lock);
-			hlist_del_init_rcu(&udp_sk(sk)->udp_portaddr_node);
+			hlist_nulls_del_init_rcu(&udp_sk(sk)->udp_portaddr_node);
 			hslot2->count--;
 			spin_unlock(&hslot2->lock);
 
-			udp_unhash4(udptable, sk);
+			udp_unhash4(udptable, sk, false);
 		}
 		spin_unlock_bh(&hslot->lock);
 	}
@@ -2337,56 +2409,59 @@ void udp_lib_rehash(struct sock *sk, u16 newhash, u16 newhash4)
 		nhslot2 = udp_hashslot2(udptable, newhash);
 
 		if (hslot2 != nhslot2 ||
-		    rcu_access_pointer(sk->sk_reuseport_cb)) {
+		    rcu_access_pointer(sk->sk_reuseport_cb) ||
+		    udp_hashed4(sk)) {
+			struct hlist_nulls_head *nhead;
+			bool hashed4;
+
 			/* we must lock primary chain too */
 			spin_lock_bh(&hslot->lock);
 			if (rcu_access_pointer(sk->sk_reuseport_cb))
 				reuseport_detach_sock(sk);
 
+			hashed4 = udp_hashed4(sk);
+			if (hashed4) {
+				if (inet_rcv_saddr_any(sk)) {
+					udp_unhash4(udptable, sk,
+						    hslot2 == nhslot2);
+					hashed4 = false;
+				} else {
+					udp_rehash4(udptable, sk, newhash4);
+				}
+			}
+
 			if (hslot2 != nhslot2) {
+				nhead = (hashed4 && udp_hslot2_hash4_head(nhslot2)) ?
+					udp_hslot2_hash4_head(nhslot2) :
+					&nhslot2->nulls_head;
+
 				spin_lock(&hslot2->lock);
-				hlist_del_init_rcu(&udp_sk(sk)->udp_portaddr_node);
+				hlist_nulls_del_init_rcu(&udp_sk(sk)->udp_portaddr_node);
 				hslot2->count--;
+				if (hashed4)
+					udp_hash4_dec(hslot2);
 				spin_unlock(&hslot2->lock);
 
 				spin_lock(&nhslot2->lock);
-				hlist_add_head_rcu(&udp_sk(sk)->udp_portaddr_node,
-							 &nhslot2->head);
-				nhslot2->count++;
-				spin_unlock(&nhslot2->lock);
-			}
-
-			spin_unlock_bh(&hslot->lock);
-		}
-
-		/* Now process hash4 if necessary:
-		 * (1) update hslot4;
-		 * (2) update hslot2->hash4_cnt.
-		 * Note that hslot2/hslot4 should be checked separately, as
-		 * either of them may change with the other unchanged.
-		 */
-		if (udp_hashed4(sk)) {
-			spin_lock_bh(&hslot->lock);
-
-			if (inet_rcv_saddr_any(sk)) {
-				udp_unhash4(udptable, sk);
-			} else {
-				udp_rehash4(udptable, sk, newhash4);
-				if (hslot2 != nhslot2) {
-					spin_lock(&hslot2->lock);
-					udp_hash4_dec(hslot2);
-					spin_unlock(&hslot2->lock);
-
-					spin_lock(&nhslot2->lock);
+				if (hashed4) {
 					udp_hash4_inc(nhslot2);
-					spin_unlock(&nhslot2->lock);
+					/*
+					 * Publish hash4_cnt before adding sk
+					 * to nhslot2's head_hash4.
+					 */
+					smp_wmb();
 				}
+				hlist_nulls_add_head_rcu(&udp_sk(sk)->udp_portaddr_node,
+							 nhead);
+				nhslot2->count++;
+				spin_unlock(&nhslot2->lock);
 			}
 
+			udp_sk(sk)->udp_portaddr_hash = newhash;
 			spin_unlock_bh(&hslot->lock);
+		} else {
+			udp_sk(sk)->udp_portaddr_hash = newhash;
 		}
-
-		udp_sk(sk)->udp_portaddr_hash = newhash;
 	}
 }
 
@@ -2565,33 +2640,22 @@ static int __udp4_lib_mcast_deliver(struct net *net, struct sk_buff *skb,
 				    __be32 saddr, __be32 daddr)
 {
 	struct udp_table *udptable = net->ipv4.udp_table;
-	unsigned int hash2, hash2_any, offset;
 	unsigned short hnum = ntohs(uh->dest);
 	struct sock *sk, *first = NULL;
 	int dif = skb->dev->ifindex;
 	int sdif = inet_sdif(skb);
-	struct hlist_node *node;
 	struct udp_hslot *hslot;
 	struct sk_buff *nskb;
-	bool use_hash2;
 	int ret;
 
-	hash2_any = 0;
-	hash2 = 0;
+	/*
+	 * Walk the primary port hash chain so concurrent connect()/disconnect()
+	 * moves between hslot2->nulls_head and head_hash4 cannot cause
+	 * duplicate or missed multicast delivery.
+	 */
 	hslot = udp_hashslot(udptable, net, hnum);
-	use_hash2 = hslot->count > 10;
-	offset = offsetof(typeof(*sk), sk_node);
 
-	if (use_hash2) {
-		hash2_any = ipv4_portaddr_hash(net, htonl(INADDR_ANY), hnum) &
-			    udptable->mask;
-		hash2 = ipv4_portaddr_hash(net, daddr, hnum) & udptable->mask;
-start_lookup:
-		hslot = &udptable->hash2[hash2].hslot;
-		offset = offsetof(typeof(*sk), __sk_common.skc_portaddr_node);
-	}
-
-	sk_for_each_entry_offset_rcu(sk, node, &hslot->head, offset) {
+	sk_for_each_rcu(sk, &hslot->head) {
 		if (!__udp_is_mcast_sock(net, sk, uh->dest, daddr,
 					 uh->source, saddr, dif, sdif, hnum))
 			continue;
@@ -2612,12 +2676,6 @@ static int __udp4_lib_mcast_deliver(struct net *net, struct sk_buff *skb,
 			consume_skb(nskb);
 	}
 
-	/* Also lookup *:port if we are using hash2 and haven't done so yet. */
-	if (use_hash2 && hash2 != hash2_any) {
-		hash2 = hash2_any;
-		goto start_lookup;
-	}
-
 	if (first) {
 		ret = udp_queue_rcv_skb(first, skb);
 		if (ret > 0)
@@ -2840,6 +2898,7 @@ static struct sock *__udp4_lib_demux_lookup(struct net *net,
 	struct udp_table *udptable = net->ipv4.udp_table;
 	INET_ADDR_COOKIE(acookie, rmt_addr, loc_addr);
 	unsigned short hnum = ntohs(loc_port);
+	const struct hlist_nulls_node *node;
 	struct udp_hslot *hslot2;
 	unsigned int hash2;
 	__portpair ports;
@@ -2847,9 +2906,16 @@ static struct sock *__udp4_lib_demux_lookup(struct net *net,
 
 	hash2 = ipv4_portaddr_hash(net, loc_addr, hnum);
 	hslot2 = udp_hashslot2(udptable, hash2);
-	ports = INET_COMBINED_PORTS(rmt_port, hnum);
 
-	udp_portaddr_for_each_entry_rcu(sk, &hslot2->head) {
+	if (udp_has_hash4(hslot2)) {
+		sk = udp4_lib_lookup4(net, rmt_addr, rmt_port, loc_addr, hnum,
+				      dif, sdif, udptable);
+		if (sk)
+			return sk;
+	}
+
+	ports = INET_COMBINED_PORTS(rmt_port, hnum);
+	udp_portaddr_for_each_entry_rcu(sk, node, &hslot2->nulls_head) {
 		if (inet_match(net, sk, acookie, ports, dif, sdif))
 			return sk;
 		/* Only check first socket in chain */
@@ -3433,21 +3499,65 @@ struct bpf_udp_iter_state {
 
 static int bpf_iter_udp_realloc_batch(struct bpf_udp_iter_state *iter,
 				      unsigned int new_batch_sz, gfp_t flags);
-static struct sock *bpf_iter_udp_resume(struct sock *first_sk,
+static struct sock *bpf_iter_udp_first_sk(struct udp_hslot *hslot2,
+					  bool *in_hash4)
+{
+	struct hlist_nulls_head *head4;
+	struct sock *sk;
+
+	sk = hlist_nulls_entry_safe(hslot2->nulls_head.first, struct sock,
+				    __sk_common.skc_portaddr_node);
+	if (sk) {
+		*in_hash4 = false;
+		return sk;
+	}
+
+	head4 = udp_hslot2_hash4_head(hslot2);
+	if (head4) {
+		*in_hash4 = true;
+		return hlist_nulls_entry_safe(head4->first, struct sock,
+					      __sk_common.skc_portaddr_node);
+	}
+
+	*in_hash4 = false;
+	return NULL;
+}
+
+static struct sock *bpf_iter_udp_next_sk(struct udp_hslot *hslot2,
+					 struct sock *sk, bool *in_hash4)
+{
+	struct hlist_nulls_node *next = sk->__sk_common.skc_portaddr_node.next;
+	struct hlist_nulls_head *head4;
+
+	if (!is_a_nulls(next))
+		return hlist_nulls_entry(next, struct sock,
+					 __sk_common.skc_portaddr_node);
+
+	head4 = udp_hslot2_hash4_head(hslot2);
+	if (head4 && !*in_hash4) {
+		*in_hash4 = true;
+		return hlist_nulls_entry_safe(head4->first, struct sock,
+					      __sk_common.skc_portaddr_node);
+	}
+
+	return NULL;
+}
+
+static struct sock *bpf_iter_udp_resume(struct udp_hslot *hslot2,
 					union bpf_udp_iter_batch_item *cookies,
-					int n_cookies)
+					int n_cookies, bool *in_hash4)
 {
 	struct sock *sk = NULL;
 	int i;
 
 	for (i = 0; i < n_cookies; i++) {
-		sk = first_sk;
-		udp_portaddr_for_each_entry_from(sk)
+		for (sk = bpf_iter_udp_first_sk(hslot2, in_hash4); sk;
+		     sk = bpf_iter_udp_next_sk(hslot2, sk, in_hash4)) {
 			if (cookies[i].cookie == atomic64_read(&sk->sk_cookie))
-				goto done;
+				return sk;
+		}
 	}
-done:
-	return sk;
+	return NULL;
 }
 
 static struct sock *bpf_iter_udp_batch(struct seq_file *seq)
@@ -3487,13 +3597,12 @@ static struct sock *bpf_iter_udp_batch(struct seq_file *seq)
 
 	for (; state->bucket <= udptable->mask; state->bucket++) {
 		struct udp_hslot *hslot2 = &udptable->hash2[state->bucket].hslot;
+		bool in_hash4 = false, last_in_hash4 = false;
 
-		if (hlist_empty(&hslot2->head))
+		if (udp_hslot2_empty(hslot2))
 			goto next_bucket;
 
 		spin_lock_bh(&hslot2->lock);
-		sk = hlist_entry_safe(hslot2->head.first, struct sock,
-				      __sk_common.skc_portaddr_node);
 		/* Resume from the first (in iteration order) unseen socket from
 		 * the last batch that still exists in resume_bucket. Most of
 		 * the time this will just be where the last iteration left off
@@ -3501,14 +3610,19 @@ static struct sock *bpf_iter_udp_batch(struct seq_file *seq)
 		 * reads.
 		 */
 		if (state->bucket == resume_bucket)
-			sk = bpf_iter_udp_resume(sk, &iter->batch[find_cookie],
-						 end_cookie - find_cookie);
+			sk = bpf_iter_udp_resume(hslot2,
+						 &iter->batch[find_cookie],
+						 end_cookie - find_cookie,
+						 &in_hash4);
+		else
+			sk = bpf_iter_udp_first_sk(hslot2, &in_hash4);
 fill_batch:
-		udp_portaddr_for_each_entry_from(sk) {
+		for (; sk; sk = bpf_iter_udp_next_sk(hslot2, sk, &in_hash4)) {
 			if (seq_sk_match(seq, sk)) {
 				if (iter->end_sk < iter->max_sk) {
 					sock_hold(sk);
 					iter->batch[iter->end_sk++].sk = sk;
+					last_in_hash4 = in_hash4;
 				}
 				batch_sks++;
 			}
@@ -3545,9 +3659,8 @@ static struct sock *bpf_iter_udp_batch(struct seq_file *seq)
 
 			/* Pick up where we left off. */
 			sk = iter->batch[iter->end_sk - 1].sk;
-			sk = hlist_entry_safe(sk->__sk_common.skc_portaddr_node.next,
-					      struct sock,
-					      __sk_common.skc_portaddr_node);
+			in_hash4 = last_in_hash4;
+			sk = bpf_iter_udp_next_sk(hslot2, sk, &in_hash4);
 			batch_sks = iter->end_sk;
 			goto fill_batch;
 		}
@@ -3779,7 +3892,7 @@ static void __init udp_table_init(struct udp_table *table, const char *name)
 		spin_lock_init(&table->hash[i].lock);
 	}
 	for (i = 0; i <= table->mask; i++) {
-		INIT_HLIST_HEAD(&table->hash2[i].hslot.head);
+		INIT_HLIST_NULLS_HEAD(&table->hash2[i].hslot.nulls_head, i);
 		table->hash2[i].hslot.count = 0;
 		spin_lock_init(&table->hash2[i].hslot.lock);
 	}
@@ -3832,7 +3945,7 @@ static struct udp_table __net_init *udp_pernet_table_alloc(unsigned int hash_ent
 		udptable->hash[i].count = 0;
 		spin_lock_init(&udptable->hash[i].lock);
 
-		INIT_HLIST_HEAD(&udptable->hash2[i].hslot.head);
+		INIT_HLIST_NULLS_HEAD(&udptable->hash2[i].hslot.nulls_head, i);
 		udptable->hash2[i].hslot.count = 0;
 		spin_lock_init(&udptable->hash2[i].hslot.lock);
 	}
diff --git a/net/ipv6/udp.c b/net/ipv6/udp.c
index 30e093ec0..48a1cfacf 100644
--- a/net/ipv6/udp.c
+++ b/net/ipv6/udp.c
@@ -221,15 +221,22 @@ static struct sock *udp6_lib_lookup2(const struct net *net,
 		const struct in6_addr *saddr, __be16 sport,
 		const struct in6_addr *daddr, unsigned int hnum,
 		int dif, int sdif, struct udp_hslot *hslot2,
-		struct sk_buff *skb)
+		unsigned int slot, struct sk_buff *skb)
 {
+	const struct hlist_nulls_node *node;
 	struct sock *sk, *result;
+	bool restarted = false;
 	int score, badness;
 	bool need_rescore;
 
+begin:
 	result = NULL;
 	badness = -1;
-	udp_portaddr_for_each_entry_rcu(sk, &hslot2->head) {
+	udp_portaddr_for_each_entry_rcu(sk, node, &hslot2->nulls_head) {
+		if (unlikely(udp_hashed4_lockless(sk)) && !restarted) {
+			restarted = true;
+			goto begin;
+		}
 		need_rescore = false;
 rescore:
 		score = compute_score(need_rescore ? result : sk, net, saddr,
@@ -270,6 +277,10 @@ static struct sock *udp6_lib_lookup2(const struct net *net,
 			goto rescore;
 		}
 	}
+
+	if (get_nulls_value(node) != slot)
+		goto begin;
+
 	return result;
 }
 
@@ -349,6 +360,7 @@ struct sock *__udp6_lib_lookup(const struct net *net,
 {
 	struct udp_table *udptable = net->ipv4.udp_table;
 	unsigned short hnum = ntohs(dport);
+	bool checked_hash4 = false;
 	struct udp_hslot *hslot2;
 	struct sock *result, *sk;
 	unsigned int hash2;
@@ -357,19 +369,40 @@ struct sock *__udp6_lib_lookup(const struct net *net,
 	hslot2 = udp_hashslot2(udptable, hash2);
 
 	if (udp_has_hash4(hslot2)) {
+		checked_hash4 = true;
 		result = udp6_lib_lookup4(net, saddr, sport, daddr, hnum,
 					  dif, sdif, udptable);
 		if (result) /* udp6_lib_lookup4 return sk or NULL */
 			return result;
+	} else {
+		/*
+		 * Pairs with smp_wmb() in udp_unhash4() before hash4_cnt
+		 * decrement so disconnecting sockets are visible in nulls_head.
+		 */
+		smp_rmb();
 	}
 
 	/* Lookup connected or non-wildcard sockets */
 	result = udp6_lib_lookup2(net, saddr, sport,
 				  daddr, hnum, dif, sdif,
-				  hslot2, skb);
+				  hslot2, hash2 & udptable->mask, skb);
 	if (!IS_ERR_OR_NULL(result) && result->sk_state == TCP_ESTABLISHED)
 		goto done;
 
+	if (!checked_hash4) {
+		/*
+		 * Pairs with smp_wmb() in udp_lib_hash4(): recheck hash4 if a
+		 * socket transitioned into hash4 while walking nulls_head.
+		 */
+		smp_rmb();
+		if (udp_has_hash4(hslot2)) {
+			sk = udp6_lib_lookup4(net, saddr, sport, daddr, hnum,
+					      dif, sdif, udptable);
+			if (sk)
+				return sk;
+		}
+	}
+
 	/* Lookup redirect from BPF */
 	if (static_branch_unlikely(&bpf_sk_lookup_enabled)) {
 		sk = inet6_lookup_run_sk_lookup(net, IPPROTO_UDP, skb, sizeof(struct udphdr),
@@ -391,7 +424,7 @@ struct sock *__udp6_lib_lookup(const struct net *net,
 
 	result = udp6_lib_lookup2(net, saddr, sport,
 				  &in6addr_any, hnum, dif, sdif,
-				  hslot2, skb);
+				  hslot2, hash2 & udptable->mask, skb);
 	if (!IS_ERR_OR_NULL(result))
 		goto done;
 
@@ -956,33 +989,22 @@ static int __udp6_lib_mcast_deliver(struct net *net, struct sk_buff *skb,
 {
 	struct udp_table *udptable = net->ipv4.udp_table;
 	const struct udphdr *uh = udp_hdr(skb);
-	unsigned int hash2, hash2_any, offset;
 	unsigned short hnum = ntohs(uh->dest);
 	struct sock *sk, *first = NULL;
 	int sdif = inet6_sdif(skb);
 	int dif = inet6_iif(skb);
-	struct hlist_node *node;
 	struct udp_hslot *hslot;
 	struct sk_buff *nskb;
-	bool use_hash2;
 	int ret;
 
-	hash2_any = 0;
-	hash2 = 0;
+	/*
+	 * Walk the primary port hash chain so concurrent connect()/disconnect()
+	 * moves between hslot2->nulls_head and head_hash4 cannot cause
+	 * duplicate or missed multicast delivery.
+	 */
 	hslot = udp_hashslot(udptable, net, hnum);
-	use_hash2 = hslot->count > 10;
-	offset = offsetof(typeof(*sk), sk_node);
-
-	if (use_hash2) {
-		hash2_any = ipv6_portaddr_hash(net, &in6addr_any, hnum) &
-			    udptable->mask;
-		hash2 = ipv6_portaddr_hash(net, daddr, hnum) & udptable->mask;
-start_lookup:
-		hslot = &udptable->hash2[hash2].hslot;
-		offset = offsetof(typeof(*sk), __sk_common.skc_portaddr_node);
-	}
 
-	sk_for_each_entry_offset_rcu(sk, node, &hslot->head, offset) {
+	sk_for_each_rcu(sk, &hslot->head) {
 		if (!__udp_v6_is_mcast_sock(net, sk, uh->dest, daddr,
 					    uh->source, saddr, dif, sdif,
 					    hnum))
@@ -1008,12 +1030,6 @@ static int __udp6_lib_mcast_deliver(struct net *net, struct sk_buff *skb,
 			consume_skb(nskb);
 	}
 
-	/* Also lookup *:port if we are using hash2 and haven't done so yet. */
-	if (use_hash2 && hash2 != hash2_any) {
-		hash2 = hash2_any;
-		goto start_lookup;
-	}
-
 	if (first) {
 		ret = udpv6_queue_rcv_skb(first, skb);
 		if (ret > 0)
@@ -1208,6 +1224,7 @@ static struct sock *__udp6_lib_demux_lookup(struct net *net,
 {
 	struct udp_table *udptable = net->ipv4.udp_table;
 	unsigned short hnum = ntohs(loc_port);
+	const struct hlist_nulls_node *node;
 	struct udp_hslot *hslot2;
 	unsigned int hash2;
 	__portpair ports;
@@ -1215,9 +1232,16 @@ static struct sock *__udp6_lib_demux_lookup(struct net *net,
 
 	hash2 = ipv6_portaddr_hash(net, loc_addr, hnum);
 	hslot2 = udp_hashslot2(udptable, hash2);
-	ports = INET_COMBINED_PORTS(rmt_port, hnum);
 
-	udp_portaddr_for_each_entry_rcu(sk, &hslot2->head) {
+	if (udp_has_hash4(hslot2)) {
+		sk = udp6_lib_lookup4(net, rmt_addr, rmt_port, loc_addr, hnum,
+				      dif, sdif, udptable);
+		if (sk)
+			return sk;
+	}
+
+	ports = INET_COMBINED_PORTS(rmt_port, hnum);
+	udp_portaddr_for_each_entry_rcu(sk, node, &hslot2->nulls_head) {
 		if (sk->sk_state == TCP_ESTABLISHED &&
 		    inet6_match(net, sk, rmt_addr, loc_addr, ports, dif, sdif))
 			return sk;

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-udp-hash4-split-1e36278660eb

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

