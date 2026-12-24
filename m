MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ipv6-rthdr-bound-v7-v7-1-c79b075e5a85@certik.com>
X-B4-Tracking: v=1; b=H4sIAKmNLWsC/yWMSwoCMRAFrzL02gZtdQJeRVzk0zER6QxJJgjD3
 N1El1W8VxsUzpEL3KYNMrdYYpIO6jCBDVqejNF1BjrSfCK6YFzajLkGl9GkVRw2hVftSZF3xtk
 z9OeS2cfPr3oH4QqPvyyrebGtozdmRhdGk7XYMFRhcTWlNw4P+/4FNTaxmJwAAAA=
X-Change-ID: 20261224-ipv6-rthdr-bound-v7-5af272fdbdc3
From: Dickson Wu <dickson.wu@certik.com>
Date: Thu, 24 Dec 2026 21:28:27 +0000
Subject: [PATCH net v7] ipv6: bound routing header recursion
To: netdev@vger.kernel.org
Cc: dsahern@kernel.org, idosch@nvidia.com, davem@davemloft.net, 
 edumazet@kernel.org, kuba@kernel.org, pabeni@redhat.com, willemb@google.com, 
 horms@kernel.org, andrew+netdev@lunn.ch, david.lebrun@uclouvain.be, 
 alex.aring@gmail.com, andrea.mayer@uniroma2.it, rostedt@goodmis.org, 
 bigeasy@linutronix.de, clrkwllms@kernel.org, linux-rt-devel@lists.linux.dev, 
 sdf.kernel@gmail.com, kuniyu@google.com, wang.zhan@smartx.com, 
 mkarsten@uwaterloo.ca
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798147497; l=2847;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=pyuKZ7b/urVCQ61w29QpHfL/ZHnk8hWQm5E0t7FiFSo=;
 b=2tlaIEsSIQcbxFBR40ed2XkpgelEpNtb6UFYTqiv0zOafIv55R1kOh69Hu6TT2L7645LYi5p6
 3zetqFdAVzCA/U0S5+iHWyQbf3ysK6r+SRxZyfTPhfbAP+Vsd26lQ/l
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SRH and RPL receivers call dst_input() after looking up each next
segment. A non-loopback local route can re-enter ip6_input() without
consuming Hop Limit, so a long routing header can exhaust the kernel
stack.

Bound these non-loopback handoffs with dev_xmit_recursion(), as
lwtunnel_input() already does. At the limit, count an input discard and
drop the packet with RECURSION_LIMIT.

This bug was found and fixed with AI coding tools (OpenAI Codex agents,
with review by Claude).

Fixes: 1ababeba4a21 ("ipv6: implement dataplane support for rthdr type 4 (Segment Routing Header)")
Fixes: 8610c7c6e3bd ("net: ipv6: add support for rpl sr exthdr")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v7:
- Return to the v4 approach using dev_xmit_recursion() (Ido).
- Shorter commit message, testing notes moved here (Ido).
- Rebased on current net.
- v6: https://lore.kernel.org/r/20261217-ipv6-rthdr-bound-v6-1-e5e891496975@certik.com
- v4: https://lore.kernel.org/r/20261211-ipv6-rthdr-bound-v4-1-fe0e0d233aff@certik.com

Tested on net at 4fce10a18a46 in x86_64 KVM guests:
- Without the patch, a 127-segment SRH or RPL header on an anycast
  route hits the stack guard page. With it, the packet is dropped,
  InDiscards goes up by one and the guest stays up.
- SRH with local segments forwarded into an ip6tnl device, without
  KASAN: 3, 4 and 5 segments are delivered as before. 6 and 7 are now
  dropped at the tunnel, because its recursion limit reads the same
  depth.
- W=1 build of net/ipv6/exthdrs.o (normal and PREEMPT_RT), no warnings.

 net/ipv6/exthdrs.c | 18 ++++++++++++++++--
 1 file changed, 16 insertions(+), 2 deletions(-)

diff --git a/net/ipv6/exthdrs.c b/net/ipv6/exthdrs.c
index 9e88a0e942f7..9cddc252b583 100644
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
+	dev_xmit_recursion_inc();
+	dst_input(skb);
+	dev_xmit_recursion_dec();
+}
+
 static int ipv6_srh_rcv(struct sk_buff *skb, struct inet6_dev *idev)
 {
 	struct inet6_skb_parm *opt = IP6CB(skb);
@@ -481,7 +495,7 @@ static int ipv6_srh_rcv(struct sk_buff *skb, struct inet6_dev *idev)
 		goto looped_back;
 	}
 
-	dst_input(skb);
+	ipv6_rthdr_dst_input(skb, net, idev);
 
 	return -1;
 }
@@ -647,7 +661,7 @@ static int ipv6_rpl_srh_rcv(struct sk_buff *skb, struct inet6_dev *idev)
 		goto looped_back;
 	}
 
-	dst_input(skb);
+	ipv6_rthdr_dst_input(skb, net, idev);
 
 	return -1;
 }
-- 
2.43.0

