From: James Sawyer <james@jamessawyer.co.uk>
Date: Tue, 29 Dec 2026 14:43:55 +0000
Subject: [PATCH net v2 3/3] gre: compare the key, not the checksum, in
 gre_gro_receive()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-gre-gro-csum-v2-3-5ce71096ac65@jamessawyer.co.uk>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798555435; l=1876;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=73SryXTO0k3oGssRtq245kBTxxPqQ3zmQTAXoa067PQ=;
 b=zQi3xXZbFxuQGuo3pv368TqCYUVrJQjLJdA0Eq9ut9yPKHk2alS4E3HayV32oXtqkgdKc8isu
 MddsApjvGOVDWESGcusu3TKLNpK8u/jV5k48mzlA284f2ZLbvGIhWNq
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The checksum comes before the key in the GRE header. gre_gro_receive()
always compares the first word after the base header, so if a packet has
both, it compares the checksum words and ignores the keys.

GRO can then merge packets of two tunnels that differ only in their key,
if the inner packets look like one flow and the checksums happen to be
equal. In a test with keys 0x00010002 and 0x00020001, whose sums are the
same, all 80 packets were delivered to the first tunnel. Each tunnel
should get 40, and does so with GRO off.

It also stops GRO from merging a segment of another length into its own
flow, because its checksum differs.

Skip the checksum word if there is one. With this patch each tunnel gets
its 40 packets, and a short last segment is merged.

The fix was written and tested with AI assistance (Claude).

Fixes: bf5a755f5e91 ("net-gre-gro: Add GRE support to the GRO stack")
Cc: stable@vger.kernel.org
Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/netdev/179849878938.2435140.8491465395640622703@kernel.org/
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 net/ipv4/gre_offload.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/net/ipv4/gre_offload.c b/net/ipv4/gre_offload.c
index b5dbde09fd1e..8a92cd357220 100644
--- a/net/ipv4/gre_offload.c
+++ b/net/ipv4/gre_offload.c
@@ -216,8 +216,11 @@ static struct sk_buff *gre_gro_receive(struct list_head *head,
 			continue;
 		}
 		if (greh->flags & GRE_KEY) {
-			/* compare keys */
-			if (*(__be32 *)(greh2+1) != *(__be32 *)(greh+1)) {
+			/* compare keys, which follow the checksum if any */
+			int i = (greh->flags & GRE_CSUM) ? 1 : 0;
+
+			if (((__be32 *)(greh2 + 1))[i] !=
+			    ((__be32 *)(greh + 1))[i]) {
 				NAPI_GRO_CB(p)->same_flow = 0;
 				continue;
 			}

-- 
2.98.0

