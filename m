From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 01 Jan 2027 10:24:31 +0000
Subject: [PATCH net] net: fix drop of forwarded IPv6 TCP GSO packets with
 extension headers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-gso-exthdr-v1-1-0ad6aeec0ce8@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQqDMBQFryJv3UBiCrW9SulC41O/i1jyowji3
 Zu2yxmYOaBMQsWjOpC4icoSC7hLhTC1caSRvjBqW9+ss86MuhjueeqTGZpr6Dy98/aOErwTB9l
 /syciM15/qWs3M+TvBuf5AfgP2KNzAAAA
X-Change-ID: 20270101-gso-exthdr-f84cb3e31309
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Joe Damato <joe@dama.to>
Cc: netdev@vger.kernel.org, stable@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798799076; l=3997;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=zJY63SLXhkGtEwm6YnbVAmOx/flDHcyv/wP07f/YLcE=;
 b=QuaAPhlHyM6njrsTxjdZ4iV2RP1gRZftbJ6Cvzpf3aC9k0YP5TL49Uokq7nPnu1/c/q8xmQ0U
 xlVIitOVpvqDaKWUUjK/Xer2XL14BDJotLZkXsi+Fel+1OpFNm0xmqS
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When GRO merges IPv6 TCP packets that have extension headers, and the
result is forwarded, qdisc_pkt_len_segs_init() can drop it with
SKB_DROP_REASON_SKB_BAD_GSO.

It expects the transport header to point to the TCP header. But
ip6_rcv_core() sets it to what follows the IPv6 header, which is the first
extension header. br_nf_pre_routing_ipv6() does the same for
bridged packets. The TCP header length is then read from byte 12 of the
extension header, and if that gives less than 20 bytes, the packet is
dropped. Packets that GRO didn't merge are not affected.

Before the commit below, a wrong length only made the estimated packet
length less precise.

Set the transport header to the TCP header before using it. Do the same for
the inner transport header, because a tunnel copies the wrong one when a
forwarded packet is encapsulated.

With destination options or a segment routing header, no data of the merged
packets arrives when they are routed, bridged with br_netfilter, or routed
into a Geneve tunnel. With this patch, all of it arrives.

Found while testing another GRO patch. An AI assistant (Claude) was used
for the analysis, the patch, the tests and this description.

Fixes: 7fb4c1967011 ("net: pull headers in qdisc_pkt_len_segs_init()")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Tested on net (a3aa9c4fb370) on arm64 with KASAN and crafted packets over
veth and tap, with and without TSO on the output device, and with normal and
fraglist GRO. Not tested on real NICs.

I put the fix here because it covers routing, bridging and tunnels at once.
The alternative is to restore the transport header in ip6_forward() and in
br_netfilter. That would also help skb_gso_validate_network_len(), which
from reading the code leaves out the extension headers for the same reason
when it checks the MTU. I can do it that way if you prefer.
---
 net/core/dev.c | 38 ++++++++++++++++++++++++++++++++++++++
 1 file changed, 38 insertions(+)

diff --git a/net/core/dev.c b/net/core/dev.c
index 307c78b6cd80d..c013c6b516e2f 100644
--- a/net/core/dev.c
+++ b/net/core/dev.c
@@ -4316,6 +4316,41 @@ struct sk_buff *validate_xmit_skb_list(struct sk_buff *skb, struct net_device *d
 }
 EXPORT_SYMBOL_GPL(validate_xmit_skb_list);
 
+/* ip6_rcv() and br_netfilter leave the transport header at the first
+ * IPv6 extension header. Move it to the TCP header.
+ */
+static void skb_gso_fix_tcpv6_header(struct sk_buff *skb)
+{
+	const struct ipv6hdr *ip6h;
+	struct ipv6hdr _ip6h;
+	__be16 frag_off;
+	u8 nexthdr;
+	int offset;
+
+	if (!skb->encapsulation)
+		offset = skb_network_offset(skb);
+	else if (skb_inner_network_header_was_set(skb))
+		offset = skb_inner_network_offset(skb);
+	else
+		return;
+
+	ip6h = skb_header_pointer(skb, offset, sizeof(_ip6h), &_ip6h);
+	if (!ip6h || ip6h->version != 6 || likely(ip6h->nexthdr == IPPROTO_TCP))
+		return;
+
+	nexthdr = ip6h->nexthdr;
+	offset = ipv6_skip_exthdr(skb, offset + sizeof(*ip6h), &nexthdr,
+				  &frag_off);
+	if (offset < 0 || nexthdr != IPPROTO_TCP ||
+	    skb_headroom(skb) + offset > U16_MAX)
+		return;
+
+	if (!skb->encapsulation)
+		skb_set_transport_header(skb, offset);
+	else
+		skb_set_inner_transport_header(skb, offset);
+}
+
 static enum skb_drop_reason qdisc_pkt_len_segs_init(struct sk_buff *skb)
 {
 	struct skb_shared_info *shinfo = skb_shinfo(skb);
@@ -4330,6 +4365,9 @@ static enum skb_drop_reason qdisc_pkt_len_segs_init(struct sk_buff *skb)
 
 	qdisc_skb_cb(skb)->pkt_segs = gso_segs = shinfo->gso_segs;
 
+	if (shinfo->gso_type & SKB_GSO_TCPV6)
+		skb_gso_fix_tcpv6_header(skb);
+
 	/* To get more precise estimation of bytes sent on wire,
 	 * we add to pkt_len the headers size of all segments
 	 */

---
base-commit: a3aa9c4fb37098bc972a552399045aedb911300c
change-id: 20270101-gso-exthdr-f84cb3e31309

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

