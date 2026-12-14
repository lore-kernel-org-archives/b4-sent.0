From: James Sawyer <james@jamessawyer.co.uk>
Date: Mon, 14 Dec 2026 11:09:57 +0000
Subject: [PATCH net-next v2 2/2] quic: do not confirm the neighbour on ICMP
 PMTU updates
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-ipv6-pmtu-no-neigh-confirm-v2-2-fff8fa689613@jamessawyer.co.uk>
References: <20261214-ipv6-pmtu-no-neigh-confirm-v2-0-fff8fa689613@jamessawyer.co.uk>
In-Reply-To: <20261214-ipv6-pmtu-no-neigh-confirm-v2-0-fff8fa689613@jamessawyer.co.uk>
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Xin Long <lucien.xin@gmail.com>
Cc: netdev@vger.kernel.org, quic@lists.linux.dev, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797246597; l=2034;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=nqzcmMjhs1WyZcvn6dwMbHuXAcXkmQkz4oxMdI/yWcE=;
 b=HKn3U4M/ak0sps6stZG3Spib+vFzIXwVs/1Q0qkTuXUYwCSxGAaD6SZsKZ4l2AT1ndX4+4dhc
 z5cDn5JDhyaCj50AEgj70uDUcqh6Q8GoWvpGNWA6KUc2ekblwheYK06
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

quic_packet_rcv_err_pmtu() passes confirm_neigh = true to
dst->ops->update_pmtu() when PLPMTUD is off, which is the default
(plpmtud_probe_interval 0). The ICMP error reaches it from
quic_udp_err() after an address-only socket lookup and nothing else:
there is no connection ID or packet number check, so the quoted packet
can be forged by anyone who knows the 4-tuple. For IPv6 this confirms
the next hop towards the quoted destination, the same problem as in
ip6_update_pmtu() fixed by the previous patch, and it would undo that
fix for QUIC sockets since udpv6_err() reaches the encap handler after
ip6_update_pmtu(). IPv4 ignores confirm_neigh.

In net-next this path is not reachable yet, because quic_bind() and
quic_connect() still return -EOPNOTSUPP. With the posted "net:
implement QUIC data path, socket APIs, and documentation" series
applied, a connected client socket reaches it without a handshake. One
forged Packet Too Big quoting that socket's 4-tuple then reset the
confirmed age of the client's next hop to 1 s in 4 of 4 tries. With
this patch it stayed unconfirmed in 4 of 4, and a Packet Too Big
quoting a 4-tuple with no socket confirmed nothing on either kernel.
The series is at
https://lore.kernel.org/all/cover.1797120240.git.lucien.xin@gmail.com/

Pass false, as the tunnel and ICMP paths do.

Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 net/quic/packet.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/quic/packet.c b/net/quic/packet.c
index 919745d95440..c9e5fc514b47 100644
--- a/net/quic/packet.c
+++ b/net/quic/packet.c
@@ -138,7 +138,7 @@ void quic_packet_rcv_err_pmtu(struct sock *sk)
 
 		dst = __sk_dst_get(sk);
 		if (dst) {
-			dst->ops->update_pmtu(dst, sk, NULL, info, true);
+			dst->ops->update_pmtu(dst, sk, NULL, info, false);
 			/* Invalidate cached dst. Next quic_packet_route()
 			 * during transmission will pick up the updated MTU
 			 * from the newly created route exception and call

-- 
2.56.0

