From: James Sawyer <james@jamessawyer.co.uk>
Date: Mon, 14 Dec 2026 10:11:03 +0000
Subject: [PATCH net-next v4] ip_tunnel: handle a tunnel MTU below
 IPV6_MIN_MTU like sit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-ip-tunnel-ipv6-min-mtu-df-v4-1-14f3ebe7c45d@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43OwW7CMAwG4FdBOc8oTtq02WnvMe0QWgcCa4qSN
 IBQ353QXTgMxM2W/X/2lUUKjiL7XF1ZoOyiG31pqo8V63bGbwlcX3omuFAouAR3hDR5T7+lygo
 G52FIE/QWmrrVyliNupGs5I+BrDsv9jfzlMDTObGfv0mcNnvq0p2+7+5cTGO4LG9kXBJvXMwIC
 GSrTYW1RjT1194MFKM5XSisu3E9HZZ7WTyK+pUoilgL3gsphKna5pkoH0Tkr0RZxFbZVhH10nD
 +nzjP8w2CaCAligEAAA==
X-Change-ID: 20261203-ip-tunnel-ipv6-min-mtu-df-75896af91973
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Willem de Bruijn <willemb@google.com>, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797243070; l=6643;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=Bcjof4+qc7v8hxMt4UYxPX9rG5CVBCSldQZkQVQXjAA=;
 b=lhH+3TD4k+yVu7hzxID3dkEtVMBlnPGZfRbPhjsQGG9Vxso1MsWRTqQgsO8LabUz9raCud7bK
 NX+4qH9K0HCC9GFLKmhkbv+HbZLEVtme92siBQU5lACDWF9ASnrjOQN
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the path MTU to the tunnel peer leaves less than IPV6_MIN_MTU for
an IPv6 payload, tnl_update_pmtu() computes an MTU that IPv6 cannot use.
__ip6_rt_update_pmtu() ignores it, the rt6 metric update and the Packet
Too Big are both skipped because they require mtu >= IPV6_MIN_MTU, and
the outer DF stays set, so ip_fragment() drops the encapsulated packet.
IPv6 over GRE then silently blackholes every packet larger than the
remaining MTU and the sender gets no signal at all.

The underlay path MTU can be lowered to such a value by an ICMP
fragmentation-needed message for the tunnel's outer packet. With plain
GRE (24 bytes of overhead) any value from 552 to 1303 triggers it; values
below 552 are stored locked and iptunnel_xmit() already clears DF then.

sit handles this case in ipip6_tunnel_xmit() by raising the MTU to
IPV6_MIN_MTU and clearing DF. Do the same in tnl_update_pmtu() for IPv6
payloads, before the MTU is used, so the existing paths behave as in
sit: the inner route PMTU becomes 1280, a packet larger than that gets
a Packet Too Big (1280), and a packet of 1280 bytes or less is sent with
the outer packet fragmented. tnl_update_pmtu() now takes df by
reference.

Collect-md tunnels are left unchanged: there df is set only when the
tunnel key carries IP_TUNNEL_DONT_FRAGMENT_BIT, which is an explicit
request for DF that geneve also honours, so it is not overridden.

This issue was found and the fix written with AI assistance.

Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Changes in v4:
- Leave locked underlay PMTUs alone (Sashiko on v2). For a locked route
  MTU iptunnel_xmit() already clears DF, so before this patch IPv6
  payloads up to the device MTU went out with the outer packet
  fragmented; v3 turned that into a PTB of 1280 and a 1280 metric on the
  per-cpu route. Measured, locked 552, 1400-byte UDP over GRE: v3
  EMSGSIZE + PTB 1280, v4 delivered 3/3 with no PTB, as unpatched. The
  unlocked case still gets PTB 1280 as in v3.
- Ido, I dropped your Reviewed-by because of the code change.
- Link to v3: https://patch.msgid.link/20261210-ip-tunnel-ipv6-min-mtu-df-v3-1-86f86eed3a00@jamessawyer.co.uk

Changes in v3:
- Add the missing Signed-off-by (Ido Schimmel). No code change.
- The rt6 metric write noted in v2 will be removed in a follow-up
  once this is applied, as Ido suggested.
- Link to v2: https://patch.msgid.link/20261209-ip-tunnel-ipv6-min-mtu-df-v2-1-520d2322a487@jamessawyer.co.uk

ip_tunnel: handle a tunnel MTU below IPV6_MIN_MTU like sit

Notes for reviewers (not for the commit):
- Found and fixed with AI assistance. Measured by me in a lab; a
  reproducer is available privately on request.
- Tested on x86_64 net-next 984c1923938c (QEMU/KVM), IPv6 over GRE,
  underlay PMTU lowered to 1000 by an ICMP fragmentation-needed. Without
  the patch, UDP datagrams with 1232 bytes of payload (a 1280-byte IPv6
  packet) and 1400 bytes of payload are dropped with no ICMPv6 to the
  sender. With it, the 1280-byte packets are delivered and the larger
  ones get a Packet Too Big (1280). W=1 build of ip_tunnel.o is clean.
