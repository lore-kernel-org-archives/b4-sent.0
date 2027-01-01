From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 01 Jan 2027 10:24:03 +0000
Subject: [PATCH net v3] net: gro: charge header pulls to the socket that
 owns the skb
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-gro-truesize-v3-1-651863c23827@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/23NTQ7CIBAF4KsY1tIA/SG48h7GBaVDS43FAK3Wp
 neX4saYLt/kzfcW5MEZ8Oh0WJCDyXhjhxjy4wGpTg4tYNPEjBhhFWWM4dZZHNwI3rwBQ54XUoB
 WtKQovjwcaPNK3AUNEND1e/Rj3YMKG7TVOuODdXManWgq7/sTxRRXtGi0EppwBude3sF7+ZzBZ
 cpm4y1NTOwXEX8Ii0hdEi4Erwlv1B6yrusHMR+qUwwBAAA=
X-Change-ID: 20261222-gro-truesize-e334a9efc151
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Alexei Starovoitov <ast@kernel.org>, 
 Daniel Borkmann <daniel@iogearbox.net>, 
 Jesper Dangaard Brouer <hawk@kernel.org>, 
 John Fastabend <john.fastabend@gmail.com>, 
 Stanislav Fomichev <sdf@fomichev.me>
Cc: netdev@vger.kernel.org, bpf@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798799045; l=6122;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=ypa6xmL7u87f06XNP5sUstRA4Xsv+nJybUS5AZ8lg4E=;
 b=GK61531r3ZJ4gUCY4jPp61ti6MzWpzcBN4msDVsONRIn55U48GY6TOULQtRBbX3DQbCYY/+ct
 f2Lz/TNmoNyBnW3vZR7usoCqZXpcnVVIMBBnLAoy2UCYcvaRDeMWjMx
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pskb_expand_head() does not update the truesize of an skb that is owned by
a socket. GRO uses pskb_may_pull() to get at the headers, so when they
don't fit in the head, the head of such an skb grows without being charged
to the socket.

GRO relies on the truesize when it merges. skb_gro_receive() computes what
is left for the frags as

	delta_truesize = skb->truesize - SKB_TRUESIZE(skb_end_offset(skb));

For example, an IPv6 TCP packet with 12 extension headers of 2048 bytes and
1000 bytes of data, sent from an AF_PACKET socket over veth with only the
Ethernet header in the linear part, is charged 29568 bytes. After GRO has
pulled the headers, the head alone needs 33024 bytes, so delta_truesize
wraps. Each merged skb then uncharges more than was charged. With 12 such
packets, sk_wmem_alloc underflows:

  refcount_t: underflow; use-after-free.
  refcount_t: saturated; leaking memory.

The socket is then never freed, and keeps its network namespace alive. A
user who can create a user namespace can set this up.

If the charge covers the head but not all of the data, the packet is only
undercharged, and skb_try_coalesce() warns about delta < len when TCP
queues it. A single packet that isn't merged can trigger that too.

Charge the growth to the socket, like skb_expand_head() does. Use the new
helper for all pulls in the GRO engine, and in the fraglist path of UDP.

The bug was found with a fuzzer. An AI assistant (Claude) was used for the
analysis, the patch, the tests and this description.

Fixes: 5e10da5385d2 ("skbuff: allow 'slow_gro' for skb carring sock reference")
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
v3 is a different fix, as suggested by the review of v2. v2 was not
enough: when the packet that GRO holds was the one with the enlarged head,
the merged packet was still undercharged.

Tested on net (a3aa9c4fb370) on arm64 with KASAN, with crafted packets from
AF_PACKET sockets over veth and from tap and tun with IFF_NAPI: TCP and UDP
over IPv6 with extension headers and over IPv4 in Geneve with options, for
local delivery, routing and bridging, with and without fraglist GRO. I
compared the truesize of each packet that left GRO with the memory it
holds. In the runs where a head grew, it was too small in 180 of 180 runs
without the patch and in none of 120 with it.

Not tested: real NICs, x86, performance, and skbs owned by a TCP socket.
---
Changes in v3:
- Charge the growth of the head to the socket when GRO pulls headers,
  instead of changing how skb_gro_receive() merges (Sashiko).
- This also fixes the single packet that v1 and v2 left out.
- New title, and new numbers in the commit message from the current tree.
- Link to v2: https://patch.msgid.link/20261229-gro-truesize-v2-1-b507997b07dc@jamessawyer.co.uk

