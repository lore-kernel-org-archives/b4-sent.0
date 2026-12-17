MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ipv6-rthdr-bound-v6-1-e5e891496975@certik.com>
X-B4-Tracking: v=1; b=H4sIAFN0I2sC/yWMywrCMBBFf6XM2gEbdBR/RVzkMTUjkpRJWoTSf
 zfR5TncezYorMIFbsMGyqsUyakBHQbw0aYno4TGYI6GRjNeUOaVUGsMii4vKSA5muz1ZMmeGdp
 tVp7k80veIXGFx1+Wxb3Y1x7rM2cLo1ObfOyqcAo15zd2D/v+BelrAQyZAAAA
X-Change-ID: 20261217-ipv6-rthdr-bound-6b6fa84a6a5e
From: Dickson Wu <dickson.wu@certik.com>
Date: Thu, 17 Dec 2026 05:54:11 +0000
Subject: [PATCH net v6] ipv6: bound routing header recursion
To: netdev@vger.kernel.org
Cc: dsahern@kernel.org, idosch@nvidia.com, davem@davemloft.net, 
 edumazet@kernel.org, kuba@kernel.org, pabeni@redhat.com, willemb@google.com, 
 horms@kernel.org, andrew+netdev@lunn.ch, david.lebrun@uclouvain.be, 
 alex.aring@gmail.com, andrea.mayer@uniroma2.it, rostedt@goodmis.org, 
 bigeasy@linutronix.de, clrkwllms@kernel.org, linux-rt-devel@lists.linux.dev, 
 sdf.kernel@gmail.com, kuniyu@google.com, wang.zhan@smartx.com, 
 mkarsten@uwaterloo.ca
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797485651; l=11224;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=aOWpx44urGjfWM6mDtMkzkqyQUSbmA+zUckj9bbn+rE=;
 b=VkhhB/Tl1My4tsDu3vl6h1YPydXEIK8latd3kvDpn9mCZPGcjFRUISJeAEtmLR2e5ZJtfuxki
 CGhf6qb3351CoeuK/sq27qP2N9cvO0fXiAlj6kginGng9tGwIT20ztd
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SRH and RPL receivers call dst_input() after looking up each next
segment. A non-loopback route can select ip6_input() and re-enter the
receiver without consuming Hop Limit. A long routing header can then
overflow the kernel stack, with or without a VRF.

Bound synchronous non-loopback routing-header handoffs with a separate
receive depth in struct netdev_xmit. Make the routing-header, lwtunnel,
BPF, and noqueue device guards check the sum of receive and transmit
recursion. Tunnel transmit keeps its five-level transmit-only threshold
when receive depth is zero and also checks the sum when routing-header
handoffs are active. An admitted guarded handoff can raise the sum to
XMIT_RECURSION_LIMIT + 1; the next guarded handoff is rejected in either
entry order.

The routing-header path does not increment transmit recursion, so
dev_recursion_level() keeps its meaning for multicast loopback and
socket MTU or fragmentation decisions. Keep dst_input() so LOCAL_IN
sees each processed segment. Count routing-header limit drops as input
discards and describe their recursion drop reason accurately. Report a
combined-limit drop as a recursion limit rather than a virtual-device
dead loop.

AI-assisted source review found the re-entry path. QEMU guests confirmed
it by sending deep SRH and RPL packets through VRF, veth, and no-VRF
anycast local routes. Base panicked; patched survived and dropped at the
limit. A routing-header chain forwarded into nested IPv6 tunnels reached
the receiver on base, while patched stopped at the shared limit.
Reproduction needed no kernel changes or error injection, only guest
network setup and crafted packets. Twelve SRv6 selftests had identical
results on base and patched kernels.

This bug was found and the fix prepared with AI coding tools (OpenAI
Codex agents, with review by Claude).

