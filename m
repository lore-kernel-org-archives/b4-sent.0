From: Vincent Jardin <vjardin@free.fr>
Date: Sun, 13 Dec 2026 21:20:03 +0100
Subject: [PATCH net-next 1/2] ip_tunnel: add a dst cache to the ip6
 lwtunnel state
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-vj_ip6_tun_dst_cache_v1-v1-1-46cc060776f6@free.fr>
References: <20261213-vj_ip6_tun_dst_cache_v1-v1-0-46cc060776f6@free.fr>
In-Reply-To: <20261213-vj_ip6_tun_dst_cache_v1-v1-0-46cc060776f6@free.fr>
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797193208; l=3752;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=fx+UqTzamOQwQmb2SF2/+7gDDoZqvB/Rrh9AgeIGv5Q=;
 b=zhAuAtMSdwhhoQ6ZYcqRj8Zs+g2BOgpWTbkv8TdExDjThYU0pagD5X4jemPtwEZNee4IpawZQ
 AlRmF41q5LACYWoJBPGGlPUCnULF0SySFxJkHFmPRScltqu1asjH6iW
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The state of "encap ip" has a dst cache since commit 3d25eabbbf67
("ip_tunnel: Add dst_cache support in lwtunnel_state of ip tunnel").

ip6_tun_build_state() does not initialize the one of "encap ip6":
dst_cache_get_ip6() returns NULL and dst_cache_set_ip6() keeps nothing.
A UDP tunnel in metadata mode (vxlan, geneve, bareudp) then calls
ip6_dst_lookup_flow() for each packet to an IPv6 remote !

It'll improve performance. Currrent, thec ost of the route to the
remote, for each packet is: O(R + L + A), where:
  R: the IPv6 policy rules before the one that gives the route

  L: the bits of the address that the walk of a FIB table tests

  A: the addresses of the L3 domain, among which a source address is
     chosen when neither the state nor the route gives one

Thanks to the cache, it becomes O(1): a per-CPU pointer and the check
that its route is valid

Signed-off-by: Vincent Jardin <vjardin@free.fr>
---
 net/ipv4/ip_tunnel_core.c |  9 +++++++++
 net/ipv6/ip6_udp_tunnel.c | 28 +++++++++++++++++++++++++++-
 2 files changed, 36 insertions(+), 1 deletion(-)

diff --git a/net/ipv4/ip_tunnel_core.c b/net/ipv4/ip_tunnel_core.c
index 6c2855adff28..b82ac3481fa9 100644
--- a/net/ipv4/ip_tunnel_core.c
+++ b/net/ipv4/ip_tunnel_core.c
@@ -1027,6 +1027,14 @@ static int ip6_tun_build_state(struct net *net, struct nlattr *attr,
 		return err;
 	}
 
+#ifdef CONFIG_DST_CACHE
+	err = dst_cache_init(&tun_info->dst_cache, GFP_KERNEL);
+	if (err) {
+		lwtstate_free(new_state);
+		return err;
+	}
+#endif
+
 	if (tb[LWTUNNEL_IP6_ID])
 		tun_info->key.tun_id = nla_get_be64(tb[LWTUNNEL_IP6_ID]);
 
@@ -1094,6 +1102,7 @@ static int ip6_tun_encap_nlsize(struct lwtunnel_state *lwtstate)
 
 static const struct lwtunnel_encap_ops ip6_tun_lwt_ops = {
 	.build_state = ip6_tun_build_state,
+	.destroy_state = ip_tun_destroy_state,
 	.fill_encap = ip6_tun_fill_encap_info,
 	.get_encap_size = ip6_tun_encap_nlsize,
 	.cmp_encap = ip_tun_cmp_encap,
diff --git a/net/ipv6/ip6_udp_tunnel.c b/net/ipv6/ip6_udp_tunnel.c
index 32525a051a6f..0fd0a99383bc 100644
--- a/net/ipv6/ip6_udp_tunnel.c
+++ b/net/ipv6/ip6_udp_tunnel.c
@@ -113,6 +113,31 @@ void udp_tunnel6_xmit_skb(struct dst_entry *dst, struct sock *sk,
 }
 EXPORT_SYMBOL_GPL(udp_tunnel6_xmit_skb);
 
+#ifdef CONFIG_DST_CACHE
+/* The dst cache of a lightweight tunnel state lives as long as a dst of the
+ * route of that state. It only takes a route of the netns of the state, the
+ * one of the device when the state is on a route to the device: another
+ * netns may be freed before. And a route that keeps nothing: with a state or
+ * a bundle, two states could keep each other.
+ */
+static bool udp_tunnel6_dst_cacheable(const struct sk_buff *skb,
+				      const struct net_device *dev,
+				      const struct net *net,
+				      const struct dst_entry *dst,
+				      const struct dst_cache *dst_cache)
+{
+	const struct dst_entry *orig = skb_dst(skb);
+
+	if (!orig || !orig->lwtstate ||
+	    orig->lwtstate->type != LWTUNNEL_ENCAP_IP6 ||
+	    dst_cache != &lwt_tun_info(orig->lwtstate)->dst_cache)
+		return true;
+
+	return dst_dev(orig) == dev && net_eq(net, dev_net(dev)) &&
+	       !dst->lwtstate && !dst_xfrm(dst);
+}
+#endif
+
 /**
  *      udp_tunnel6_dst_lookup - perform route lookup on UDP tunnel
  *      @skb: Packet for which lookup is done
@@ -173,7 +198,8 @@ struct dst_entry *udp_tunnel6_dst_lookup(struct sk_buff *skb,
 		return ERR_PTR(-ELOOP);
 	}
 #ifdef CONFIG_DST_CACHE
-	if (dst_cache)
+	if (dst_cache &&
+	    udp_tunnel6_dst_cacheable(skb, dev, net, dst, dst_cache))
 		dst_cache_set_ip6(dst_cache, dst, &fl6.saddr);
 #endif
 	*saddr = fl6.saddr;

-- 
2.43.0

