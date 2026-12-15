MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-ipv6-rthdr-bound-v5-1-aeec68f8d318@certik.com>
X-B4-Tracking: v=1; b=H4sIAOKtIWsC/yWMSwrDMAwFrxK0riB2SBa9SunCH7V2KXKQnFAIu
 XvtdjnDe3OAkmRSuA4HCO1Zc+EG82WAkBw/CXNsDHa0i7FmxrzuC0pNUdCXjSMGctMUDAU3Gmi
 3VeiRP7/kDZgq3P9SN/+iUHusz7xTQi+OQ+pKiWMt5Y3dw3l+AShXuN6ZAAAA
X-Change-ID: 20261215-ipv6-rthdr-bound-cea33c1eca01
From: Dickson Wu <dickson.wu@certik.com>
Date: Tue, 15 Dec 2026 21:19:47 +0000
Subject: [PATCH net v5] ipv6: bound routing header recursion
To: netdev@vger.kernel.org
Cc: dsahern@kernel.org, idosch@nvidia.com, davem@davemloft.net, 
 edumazet@kernel.org, kuba@kernel.org, pabeni@redhat.com, willemb@google.com, 
 horms@kernel.org, david.lebrun@uclouvain.be, alex.aring@gmail.com, 
 andrea.mayer@uniroma2.it, rostedt@goodmis.org, bigeasy@linutronix.de, 
 clrkwllms@kernel.org, linux-kernel@vger.kernel.org, 
 linux-rt-devel@lists.linux.dev, mingo@redhat.com, peterz@infradead.org, 
 juri.lelli@redhat.com, vincent.guittot@linaro.org, dietmar.eggemann@arm.com, 
 bsegall@google.com, mgorman@suse.de, vschneid@redhat.com, 
 kprateek.nayak@amd.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797369314; l=6014;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=I5OwlwphdKLkHixI8fLd1TW/tBkEFLaZPkyvbmEkzJ4=;
 b=Ga+GSMYck7RLsEsGXr6yrFZ8hZoXlfmqNfQSUO64t42Xgde1YlfnV7RHLZeWDO+hcU97X/hny
 Hj15rQ5TTHLD+XJhbeBbJanKAZVOwK9Ircxst2Z12Oj7ZwfxhscnKYu
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SRH and RPL receivers call dst_input() after looking up each next
segment. A non-loopback route can select ip6_input() and re-enter the
receiver without consuming Hop Limit. A long routing header can then
overflow the kernel stack, with or without a VRF.

Bound synchronous non-loopback routing-header handoffs with a task-local
receive depth. The existing lwtunnel input path uses the transmit
recursion depth to bound its own re-entry. Check the sum of both depths
in both paths before the next handoff, so their nesting cannot exceed
XMIT_RECURSION_LIMIT + 1 in either order. Do not increment transmit
recursion for routing-header handoffs, preserving its egress budget and
socket output decisions.

Keep dst_input() so LOCAL_IN sees each processed segment. Count
routing-header limit drops as input discards and describe their
recursion drop reason accurately. The combined bound permits at most
nine active handoffs normally or five with KASAN.

Fixes: 1ababeba4a21 ("ipv6: implement dataplane support for rthdr type 4 (Segment Routing Header)")
Fixes: 8610c7c6e3bd ("net: ipv6: add support for rpl sr exthdr")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v5:
- Keep routing-header receive depth task-local instead of raising transmit
  recursion, addressing the Sashiko review of v4 on the egress budget and
  socket output behavior.
- Check the combined depth in lwtunnel_input() too, covering the reverse
  nesting order raised in the Sashiko review of v3.
- Widen the recursion drop reason description as the v4 review requested.
- v4: https://lore.kernel.org/r/20261211-ipv6-rthdr-bound-v4-1-fe0e0d233aff@certik.com

Tested: W=1 normal images and touched objects on base and v5, and W=1
PREEMPT_RT and KASAN touched objects on v5, at net tip d473c03dba77.
Touched objects had no warnings; the two normal images shared the same
unrelated kernel-doc warnings. KVM base guests reached all 17 SIDs in
both mixed receive orders; v5 stopped after nine admitted handoffs.
Base deep SRH/RPL guests panicked, while v5 survived those paths and
counted the no-VRF anycast limit drops. Seven-segment SRH tunnel UDP
reached the receiver on base and v5 with zero new transmit errors.
Twelve SRv6 selftests had identical exit statuses on both images.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis, the review
and the patch before signing off.

 include/linux/sched.h         |  1 +
 include/net/dropreason-core.h |  5 ++---
 net/core/lwtunnel.c           |  4 +++-
 net/ipv6/exthdrs.c            | 22 ++++++++++++++++++++--
 4 files changed, 26 insertions(+), 6 deletions(-)