Fixes: 1ababeba4a21 ("ipv6: implement dataplane support for rthdr type 4 (Segment Routing Header)")
Fixes: 8610c7c6e3bd ("net: ipv6: add support for rpl sr exthdr")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v6:
- Make the routing-header, lwtunnel, BPF, and noqueue device guards use
  the combined depth, addressing the Sashiko review of v5.
- Keep routing-header depth next to transmit depth in struct netdev_xmit
  on both normal and PREEMPT_RT kernels.
- Preserve the five-level transmit-only tunnel threshold when no
  routing-header handoff is active.
- Report a combined-limit drop as a recursion limit in the tunnel and
  noqueue paths. Put validation in the commit body.
- v5: https://lore.kernel.org/r/20261215-ipv6-rthdr-bound-v5-1-aeec68f8d318@certik.com

Tested: W=1 normal and KASAN touched objects and images on base and v6,
and W=1 PREEMPT_RT touched objects on v6, at net tip 57f37cc793dc.
Touched objects had zero warnings; all four images shared two unrelated
kernel-doc warnings. Base deep SRH and RPL guests panicked; v6 survived
and counted the no-VRF anycast limit drops. Both mixed receive orders
stopped after nine admitted handoffs on v6. A seven-segment SRH tunnel
control delivered on base and v6 with zero new transmit errors. The
forwarding routing-header egress case delivered on base and stopped at
the combined limit on v6, with a recursion-limit diagnostic.
Twelve SRv6 selftests had identical exit statuses on both images.
A KASAN depth-zero tunnel guest reached three tunnel entries and
delivered on base and v6 with no errors. A four-handoff routing-header
egress guest delivered on KASAN base and dropped at the combined limit
on KASAN v6, with the recursion-limit diagnostic.

 include/linux/netdevice.h      | 36 ++++++++++++++++++++++++++++++++--
 include/linux/netdevice_xmit.h |  1 +
 include/net/dropreason-core.h  |  5 ++---
 include/net/ip6_tunnel.h       | 13 +++++++++---
 net/core/dev.c                 |  8 ++++++--
 net/ipv4/ip_tunnel_core.c      | 13 +++++++++---
 net/ipv6/exthdrs.c             | 18 +++++++++++++++--
 7 files changed, 79 insertions(+), 15 deletions(-)

diff --git a/include/linux/netdevice.h b/include/linux/netdevice.h
index 6c0c38d8884a4..e5dd58fd8bb92 100644
--- a/include/linux/netdevice.h
+++ b/include/linux/netdevice.h
@@ -3705,9 +3705,15 @@ static inline int dev_recursion_level(void)
 	return this_cpu_read(softnet_data.xmit.recursion);
 }
 
