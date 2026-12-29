From: James Sawyer <james@jamessawyer.co.uk>
Date: Tue, 29 Dec 2026 14:43:54 +0000
Subject: [PATCH net v2 2/3] gre: set SKB_GSO_GRE_CSUM when completing GRO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-gre-gro-csum-v2-2-5ce71096ac65@jamessawyer.co.uk>
References: <20261229-gre-gro-csum-v2-0-5ce71096ac65@jamessawyer.co.uk>
In-Reply-To: <20261229-gre-gro-csum-v2-0-5ce71096ac65@jamessawyer.co.uk>
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, 
 Alice Mikityanska <alice.kernel@fastmail.im>
Cc: Alexander Duyck <alexanderduyck@fb.com>, 
 Brad Fitzpatrick <bradfitz@tailscale.com>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798555435; l=2338;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=8G41dUtWFK2UOMhf2byqkdVJl3F0Xp5up0rnIu+6Q0k=;
 b=kZtG4odwBURIEqRMKSl6YgRCnn3WlURoDr9f7kcyoeiuxHyXSUddHk/ANUMwqOzdKEoCCsCdq
 bbKIwReyKUfACguMk5zsCVBXTNSDSgMQD5MlQDdeknVenJZJWNKzqe2
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

GRO merges GRE packets that carry a checksum, but gre_gro_complete()
marks the result as SKB_GSO_GRE even then. If the packet is forwarded
and segmented again, gre_gso_segment() takes need_csum from
SKB_GSO_GRE_CSUM and leaves the GRE checksum of the first packet on
every segment.

That value stays correct for segments of the same length. The inner IP
and TCP or UDP checksums cancel out their own data, so what is left
depends on the length. A shorter segment, normally the last one of a
train, gets a wrong checksum, and a receiver that checks it drops the
packet.

Before commit 2e598af7135d ("gre: Use GSO flags to determine csum need
instead of GRE flags") the segmentation code looked at the flag in the
GRE header, so it did not depend on GRO setting the GSO type.

Set SKB_GSO_GRE_CSUM if the GRE header has a checksum, as
gre_handle_offloads() does for locally built packets.

Tested in a VM that routes trains of 15 full packets and a short one.
In every test where GRO merged them, 38 to 40 of the 40 short packets
left with a wrong GRE checksum, and a GRE device with icsum dropped
them. With this patch all 640 packets of each test are correct. This
was the same for inner TCP and UDP, for GRE over IPv4 and IPv6, and
with rx-gro-list. A TCP transfer of 3 MB through such a tunnel had 22
to 47 retransmits before and none after.

This issue was found and the fix written with AI assistance (Claude).

Fixes: 2e598af7135d ("gre: Use GSO flags to determine csum need instead of GRE flags")
Cc: stable@vger.kernel.org # 6.1+
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 net/ipv4/gre_offload.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/net/ipv4/gre_offload.c b/net/ipv4/gre_offload.c
index ef8c49145d80..b5dbde09fd1e 100644
--- a/net/ipv4/gre_offload.c
+++ b/net/ipv4/gre_offload.c
@@ -247,7 +247,11 @@ static int gre_gro_complete(struct sk_buff *skb, int nhoff)
 	__be16 type;
 
 	skb->encapsulation = 1;
-	skb_shinfo(skb)->gso_type |= SKB_GSO_GRE;
+	/* gre_gso_segment() only updates the GRE checksum of the segments
+	 * if SKB_GSO_GRE_CSUM is set.
+	 */
+	skb_shinfo(skb)->gso_type |= (greh->flags & GRE_CSUM) ?
+				     SKB_GSO_GRE_CSUM : SKB_GSO_GRE;
 
 	type = greh->protocol;
 	if (greh->flags & GRE_KEY)

-- 
2.98.0

