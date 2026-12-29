From: James Sawyer <james@jamessawyer.co.uk>
Date: Tue, 29 Dec 2026 14:43:53 +0000
Subject: [PATCH net v2 1/3] gre: fix the checksum of partially segmented
 UDP packets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-gre-gro-csum-v2-1-5ce71096ac65@jamessawyer.co.uk>
References: <20261229-gre-gro-csum-v2-0-5ce71096ac65@jamessawyer.co.uk>
In-Reply-To: <20261229-gre-gro-csum-v2-0-5ce71096ac65@jamessawyer.co.uk>
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, 
 Alice Mikityanska <alice.kernel@fastmail.im>
Cc: Alexander Duyck <alexanderduyck@fb.com>, 
 Brad Fitzpatrick <bradfitz@tailscale.com>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, Sashiko <sashiko-bot@kernel.org>, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798555435; l=1891;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=Dp1a863IRqgay99lNq80kRx9ezJjLGdh/uABl0gUf7o=;
 b=jwKc/okTYTJgPOZY5gQnrPIsMwmHXXDLJzH7teWTsHHPxwQpPv7hGEvrKXIHTIur6QplT6fMI
 QcpaPeqLL7KDDYh2oi1EZUTQm0Gi4p0EQiT4CQXzer6gKPWJpsN3B7t
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With NETIF_F_GSO_PARTIAL, gre_gso_segment() adjusts the GRE checksum
seed, because the partial checksum of the inner packet is normally based
on the actual size and the headers need the MSS size.

Since commit 5f17ae0f595a ("udp: gso: Fix handling checksum in
__udp_gso_segment") the inner UDP checksum is already based on the MSS
size. The adjustment is then applied on top of it, and the segments that
the device sends have a wrong GRE checksum.

Skip the adjustment for SKB_GSO_UDP_L4.

I have no NIC with this feature. I tested with a dummy device that
advertises the same GSO features as ice, and checked the GRE checksum of
the first segment that the hardware would send. A UDP_SEGMENT send over
a GRE tunnel with csum had a wrong checksum before and has a correct one
now. TCP is correct in both cases.

The fix was written and tested with AI assistance (Claude).

Fixes: 5f17ae0f595a ("udp: gso: Fix handling checksum in __udp_gso_segment")
Cc: stable@vger.kernel.org
Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/netdev/179849878938.2435140.8491465395640622703@kernel.org/
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 net/ipv4/gre_offload.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/net/ipv4/gre_offload.c b/net/ipv4/gre_offload.c
index c8129782d39d..ef8c49145d80 100644
--- a/net/ipv4/gre_offload.c
+++ b/net/ipv4/gre_offload.c
@@ -101,6 +101,11 @@ static struct sk_buff *gre_gso_segment(struct sk_buff *skb,
 			partial_adj = skb->len + skb_headroom(skb) -
 				      SKB_GSO_CB(skb)->data_offset -
 				      skb_shinfo(skb)->gso_size;
+
+			/* __udp_gso_segment() already uses the MSS size */
+			if (skb_shinfo(skb)->gso_type & SKB_GSO_UDP_L4)
+				partial_adj = 0;
+
 			*pcsum = ~csum_fold((__force __wsum)htonl(partial_adj));
 		} else {
 			*pcsum = 0;

-- 
2.98.0

