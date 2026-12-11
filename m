MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ipv6-rthdr-bound-v4-1-fe0e0d233aff@certik.com>
X-B4-Tracking: v=1; b=H4sIAFUsHGsC/yWMywrCMBBFf6XM2oE01GD9FXGRx2giMimZtAil/
 26iy3O49+wgVBIJXIcdCm1JUuYG02kAHy0/CVNoDFppM+pxxLRsBkuNoaDLKwekizpro808Twr
 abSn0SJ9f8gZMFe5/Kat7ka891mfOCqErln3sSohDzfmN3cNxfAGphOXdmQAAAA==
X-Change-ID: 20261211-ipv6-rthdr-bound-e80526269940
From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 17:00:05 +0000
Subject: [PATCH net v4] ipv6: bound routing header recursion
To: netdev@vger.kernel.org
Cc: dsahern@kernel.org, idosch@nvidia.com, davem@davemloft.net, 
 edumazet@kernel.org, kuba@kernel.org, pabeni@redhat.com, willemb@google.com, 
 horms@kernel.org, david.lebrun@uclouvain.be, alex.aring@gmail.com, 
 andrea.mayer@uniroma2.it, rostedt@goodmis.org, bigeasy@linutronix.de, 
 clrkwllms@kernel.org, linux-kernel@vger.kernel.org, 
 linux-rt-devel@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797008470; l=5173;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=XhWKApLeuofyIJLRm4aiHRbUCYDgB6ZP/2+zXSSsc4I=;
 b=MSKpLrkIdpDpjTHxZSL2Rafo7eHPrgCi2b3hgaI/eY3GYjj+WwCW3/qmYGabY3qelGsTtStf3
 1spYHqeGh84Ak7o7sFhOP31sOgq4eqZqS+yX26jZb/TpkOHYiI8On/O
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SRH and RPL receivers call dst_input() after looking up each next
segment. RTM_NEWROUTE RTN_ANYCAST and SIOCADDRT RTN_LOCAL or RTN_ANYCAST
routes can select ip6_input() without setting RTF_LOCAL or RTF_ANYCAST,
leaving a non-loopback, non-VRF dst device. Proxy NDP can also re-enter
ip6_input() from ip6_forward() before decrementing Hop Limit. A
127-segment routing header can overflow the kernel stack on these paths,
including when CONFIG_NET_VRF is disabled.

Seg6local End routes enter lwtunnel_input(), which already uses
dev_xmit_recursion() to bound nesting. Alternating End and VRF-local
segments followed by VRF-local segments can stack a separate routing
header counter on top of that limit.

Bound every non-loopback dst_input() handoff from the SRH and RPL
receivers with the existing dev_xmit_recursion() budget. It is per-CPU
in normal softirq processing and per-task on PREEMPT_RT. Keep
dst_input() so LOCAL_IN still sees each processed segment. Account for
limit drops as input discards and report RECURSION_LIMIT.

A reproducer is available on request.

Fixes: 1ababeba4a21 ("ipv6: implement dataplane support for rthdr type 4 (Segment Routing Header)")
Fixes: 8610c7c6e3bd ("net: ipv6: add support for rpl sr exthdr")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v4:
- Cover non-loopback SRH/RPL route and proxy re-entry, as found by the
  Sashiko automated review of v2 and confirmed against v3.
- Share dev_xmit_recursion() with seg6local input and remove the task_struct
  field, as the Sashiko automated review suggested.
- v3: https://lore.kernel.org/r/20261210-ipv6-rthdr-vrf-v3-1-25e3545c9894@certik.com

Changes in v3:
- Read dst->input with READ_ONCE(), as noted by the AI reviewer.
- Correct peer reachability to require the matching sysctl on all and
  the VRF master, as noted by the AI reviewer.
- v2: https://lore.kernel.org/r/20261209-ipv6-srh-vrf-v2b-v2-1-c3d7de0a71a5@certik.com

Changes in v2:
- Keep dst_input() for VRF-local segments, preserving the per-segment
  LOCAL_IN DROP and NFQUEUE behavior Andrea Mayer reported.
- Bound nested VRF-local re-entry with a per-task depth, so preemption
  cannot charge one task for another task's packet.
- Use a limit of four under CONFIG_KASAN and eight otherwise, following
  the transmit recursion limit's KASAN stack-budget precedent.
- Remove v1's CHECKSUM_COMPLETE change: this patch does not decrement
  Hop Limit on the VRF-local path.
- v1: https://lore.kernel.org/r/20261205-ipv6-srh-vrf2-v1-1-422e7756101c@certik.com

Andrea's RPL checksum series is now in net. It moves the RPL
segments_left update to the decompressed header and updates skb->csum
in the IFF_LOOPBACK Hop Limit block; its second patch unclones the skb
before editing it. This patch retains those changes and replaces only
the non-loopback dst_input(skb) call after that block. No RPL checksum
hunk is dropped. Net-next commit 47f89dfc930b updates the SRH
IFF_LOOPBACK Hop Limit checksum; this patch leaves that block untouched.

Tested: W=1 normal and PREEMPT_RT bzImage builds completed without
warnings. KVM base and v3 guests panicked on all eight 127-segment
non-VRF route/proxy SRH/RPL cases; v4 normal and PREEMPT_RT guests
survived them with RECURSION_LIMIT drops. Base panicked on the mixed
seg6local/VRF-local chain, while v3 and v4 survived with drops.
With CONFIG_NET_VRF=n, base and v3 panicked on 127-segment netlink
anycast SRH and RPL; v4 survived both with RECURSION_LIMIT drops.
Plain SRH and seg6local End forwarding delivered packets on both v4
configs. Earlier local/veth SRH, RPL, LOCAL_IN DROP and NFQUEUE
probes passed on v4. Final v4 guest logs have no KASAN, BUG or WARNING.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis, the review
and the patch before signing off.

 net/ipv6/exthdrs.c | 18 ++++++++++++++++--
 1 file changed, 16 insertions(+), 2 deletions(-)

diff --git a/net/ipv6/exthdrs.c b/net/ipv6/exthdrs.c
index 843f78d2c6..2c3516f9a1 100644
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

