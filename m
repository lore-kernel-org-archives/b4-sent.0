From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 24 Dec 2026 22:58:10 +0000
Subject: [PATCH net] gre: set SKB_GSO_GRE_CSUM when completing GRO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-gre-gro-csum-v1-1-5c829728dafb@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQqDMBREryKzNtCE6qJXERcaJ/YLRslXKYh3b
 2oXs3gD751QJqHiVZxIPERliRlsWcC/uzjSyJAZ7uFq69zTjIl5i/G6zyaEUNGSHTkgK2tikM+
 daxC5of2fuvcT/fYL4bq+mo3JAHUAAAA=
X-Change-ID: 20261224-gre-gro-csum-fff5e1eeaeed
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>
Cc: Alexander Duyck <alexanderduyck@fb.com>, 
 Brad Fitzpatrick <bradfitz@tailscale.com>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798153092; l=2815;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=0ILCRN5DA/29yAoueGGzT8wAGTu7L2JSuftOE9HNU3s=;
 b=b6czimRuLpIrTZCFR7DzIekIvK8lDlLeHktPfhFIn0gfOuUEeTrPRtV0IYkpwymxihI8vFqep
 AkI7DT8ZYVfBL0VajfRQ9Pd0SZwboBevtEDii0hmr6lY4dl/UXPLDL2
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
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Note for stable: with rx-gro-list, this needs commit ab5b219a7340
("net: gso: fall back to skb_segment when fraglist cannot satisfy
checksum"), which 6.1 and later already have. Without it, all segments
of a fraglist packet get a wrong GRE checksum.

Not tested on a NIC that segments GRE with checksum in hardware.
---
 net/ipv4/gre_offload.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/net/ipv4/gre_offload.c b/net/ipv4/gre_offload.c
index c8129782d39d..98200c4dbc13 100644
--- a/net/ipv4/gre_offload.c
+++ b/net/ipv4/gre_offload.c
@@ -242,7 +242,11 @@ static int gre_gro_complete(struct sk_buff *skb, int nhoff)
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

---
base-commit: 4fce10a18a46651e1994b112e8fb44038d1c02b3
change-id: 20261224-gre-gro-csum-fff5e1eeaeed

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