diff --git a/include/linux/sched.h b/include/linux/sched.h
index adde12445b41d..ba1025255c42d 100644
--- a/include/linux/sched.h
+++ b/include/linux/sched.h
@@ -1073,6 +1073,7 @@ struct task_struct {
 	unsigned                        in_thrashing:1;
 #endif
 	unsigned			in_nf_duplicate:1;
+	unsigned			ipv6_rthdr_recursion:4;
 #ifdef CONFIG_PREEMPT_RT
 	struct netdev_xmit		net_xmit;
 #endif
diff --git a/include/net/dropreason-core.h b/include/net/dropreason-core.h
index 903d6a3a0ff19..ddce6d6539f26 100644
--- a/include/net/dropreason-core.h
+++ b/include/net/dropreason-core.h
@@ -608,9 +608,8 @@ enum skb_drop_reason {
 	/** @SKB_DROP_REASON_PSP_OUTPUT: PSP output checks failed */
 	SKB_DROP_REASON_PSP_OUTPUT,
 	/**
-	 * @SKB_DROP_REASON_RECURSION_LIMIT: Dead loop on virtual device, e.g. a
-	 * tunnel whose route to its remote end goes out of the tunnel device
-	 * itself.
+	 * @SKB_DROP_REASON_RECURSION_LIMIT: Packet processing reached a
+	 * recursion or header nesting limit.
 	 */
 	SKB_DROP_REASON_RECURSION_LIMIT,
 	/**
diff --git a/net/core/lwtunnel.c b/net/core/lwtunnel.c
index 8223c44f10c8b..72136e1dfb856 100644
--- a/net/core/lwtunnel.c
+++ b/net/core/lwtunnel.c
@@ -13,6 +13,7 @@
 #include <linux/uaccess.h>
 #include <linux/skbuff.h>
 #include <linux/netdevice.h>
+#include <linux/sched.h>
 #include <linux/lwtunnel.h>
 #include <linux/in.h>
 #include <linux/init.h>
@@ -438,7 +439,8 @@ int lwtunnel_input(struct sk_buff *skb)
 
 	DEBUG_NET_WARN_ON_ONCE(!in_softirq());
 
-	if (dev_xmit_recursion()) {
+	if (unlikely(current->ipv6_rthdr_recursion + dev_recursion_level() >
+		     XMIT_RECURSION_LIMIT)) {
 		net_crit_ratelimited("%s(): recursion limit reached on datapath\n",
 				     __func__);
 		ret = -ENETDOWN;
diff --git a/net/ipv6/exthdrs.c b/net/ipv6/exthdrs.c
index 843f78d2c6c08..fcaa9b5a5844e 100644
--- a/net/ipv6/exthdrs.c
+++ b/net/ipv6/exthdrs.c
@@ -27,6 +27,7 @@
 #include <linux/icmpv6.h>
 #include <linux/slab.h>
 #include <linux/export.h>
+#include <linux/sched.h>
 
 #include <net/dst.h>
 #include <net/sock.h>
@@ -368,6 +369,23 @@ static void seg6_update_csum(struct sk_buff *skb)
 			   (__be32 *)addr);
 }
 
+#define IPV6_RTHDR_RECURSION_LIMIT (XMIT_RECURSION_LIMIT + 1)
+
+static void ipv6_rthdr_dst_input(struct sk_buff *skb, struct net *net,
+				 struct inet6_dev *idev)
+{
+	if (unlikely(current->ipv6_rthdr_recursion + dev_recursion_level() >=
+		     IPV6_RTHDR_RECURSION_LIMIT)) {
+		__IP6_INC_STATS(net, idev, IPSTATS_MIB_INDISCARDS);
+		kfree_skb_reason(skb, SKB_DROP_REASON_RECURSION_LIMIT);
+		return;
+	}
+
+	current->ipv6_rthdr_recursion++;
+	dst_input(skb);
+	current->ipv6_rthdr_recursion--;
+}
+
 static int ipv6_srh_rcv(struct sk_buff *skb, struct inet6_dev *idev)
 {
 	struct inet6_skb_parm *opt = IP6CB(skb);
@@ -473,7 +491,7 @@ static int ipv6_srh_rcv(struct sk_buff *skb, struct inet6_dev *idev)
 		goto looped_back;
 	}
 
-	dst_input(skb);
+	ipv6_rthdr_dst_input(skb, net, idev);
 
 	return -1;
 }
@@ -639,7 +657,7 @@ static int ipv6_rpl_srh_rcv(struct sk_buff *skb, struct inet6_dev *idev)
 		goto looped_back;
 	}
 
-	dst_input(skb);
+	ipv6_rthdr_dst_input(skb, net, idev);
 
 	return -1;
 }
-- 
2.43.0