+static inline int dev_rthdr_recursion_level(void)
+{
+	return __this_cpu_read(softnet_data.xmit.rthdr_recursion);
+}
+
 static inline bool dev_xmit_recursion(void)
 {
-	return unlikely(__this_cpu_read(softnet_data.xmit.recursion) >
+	return unlikely(__this_cpu_read(softnet_data.xmit.recursion) +
+			__this_cpu_read(softnet_data.xmit.rthdr_recursion) >
 			XMIT_RECURSION_LIMIT);
 }
 
@@ -3720,15 +3726,31 @@ static inline void dev_xmit_recursion_dec(void)
 {
 	__this_cpu_dec(softnet_data.xmit.recursion);
 }
+
+static inline void dev_rthdr_recursion_inc(void)
+{
+	__this_cpu_inc(softnet_data.xmit.rthdr_recursion);
+}
+
+static inline void dev_rthdr_recursion_dec(void)
+{
+	__this_cpu_dec(softnet_data.xmit.rthdr_recursion);
+}
 #else
 static inline int dev_recursion_level(void)
 {
 	return current->net_xmit.recursion;
 }
 
+static inline int dev_rthdr_recursion_level(void)
+{
+	return current->net_xmit.rthdr_recursion;
+}
+
 static inline bool dev_xmit_recursion(void)
 {
-	return unlikely(current->net_xmit.recursion > XMIT_RECURSION_LIMIT);
+	return unlikely(current->net_xmit.recursion +
+			current->net_xmit.rthdr_recursion > XMIT_RECURSION_LIMIT);
 }
 
 static inline void dev_xmit_recursion_inc(void)
@@ -3740,6 +3762,16 @@ static inline void dev_xmit_recursion_dec(void)
 {
 	current->net_xmit.recursion--;
 }
+
+static inline void dev_rthdr_recursion_inc(void)
+{
+	current->net_xmit.rthdr_recursion++;
+}
+
+static inline void dev_rthdr_recursion_dec(void)
+{
+	current->net_xmit.rthdr_recursion--;
+}
 #endif
 
 void __netif_schedule(struct Qdisc *q);
diff --git a/include/linux/netdevice_xmit.h b/include/linux/netdevice_xmit.h
index 286ae5a6101e8..c80147149243b 100644
--- a/include/linux/netdevice_xmit.h
+++ b/include/linux/netdevice_xmit.h
@@ -10,6 +10,7 @@ struct net_device;
 
 struct netdev_xmit {
 	u16 recursion;
+	u8  rthdr_recursion;
 	u8  more;
 #ifdef CONFIG_NET_EGRESS
 	u8  skip_txqueue;
diff --git a/include/net/dropreason-core.h b/include/net/dropreason-core.h
index 903d6a3a0ff19..95e5faad5c41f 100644
--- a/include/net/dropreason-core.h
+++ b/include/net/dropreason-core.h
@@ -608,9 +608,8 @@ enum skb_drop_reason {
 	/** @SKB_DROP_REASON_PSP_OUTPUT: PSP output checks failed */
 	SKB_DROP_REASON_PSP_OUTPUT,
 	/**
-	 * @SKB_DROP_REASON_RECURSION_LIMIT: Dead loop on virtual device, e.g. a
-	 * tunnel whose route to its remote end goes out of the tunnel device
-	 * itself.
+	 * @SKB_DROP_REASON_RECURSION_LIMIT: Recursion limit reached in a
+	 * virtual device or IPv6 routing header receive path.
 	 */
 	SKB_DROP_REASON_RECURSION_LIMIT,
 	/**
diff --git a/include/net/ip6_tunnel.h b/include/net/ip6_tunnel.h
index d1f0a427e9c82..0ac2631e31cdc 100644
--- a/include/net/ip6_tunnel.h
+++ b/include/net/ip6_tunnel.h
@@ -156,11 +156,18 @@ static inline void ip6tunnel_xmit(struct sock *sk, struct sk_buff *skb,
 				  struct net_device *dev, u16 ip6cb_flags)
 {
 	int pkt_len, err;
+	bool rthdr_limit;
 
-	if (unlikely(dev_recursion_level() > IP_TUNNEL_RECURSION_LIMIT)) {
+	rthdr_limit = dev_rthdr_recursion_level() && dev_xmit_recursion();
+	if (unlikely(dev_recursion_level() > IP_TUNNEL_RECURSION_LIMIT ||
+		     rthdr_limit)) {
 		if (dev) {
-			net_crit_ratelimited("Dead loop on virtual device %s, fix it urgently!\n",
-					     dev->name);
+			if (rthdr_limit)
+				net_crit_ratelimited("Recursion limit reached on virtual device %s\n",
+						     dev->name);
+			else
+				net_crit_ratelimited("Dead loop on virtual device %s, fix it urgently!\n",
+						     dev->name);
 			DEV_STATS_INC(dev, tx_errors);
 		}
 		kfree_skb_reason(skb, SKB_DROP_REASON_RECURSION_LIMIT);
diff --git a/net/core/dev.c b/net/core/dev.c
index fc8b79d604ce5..a2a8db78eb219 100644
--- a/net/core/dev.c
+++ b/net/core/dev.c
@@ -5122,8 +5122,12 @@ int __dev_queue_xmit(struct sk_buff *skb, struct net_device *sb_dev)
 	} else {
 		/* Recursion is detected! It is possible unfortunately. */
 recursion_alert:
-		net_crit_ratelimited("Dead loop on virtual device %s (net %llu), fix it urgently!\n",
-				     dev->name, dev_net(dev)->net_cookie);
+		if (dev_rthdr_recursion_level() && dev_xmit_recursion())
+			net_crit_ratelimited("Recursion limit reached on virtual device %s (net %llu)\n",
+					     dev->name, dev_net(dev)->net_cookie);
+		else
+			net_crit_ratelimited("Dead loop on virtual device %s (net %llu), fix it urgently!\n",
+					     dev->name, dev_net(dev)->net_cookie);
 
 		rc = -ENETDOWN;
 	}
diff --git a/net/ipv4/ip_tunnel_core.c b/net/ipv4/ip_tunnel_core.c
index 6c2855adff289..e4f65a9ce0519 100644
--- a/net/ipv4/ip_tunnel_core.c
+++ b/net/ipv4/ip_tunnel_core.c
@@ -57,11 +57,18 @@ void iptunnel_xmit(struct sock *sk, struct rtable *rt, struct sk_buff *skb,
 	struct net_device *dev = skb->dev;
 	struct iphdr *iph;
 	int err;
+	bool rthdr_limit;
 
-	if (unlikely(dev_recursion_level() > IP_TUNNEL_RECURSION_LIMIT)) {
+	rthdr_limit = dev_rthdr_recursion_level() && dev_xmit_recursion();
+	if (unlikely(dev_recursion_level() > IP_TUNNEL_RECURSION_LIMIT ||
+		     rthdr_limit)) {
 		if (dev) {
-			net_crit_ratelimited("Dead loop on virtual device %s (net %llu), fix it urgently!\n",
-					     dev->name, dev_net(dev)->net_cookie);
+			if (rthdr_limit)
+				net_crit_ratelimited("Recursion limit reached on virtual device %s (net %llu)\n",
+						     dev->name, dev_net(dev)->net_cookie);
+			else
+				net_crit_ratelimited("Dead loop on virtual device %s (net %llu), fix it urgently!\n",
+						     dev->name, dev_net(dev)->net_cookie);
 			DEV_STATS_INC(dev, tx_errors);
 		}
 		ip_rt_put(rt);
diff --git a/net/ipv6/exthdrs.c b/net/ipv6/exthdrs.c
index 843f78d2c6c08..b24980011fbbe 100644
--- a/net/ipv6/exthdrs.c
+++ b/net/ipv6/exthdrs.c
@@ -368,6 +368,20 @@ static void seg6_update_csum(struct sk_buff *skb)
 			   (__be32 *)addr);
 }
 
+static void ipv6_rthdr_dst_input(struct sk_buff *skb, struct net *net,
+				 struct inet6_dev *idev)
+{
+	if (dev_xmit_recursion()) {
+		__IP6_INC_STATS(net, idev, IPSTATS_MIB_INDISCARDS);
+		kfree_skb_reason(skb, SKB_DROP_REASON_RECURSION_LIMIT);
+		return;
+	}
+
+	dev_rthdr_recursion_inc();
+	dst_input(skb);
+	dev_rthdr_recursion_dec();
+}
+
 static int ipv6_srh_rcv(struct sk_buff *skb, struct inet6_dev *idev)
 {
 	struct inet6_skb_parm *opt = IP6CB(skb);
@@ -473,7 +487,7 @@ static int ipv6_srh_rcv(struct sk_buff *skb, struct inet6_dev *idev)
 		goto looped_back;
 	}
 
-	dst_input(skb);
+	ipv6_rthdr_dst_input(skb, net, idev);
 
 	return -1;
 }
@@ -639,7 +653,7 @@ static int ipv6_rpl_srh_rcv(struct sk_buff *skb, struct inet6_dev *idev)
 		goto looped_back;
 	}
 
-	dst_input(skb);
+	ipv6_rthdr_dst_input(skb, net, idev);
 
 	return -1;
 }
-- 
2.43.0

