From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 10 Dec 2026 14:38:54 +0000
Subject: [PATCH RFC net-next 2/2] ipv6: ignore ICMPv6 PMTU updates for
 local routes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-local-route-icmp-pmtu-v1-2-7ea407a05d22@jamessawyer.co.uk>
References: <20261210-local-route-icmp-pmtu-v1-0-7ea407a05d22@jamessawyer.co.uk>
In-Reply-To: <20261210-local-route-icmp-pmtu-v1-0-7ea407a05d22@jamessawyer.co.uk>
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, Julian Anastasov <ja@ssi.bg>, 
 lvs-devel@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796913537; l=1679;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=8fU9iIAqRNqWgD5zp4gJO8POIW0KWo3/2FyCOb/PXRs=;
 b=72+qishSGxKRDkaxXehVKc087gVyOSAjk04Pgzldn5H87jmGhK1dJD6PipfHZJ/iHBx2QAXWp
 1PLRBisEW80BW5l8Doxxpga8HDWtuO9mOJozpwRlnXu1wrNFLPsnxZC
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ip6_update_pmtu() does the same for ICMPv6 Packet Too Big messages.
icmpv6_err() calls it for any quoted ICMPv6 packet, and the tunnel
error handlers call it with the quoted outer header. Since commit
097576468448 ("ipv6: allow PMTU exceptions to local routes"), local
routes accept exceptions, which IPVS needs for a local virtual IP.
IPVS creates those through dst->ops->update_pmtu() and does not call
ip6_update_pmtu().

One Packet Too Big, MTU 1280, quoting an echo reply from one of the
host's own addresses to itself:

  $ ip -6 route get fd00:a11::2
  local fd00:a11::2 from :: dev lo table local src fd00:a11::2 metric 0 expires 598sec mtu 1280 pref medium

The MSS of new local TCP connections to that address drops from 32732
to 1208. A /128 address on lo is affected the same way; ::1 is not.

Skip RTF_LOCAL routes in ip6_update_pmtu(). ip6_sk_update_pmtu() and
the TCP path are unchanged.

Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 net/ipv6/route.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/net/ipv6/route.c b/net/ipv6/route.c
index d3c77941d2cf..1a326689c77c 100644
--- a/net/ipv6/route.c
+++ b/net/ipv6/route.c
@@ -3020,7 +3020,10 @@ void ip6_update_pmtu(struct sk_buff *skb, struct net *net, __be32 mtu,
 	};
 
 	dst = ip6_route_output(net, NULL, &fl6);
-	if (!dst->error)
+	/* A local route only carries packets that are delivered locally
+	 * or sent on by IPVS, which updates the route's PMTU itself.
+	 */
+	if (!dst->error && !(dst_rt6_info(dst)->rt6i_flags & RTF_LOCAL))
 		__ip6_rt_update_pmtu(dst, NULL, iph, ntohl(mtu), true);
 	dst_release(dst);
 }

-- 
2.56.0

