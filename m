From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 10 Dec 2026 14:38:53 +0000
Subject: [PATCH RFC net-next 1/2] ipv4: ignore ICMP PMTU updates for local
 routes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-local-route-icmp-pmtu-v1-1-7ea407a05d22@jamessawyer.co.uk>
References: <20261210-local-route-icmp-pmtu-v1-0-7ea407a05d22@jamessawyer.co.uk>
In-Reply-To: <20261210-local-route-icmp-pmtu-v1-0-7ea407a05d22@jamessawyer.co.uk>
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, Julian Anastasov <ja@ssi.bg>, 
 lvs-devel@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796913537; l=2301;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=YOF7jR32Xc+oqlMDQc76ZG/Xb34A51lYOQtFpdVuJu8=;
 b=nYyq6Ih2HCtdJHVNNT2a6Gx2p/fZFvZjqPlE5WwbzQ6TxnLcNOeFezaVfKzXuoCz8RHadyURv
 ctjEu0TkuJjAcMiLFw/qwjMC3uPuMZkgx1y7Pbyx46D4+DHcey3ZEQI
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ipv4_update_pmtu() looks up the route for the packet quoted in an ICMP
error and applies the reported MTU to it. icmp_err() (for a quoted echo
reply), the UDP error handler when no socket matches, and the IPIP,
GRE, VTI, ESP, AH, IPComp and xfrm interface error handlers all call it
with nothing but the quoted header to go on. If the quoted destination
is a local address, the lookup returns the local route and the
exception is created on the loopback nexthop.

A local route only carries packets that are delivered locally or sent
on by IPVS. IPVS updates the PMTU of a local virtual IP through
dst->ops->update_pmtu() (maybe_update_pmtu()), and it only passes outer
tunnel headers to ipv4_update_pmtu(). So an ICMP error that quotes a
packet to a local address does not describe a path this host used.

Any host that can reach another can use this to lower the PMTU of that
host's 127.0.0.1, or of an address on lo. One fragmentation-needed
error, MTU 600, quoting an echo reply from 127.0.0.1 to 127.0.0.1, on
an otherwise default system:

  $ ip route get 127.0.0.1
  local 127.0.0.1 dev lo src 127.0.0.1 uid 0
      cache <local> expires 599sec mtu 600

The MSS of new loopback TCP connections drops from 32741 to 548, and
DF UDP sends to 127.0.0.1 over 600 bytes fail with EMSGSIZE. A /32
address on lo is affected the same way. The exception lasts
ip_rt_mtu_expires and the next error renews it.

Skip local routes in ipv4_update_pmtu(). Socket-based updates
(ipv4_sk_update_pmtu(), tcp_v4_err()) are unchanged.

Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 net/ipv4/route.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/net/ipv4/route.c b/net/ipv4/route.c
index 02f043e67b71..9784b815d178 100644
--- a/net/ipv4/route.c
+++ b/net/ipv4/route.c
@@ -1138,7 +1138,11 @@ void ipv4_update_pmtu(struct sk_buff *skb, struct net *net, u32 mtu,
 			 0);
 	rt = __ip_route_output_key(net, &fl4);
 	if (!IS_ERR(rt)) {
-		__ip_rt_update_pmtu(rt, &fl4, mtu);
+		/* A local route only carries packets that are delivered locally
+		 * or sent on by IPVS, which updates the route's PMTU itself.
+		 */
+		if (rt->rt_type != RTN_LOCAL)
+			__ip_rt_update_pmtu(rt, &fl4, mtu);
 		ip_rt_put(rt);
 	}
 }

-- 
2.56.0

