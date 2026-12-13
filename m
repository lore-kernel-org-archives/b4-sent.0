From: Vincent Jardin <vjardin@free.fr>
Date: Sun, 13 Dec 2026 21:32:28 +0100
Subject: [PATCH net 1/2] udp_tunnel: do not cache a route of another netns
 in tunnel metadata
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-vj_udp_tunnel6_md_cache_netns_v1-v1-1-99ce1c07e215@free.fr>
References: <20261213-vj_udp_tunnel6_md_cache_netns_v1-v1-0-99ce1c07e215@free.fr>
In-Reply-To: <20261213-vj_udp_tunnel6_md_cache_netns_v1-v1-0-99ce1c07e215@free.fr>
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797193949; l=2339;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=d1P3H7EDOH2LWJzvZ+x6KslYI7UcXcuJZoGcW3uCYUU=;
 b=5sVJSEJlOHHzxCCX4qq0WbLUB3Ms/K22iuUGfzKdIpPljYPbxd/qRJhLz275y9QM9pWBeZzhn
 5gzt1vrbVoWDAlHqwa9+CP881dLGW6Bzo5OPcKuyAN9g4QZiheRCX3u
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix:
  BUG: KASAN: slab-use-after-free in dst_destroy+0x2e5/0x350
  Read of size 8 at addr ffff88810c1c0d30 by task swapper/2/0
  Call Trace:
   <IRQ>
   dst_destroy+0x2e5/0x350
   rcu_do_batch+0x285/0xfd0
   rcu_core+0x33e/0x7d0
   handle_softirqs+0x242/0x9a0
  Allocated by task 246:
   copy_net_ns+0xc1/0x610
  Freed by task 13:
   cleanup_net+0x4c1/0x9d0
  The buggy address belongs to the cache net_namespace of size 8256

In metadata mode, vxlan, geneve and bareudp cache the route to the
remote in the tunnel metadata, which can outlive the link netns: an
IPv6 dst then points into a freed struct net. Skip that cache when the
link netns is neither the netns of the device nor init_net.

Fixes: d71785ffc7e7 ("net: add dst_cache to ovs vxlan lwtunnel")
Signed-off-by: Vincent Jardin <vjardin@free.fr>
---
 net/ipv6/ip6_udp_tunnel.c | 21 +++++++++++++++++++++
 1 file changed, 21 insertions(+)

diff --git a/net/ipv6/ip6_udp_tunnel.c b/net/ipv6/ip6_udp_tunnel.c
index 32525a051a6f..7e6d6d3a63ff 100644
--- a/net/ipv6/ip6_udp_tunnel.c
+++ b/net/ipv6/ip6_udp_tunnel.c
@@ -9,6 +9,7 @@
 #include <linux/in6.h>
 #include <net/udp.h>
 #include <net/udp_tunnel.h>
+#include <net/dst_metadata.h>
 #include <net/net_namespace.h>
 #include <net/netns/generic.h>
 #include <net/ip6_tunnel.h>
@@ -113,6 +114,23 @@ void udp_tunnel6_xmit_skb(struct dst_entry *dst, struct sock *sk,
 }
 EXPORT_SYMBOL_GPL(udp_tunnel6_xmit_skb);
 
+#ifdef CONFIG_DST_CACHE
+static bool udp_tunnel6_dst_cache_usable(const struct sk_buff *skb,
+					 const struct net_device *dev,
+					 const struct net *net,
+					 const struct dst_cache *dst_cache)
+{
+	const struct ip_tunnel_info *info;
+
+	if (net_eq(net, dev_net(dev)) || net_eq(net, &init_net))
+		return true;
+
+	info = skb_tunnel_info(skb);
+
+	return !info || dst_cache != &info->dst_cache;
+}
+#endif
+
 /**
  *      udp_tunnel6_dst_lookup - perform route lookup on UDP tunnel
  *      @skb: Packet for which lookup is done
@@ -146,6 +164,9 @@ struct dst_entry *udp_tunnel6_dst_lookup(struct sk_buff *skb,
 	struct flowi6 fl6;
 
 #ifdef CONFIG_DST_CACHE
+	if (!udp_tunnel6_dst_cache_usable(skb, dev, net, dst_cache))
+		dst_cache = NULL;
+
 	if (dst_cache) {
 		dst = dst_cache_get_ip6(dst_cache, saddr);
 		if (dst)

-- 
2.43.0