Changes in v2:
- Also take the merge path if the remaining charge is smaller than the
  payload (Sashiko).
- Drop the claim that the truesize of the aggregate stays accurate.
- Link to v1: https://patch.msgid.link/20261222-gro-truesize-v1-1-614dfc9f072e@jamessawyer.co.uk
---
 include/net/gro.h      | 22 +++++++++++++++++++++-
 net/core/gro.c         |  4 ++--
 net/ipv4/udp_offload.c |  2 +-
 3 files changed, 24 insertions(+), 4 deletions(-)

diff --git a/include/net/gro.h b/include/net/gro.h
index 7a19d44864563..94f04de1c56e7 100644
--- a/include/net/gro.h
+++ b/include/net/gro.h
@@ -10,6 +10,7 @@
 #include <linux/skbuff.h>
 #include <net/udp.h>
 #include <net/hotdata.h>
+#include <net/sock.h>
 
 /* This should be increased if a protocol with a bigger head is added. */
 #define GRO_MAX_HEAD (MAX_HEADER + 128)
@@ -169,11 +170,30 @@ static inline void skb_gro_frag0_invalidate(struct sk_buff *skb)
 	NAPI_GRO_CB(skb)->frag0_len = 0;
 }
 
+/* pskb_may_pull() for GRO. pskb_expand_head() does not update the truesize of
+ * a socket-owned skb, so charge the growth of the head to the socket here.
+ */
+static inline bool skb_gro_pull_header(struct sk_buff *skb, unsigned int hlen)
+{
+	unsigned int osize = skb_end_offset(skb);
+	unsigned int delta;
+
+	if (!pskb_may_pull(skb, hlen))
+		return false;
+
+	delta = skb_end_offset(skb) - osize;
+	if (unlikely(delta && is_skb_wmem(skb))) {
+		refcount_add(delta, &skb->sk->sk_wmem_alloc);
+		skb->truesize += delta;
+	}
+	return true;
+}
+
 static inline void *skb_gro_header_slow(struct sk_buff *skb, unsigned int hlen,
 					unsigned int offset)
 {
 	skb_gro_frag0_invalidate(skb);
-	if (!pskb_may_pull(skb, hlen))
+	if (!skb_gro_pull_header(skb, hlen))
 		return NULL;
 
 	return skb->data + offset;
diff --git a/net/core/gro.c b/net/core/gro.c
index c093fe388dfe8..7828c281bc18a 100644
--- a/net/core/gro.c
+++ b/net/core/gro.c
@@ -246,7 +246,7 @@ int skb_gro_receive_list(struct sk_buff *p, struct sk_buff *skb)
 		return -EINVAL;
 
 	skb_gro_frag0_invalidate(skb);
-	if (!pskb_may_pull(skb, skb_gro_offset(skb))) {
+	if (!skb_gro_pull_header(skb, skb_gro_offset(skb))) {
 		NAPI_GRO_CB(skb)->flush = 1;
 		return -ENOMEM;
 	}
@@ -472,7 +472,7 @@ static bool gro_try_pull_from_frag0(struct sk_buff *skb)
 		gro_pull_from_frag0(skb, grow);
 		return true;
 	}
-	return pskb_may_pull(skb, skb_gro_offset(skb));
+	return skb_gro_pull_header(skb, skb_gro_offset(skb));
 }
 
 static void gro_flush_oldest(struct gro_node *gro, struct list_head *head)
diff --git a/net/ipv4/udp_offload.c b/net/ipv4/udp_offload.c
index f6d29e82370d8..8d2234b2d45db 100644
--- a/net/ipv4/udp_offload.c
+++ b/net/ipv4/udp_offload.c
@@ -751,7 +751,7 @@ static struct sk_buff *udp_gro_receive_segment(struct list_head *head,
 		} else {
 			if (NAPI_GRO_CB(skb)->is_flist) {
 				skb_gro_frag0_invalidate(skb);
-				if (!pskb_may_pull(skb, skb_gro_offset(skb))) {
+				if (!skb_gro_pull_header(skb, skb_gro_offset(skb))) {
 					NAPI_GRO_CB(skb)->flush = 1;
 					return NULL;
 				}

---
base-commit: a3aa9c4fb37098bc972a552399045aedb911300c
change-id: 20261222-gro-truesize-e334a9efc151

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

