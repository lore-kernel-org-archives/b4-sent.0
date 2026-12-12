From: James Sawyer <james@jamessawyer.co.uk>
Date: Sat, 12 Dec 2026 15:39:07 +0000
Subject: [PATCH net-next] ipv6: do not confirm the neighbour on ICMPv6 PMTU
 updates
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-ipv6-pmtu-no-neigh-confirm-v1-1-0f0806286b79@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrDvQDDZKr1K60DjqCE5CEkUQ7
 960Xf68x3dC4iic4FmdEHmXJF5LmFsFbu50YpShNNCdrCFDKGG3GNa8oXpUlmlG53WUuGJr625
 41K5vGoIChMijHD/8Bcq53I8M7/+Stn5hl782XNcH9TKLaYgAAAA=
X-Change-ID: 20261212-ipv6-pmtu-no-neigh-confirm-864ad54cb772
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797089948; l=3565;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=oIp5hDjwReB3+Hei0kTIZoPZzhH8odcj5oL6noVZeCY=;
 b=7ry4MhTQjEbw38YiwNq1MH1p6CUVQKyAZTay4kaAaxwqzjLeOiOcwcD+OfzQYCVvUV4d0HZM9
 UrK93d2YXRVCrNJj3hRDC68EAX6xQgAxbvlO9NmMuJ3LKzlLNmdNBbu
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ip6_update_pmtu() passes confirm_neigh = true to __ip6_rt_update_pmtu(),
which confirms the next hop for the quoted destination before it looks
at the MTU. ip6_update_pmtu() serves ICMPv6 Packet Too Big messages,
including the socket-less paths in icmpv6_err() and udpv6_err(), so a
single forged PTB from anywhere refreshes the neighbour entry of the
next hop towards any destination its sender chooses. The MTU value does
not matter: an MTU of 0 confirms the neighbour and then returns.

A genuine Packet Too Big from a router past the next hop does show
that one of our packets got through it. Nothing here checks that the
message is genuine or recent, though: its source is not verified and
the quoted packet is whatever the sender wrote. So it is not the
forward-progress evidence of RFC 4861 7.3.1, and treating it as such
defeats Neighbor Unreachability Detection. With two default routers learned
from Router Advertisements and the preferred one dead, a remote host
that sends one PTB per second through the other router, quoting an
ICMPv6 packet from the victim to any off-link address, keeps the dead
router REACHABLE. The victim never probes it and never fails over.

Measured with r1 preferred and killed at t=10s, and PTBs with MTU 0
at 1/s until t=100s. The time is when the victim's route moved to r2:

                          no PTB   PTB, inner ICMPv6   PTB, inner nh 59
  Ubuntu 7.0.0-48         t=36     t=132               t=45
  net-next                t=45     t=104               t=44
  net-next + this patch   t=40     t=43                t=43

Without the patch, r1 stays REACHABLE with a confirmed age of 0 for as
long as the PTBs arrive, and fails over only after they stop.

Commit bd085ef678b2 ("net: add bool confirm_neigh parameter for
dst_ops.update_pmtu") made the confirm optional because a PMTU update
alone is no "evidence of successful two-way communication". It turned
the confirm off for tunnels and kept it for TCP flows, and it set
ip6_update_pmtu() to true only to keep the previous behaviour. A PTB
that anyone can forge is no such evidence either. TCP keeps confirming
through its own update_pmtu call, after its sequence number check, and
IPv4 does not confirm here at all (ip_rt_update_pmtu() ignores
confirm_neigh).

Do not confirm the neighbour in ip6_update_pmtu().

Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
This applies on its own and on top of Vladimir Vdovin's "ipv6: Cache
pmtu for all paths of a multipath route" v6, which changes the
exception handling in __ip6_rt_update_pmtu() but not the neighbour
confirm.
---
 net/ipv6/route.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/net/ipv6/route.c b/net/ipv6/route.c
index 7abf78b62338..cbfa3dbe3d8e 100644
--- a/net/ipv6/route.c
+++ b/net/ipv6/route.c
@@ -3021,8 +3021,12 @@ void ip6_update_pmtu(struct sk_buff *skb, struct net *net, __be32 mtu,
 	};
 
 	dst = ip6_route_output(net, NULL, &fl6);
+	/* The ICMPv6 error that got us here is not proof that the next hop
+	 * received anything: its source is not verified, so do not confirm
+	 * the neighbour.
+	 */
 	if (!dst->error)
-		__ip6_rt_update_pmtu(dst, NULL, iph, ntohl(mtu), true);
+		__ip6_rt_update_pmtu(dst, NULL, iph, ntohl(mtu), false);
 	dst_release(dst);
 }
 EXPORT_SYMBOL_GPL(ip6_update_pmtu);

---
base-commit: 82560a7ce5dd73a01856b11124e81fd868e7bf54
change-id: 20261212-ipv6-pmtu-no-neigh-confirm-864ad54cb772

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