- Not changed by this patch: the rt6 metric update in tnl_update_pmtu()
  writes RTAX_MTU on the forwarding route's per-cpu copy, so it does
  not expire and "ip -6 route flush cache" does not remove it; only a
  fib6 change does. This already happens today for any tunnel MTU from
  1280 up (an underlay PMTU of 1330 leaves 1306 on that CPU in both the
  patched and unpatched kernel). With this patch a value of 1280 can
  also be stored there.

Changes in v2:
- Target net-next and drop the Fixes: tag; it is not a regression
  (Ido Schimmel).
- Drop the code comment (Ido Schimmel).
- Raise the MTU to IPV6_MIN_MTU as well as clearing DF, before the MTU is
  used, so the inner route PMTU, the rt6 metric update and the Packet Too
  Big run as they do in sit: packets larger than 1280 get PTB(1280) and
  only packets of 1280 bytes or less are fragmented. v1 cleared DF only,
  which left the MTU below 1280 so none of those paths ran and inner
  packets from 1281 bytes up were fragmented silently (Sashiko).
- Leave collect_md tunnels unchanged, so an explicit
  IP_TUNNEL_DONT_FRAGMENT_BIT keeps DF, as geneve does (Sashiko).
- Link to v1: https://lore.kernel.org/r/20261203-ip-tunnel-ipv6-min-mtu-df-v1-1-ef4b415911a5@jamessawyer.co.uk
---
 net/ipv4/ip_tunnel.c | 13 +++++++++----
 1 file changed, 9 insertions(+), 4 deletions(-)

diff --git a/net/ipv4/ip_tunnel.c b/net/ipv4/ip_tunnel.c
index c73a53df07dc..4f0aafac6a80 100644
--- a/net/ipv4/ip_tunnel.c
+++ b/net/ipv4/ip_tunnel.c
@@ -525,7 +525,7 @@ int ip_tunnel_encap_setup(struct ip_tunnel *t,
 EXPORT_SYMBOL_GPL(ip_tunnel_encap_setup);
 
 static int tnl_update_pmtu(struct net_device *dev, struct sk_buff *skb,
-			    struct rtable *rt, __be16 df,
+			    struct rtable *rt, __be16 *df,
 			    const struct iphdr *inner_iph,
 			    int tunnel_hlen, __be32 dst, bool md)
 {
@@ -537,9 +537,14 @@ static int tnl_update_pmtu(struct net_device *dev, struct sk_buff *skb,
 	pkt_size = skb->len - tunnel_hlen;
 	pkt_size -= dev->type == ARPHRD_ETHER ? dev->hard_header_len : 0;
 
-	if (df) {
+	if (*df) {
 		mtu = dst_mtu(&rt->dst) - (sizeof(struct iphdr) + tunnel_hlen);
 		mtu -= dev->type == ARPHRD_ETHER ? dev->hard_header_len : 0;
+		if (!md && skb->protocol == htons(ETH_P_IPV6) &&
+		    mtu < IPV6_MIN_MTU && !ip_mtu_locked(&rt->dst)) {
+			mtu = IPV6_MIN_MTU;
+			*df = 0;
+		}
 	} else {
 		mtu = skb_valid_dst(skb) ? dst_mtu(skb_dst(skb)) : dev->mtu;
 	}
@@ -650,7 +655,7 @@ void ip_md_tunnel_xmit(struct sk_buff *skb, struct net_device *dev,
 
 	if (test_bit(IP_TUNNEL_DONT_FRAGMENT_BIT, key->tun_flags))
 		df = htons(IP_DF);
-	if (tnl_update_pmtu(dev, skb, rt, df, inner_iph, tunnel_hlen,
+	if (tnl_update_pmtu(dev, skb, rt, &df, inner_iph, tunnel_hlen,
 			    key->u.ipv4.dst, true)) {
 		ip_rt_put(rt);
 		reason = SKB_DROP_REASON_PKT_TOO_BIG;
@@ -838,7 +843,7 @@ void ip_tunnel_xmit(struct sk_buff *skb, struct net_device *dev,
 	if (payload_protocol == htons(ETH_P_IP) && !tunnel->ignore_df)
 		df |= (inner_iph->frag_off & htons(IP_DF));
 
-	if (tnl_update_pmtu(dev, skb, rt, df, inner_iph, 0, 0, false)) {
+	if (tnl_update_pmtu(dev, skb, rt, &df, inner_iph, 0, 0, false)) {
 		ip_rt_put(rt);
 		reason = SKB_DROP_REASON_PKT_TOO_BIG;
 		goto tx_error;

---
base-commit: 984c1923938c745ae5f286c48af047a589ffcaa1
change-id: 20261203-ip-tunnel-ipv6-min-mtu-df-75896af91973

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

