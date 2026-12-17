From: Gleb Pesin <dormancygrace@gmail.com>
Date: Thu, 17 Dec 2026 18:04:14 +0000
Subject: [PATCH RFC nf-next v3 1/2] netfilter: flowtable: expire direct
 flows with a stale source MAC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-mt7620-nf-flowtable-mac-submit-20261209-v3-1-237b73b34876@gmail.com>
References: <20261217-mt7620-nf-flowtable-mac-submit-20261209-v3-0-237b73b34876@gmail.com>
In-Reply-To: <20261217-mt7620-nf-flowtable-mac-submit-20261209-v3-0-237b73b34876@gmail.com>
To: netfilter-devel@vger.kernel.org, 
 Pablo Neira Ayuso <pablo@netfilter.org>
Cc: Florian Westphal <fw@strlen.de>, Phil Sutter <phil@nwl.cc>, 
 coreteam@netfilter.org, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Simon Horman <horms@kernel.org>, 
 netdev@vger.kernel.org, Shuah Khan <shuah@kernel.org>, 
 linux-kselftest@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Florian Fainelli <florian.fainelli@broadcom.com>, 
 syzbot@syzkaller.appspotmail.com, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797530658; l=11093;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=+YrIFMpu+GJ0Fv8qLPIcOX067YJydTbfys0Psgsl4kk=;
 b=+WoH58RjWish/Rs5Bn+BqwO/JJEX+hCIvAdc6vANXgbZgEHSRqEppGZ5XLDB7gfGmAhFCprlD
 BR9j5rYd4+DCbfeZ73Q0q04uiMhWy4OxXLbbDdR5nKV9HGj/Yaq+tAp
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Direct transmit caches the source address when resolving the
forwarding path. Hardware offload uses the same address for its
rewrite actions. A busy flow can therefore keep using a bridge's
old address even after its peer updates the neighbour entry.

Remember the first Ethernet device in the path. This can be a
bridge or VLAN above the port used for transmission. Reuse the
unused route hw_ifindex field and keep the two source indices
outside the lookup tuples. Fall back to the slow path if the
source is outside the flowtable's network namespace.

Advance a per-net generation on address changes and unregister.
Sample it before resolving either direction so a flow published
after a concurrent change still needs validation. Recheck both
direct sources under RCU in the normal GC walk when the generation
differs. Only record the generation sampled before the checks.

This avoids looking up devices on every GC pass and waiting for
work from a reclaim-capable bonding notifier. A flow can still
use its previous address until GC and hardware teardown complete.

This was observed during MT7620 PPE development on a WE826-T2.
The selftest in patch 2 reproduces it on unmodified nf-next in
x86-64 QEMU without fault injection. Route a TCP stream through
two bridges, change one bridge address and update the peer's
neighbour entry. The receiver still sees the old source MAC.

With this change the reproducer, nft_flowtable.sh and
nft_flowtable_udp.sh passed. The WE826-T2 also switched to the
new source MAC during IPv4 NAT and routed IPv6 TCP transfers.

Fixes: 7a27f6ab4135 ("netfilter: flowtable: use dev_fill_forward_path() to obtain egress device")
Link: https://lore.kernel.org/netfilter-devel/6b2253e9.4d0c2b3a.33b95a.0002.GAE@google.com/
Tested-by: syzbot@syzkaller.appspotmail.com
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 include/net/netfilter/nf_flow_table.h |  4 +++-
 include/net/netns/flow_table.h        |  3 +++
 net/netfilter/nf_flow_table_core.c    | 40 ++++++++++++++++++++++++++++++++++-
 net/netfilter/nf_flow_table_path.c    | 27 ++++++++++++-----------
 net/netfilter/nf_tables_api.c         |  8 +++++++
 net/netfilter/nft_flow_offload.c      |  7 ++++++
 6 files changed, 75 insertions(+), 14 deletions(-)

diff --git a/include/net/netfilter/nf_flow_table.h b/include/net/netfilter/nf_flow_table.h
index 9bb46457c192..eee31f3929a4 100644
--- a/include/net/netfilter/nf_flow_table.h
+++ b/include/net/netfilter/nf_flow_table.h
@@ -204,6 +204,8 @@ struct flow_offload {
 	u16					type;
 	u32					timeout;
 	struct rcu_head				rcu_head;
+	u32					src_ifindex[FLOW_OFFLOAD_DIR_MAX];
+	u32					src_genid;
 };
 
 #define NF_FLOW_TIMEOUT (30 * HZ)
@@ -232,7 +234,7 @@ struct nf_flow_route {
 		} in;
 		struct {
 			u32			ifindex;
-			u32			hw_ifindex;
+			u32			src_ifindex;
 			u8			h_source[ETH_ALEN];
 			u8			h_dest[ETH_ALEN];
 			u8			needs_gso_segment:1;
diff --git a/include/net/netns/flow_table.h b/include/net/netns/flow_table.h
index 1c5fc657e267..ac8f611abce0 100644
--- a/include/net/netns/flow_table.h
+++ b/include/net/netns/flow_table.h
@@ -2,6 +2,8 @@
 #ifndef __NETNS_FLOW_TABLE_H
 #define __NETNS_FLOW_TABLE_H
 
+#include <linux/types.h>
+
 struct nf_flow_table_stat {
 	unsigned int count_wq_add;
 	unsigned int count_wq_del;
@@ -10,5 +12,6 @@ struct nf_flow_table_stat {
 
 struct netns_ft {
 	struct nf_flow_table_stat __percpu *stat;
+	atomic_t src_genid;
 };
 #endif
diff --git a/net/netfilter/nf_flow_table_core.c b/net/netfilter/nf_flow_table_core.c
index d5652e45ee04..74b3d1b7f747 100644
--- a/net/netfilter/nf_flow_table_core.c
+++ b/net/netfilter/nf_flow_table_core.c
@@ -1,4 +1,6 @@
 // SPDX-License-Identifier: GPL-2.0-only
+#include <linux/atomic.h>
+#include <linux/etherdevice.h>
 #include <linux/kernel.h>
 #include <linux/init.h>
 #include <linux/module.h>
@@ -134,6 +136,7 @@ static int flow_offload_fill_route(struct flow_offload *flow,
 		} else {
 			dst_release(dst);
 		}
+		flow->src_ifindex[dir] = route->tuple[dir].out.src_ifindex;
 		memcpy(flow_tuple->out.h_dest, route->tuple[dir].out.h_dest,
 		       ETH_ALEN);
 		memcpy(flow_tuple->out.h_source, route->tuple[dir].out.h_source,
@@ -466,9 +469,44 @@ nf_flow_table_iterate(struct nf_flowtable *flow_table,
 	return err;
 }
 
+static bool nf_flow_src_mac_changed(struct flow_offload *flow)
+{
+	struct net *net = nf_ct_net(flow->ct);
+	const struct flow_offload_tuple *tuple;
+	const struct net_device *dev;
+	u32 genid;
+	int dir;
+
+	genid = atomic_read_acquire(&net->ft.src_genid);
+	if (flow->src_genid == genid)
+		return false;
+
+	/* A bridge or VLAN can supply the address of a lower port.
+	 * The rhashtable walk keeps the devices alive under RCU.
+	 */
+	for (dir = 0; dir < FLOW_OFFLOAD_DIR_MAX; dir++) {
+		tuple = &flow->tuplehash[dir].tuple;
+		if (tuple->xmit_type != FLOW_OFFLOAD_XMIT_DIRECT)
+			continue;
+
+		dev = dev_get_by_index_rcu(net, flow->src_ifindex[dir]);
+		if (!dev || !ether_addr_equal(tuple->out.h_source, dev->dev_addr))
+			return true;
+	}
+
+	/* An event during the check must trigger another pass. */
+	flow->src_genid = genid;
+	return false;
+}
+
 static bool nf_flow_custom_gc(struct nf_flowtable *flow_table,
-			      const struct flow_offload *flow)
+			      struct flow_offload *flow)
 {
+	if (flow->type == NF_FLOW_OFFLOAD_ROUTE &&
+	    !test_bit(NF_FLOW_TEARDOWN, &flow->flags) &&
+	    nf_flow_src_mac_changed(flow))
+		return true;
+
 	return flow_table->type->gc && flow_table->type->gc(flow);
 }
 
diff --git a/net/netfilter/nf_flow_table_path.c b/net/netfilter/nf_flow_table_path.c
index 4ca6e09c7f8e..1404c68f33fc 100644
--- a/net/netfilter/nf_flow_table_path.c
+++ b/net/netfilter/nf_flow_table_path.c
@@ -84,6 +84,7 @@ static int nft_dev_fill_forward_path(const struct dst_entry *dst_cache,
 
 struct nft_forward_info {
 	const struct net_device *dev;
+	const struct net_device *src_dev;
 	struct id {
 		__u16	id;
 		__be16	proto;
@@ -93,7 +94,6 @@ struct nft_forward_info {
 	struct dst_entry *tun_dst;
 	u8 num_tuns;
 	u8 ingress_vlans;
-	u8 h_source[ETH_ALEN];
 	u8 h_dest[ETH_ALEN];
 	bool needs_gso_segment;
 	enum flow_offload_xmit_type xmit_type;
@@ -113,6 +113,12 @@ static int nft_dev_path_info(struct net_device_path_stack *stack,
 
 	for (i = 0; i < stack->num_paths; i++) {
 		path = &stack->path[i];
+		/* The first Ethernet device supplies the source MAC. A tunnel
+		 * stores its local IP address in dev_addr instead.
+		 */
+		if (!info->src_dev && path->dev->type == ARPHRD_ETHER)
+			info->src_dev = path->dev;
+
 		switch (path->type) {
 		case DEV_PATH_ETHERNET:
 		case DEV_PATH_IEEE80211:
@@ -121,13 +127,6 @@ static int nft_dev_path_info(struct net_device_path_stack *stack,
 		case DEV_PATH_PPPOE:
 		case DEV_PATH_TUN:
 			info->dev = path->dev;
-			/* A tunnel device has no Ethernet address: its dev_addr
-			 * is the tunnel local IP address. Take h_source from the
-			 * real link-layer device further down the path.
-			 */
-			if (path->type != DEV_PATH_TUN &&
-			    is_zero_ether_addr(info->h_source))
-				memcpy(info->h_source, path->dev->dev_addr, ETH_ALEN);
 
 			if (path->type == DEV_PATH_ETHERNET ||
 			    path->type == DEV_PATH_IEEE80211 ||
@@ -162,9 +161,6 @@ static int nft_dev_path_info(struct net_device_path_stack *stack,
 			}
 			break;
 		case DEV_PATH_BRIDGE:
-			if (is_zero_ether_addr(info->h_source))
-				memcpy(info->h_source, path->dev->dev_addr, ETH_ALEN);
-
 			switch (path->bridge.vlan_mode) {
 			case DEV_PATH_BR_VLAN_UNTAG_HW:
 				if (info->num_encaps == 0)
@@ -203,6 +199,12 @@ static int nft_dev_path_info(struct net_device_path_stack *stack,
 	if (!nft_flowtable_find_dev(info->dev, ft))
 		goto err_out;
 
+	/* GC resolves the source ifindex in the flow's namespace. */
+	if (info->xmit_type == FLOW_OFFLOAD_XMIT_DIRECT &&
+	    (!nft_is_valid_ether_device(info->src_dev) ||
+	     !net_eq(dev_net_rcu(info->src_dev), read_pnet(&ft->data.net))))
+		goto err_out;
+
 	return 0;
 err_out:
 	dev_fill_forward_path_release(stack);
@@ -265,7 +267,8 @@ static int nft_dev_forward_path(const struct nft_pktinfo *pkt,
 	route->tuple[!dir].in.ingress_vlans = info.ingress_vlans;
 
 	if (info.xmit_type == FLOW_OFFLOAD_XMIT_DIRECT) {
-		memcpy(route->tuple[dir].out.h_source, info.h_source, ETH_ALEN);
+		route->tuple[dir].out.src_ifindex = info.src_dev->ifindex;
+		ether_addr_copy(route->tuple[dir].out.h_source, info.src_dev->dev_addr);
 		memcpy(route->tuple[dir].out.h_dest, info.h_dest, ETH_ALEN);
 		route->tuple[dir].xmit_type = info.xmit_type;
 	}
diff --git a/net/netfilter/nf_tables_api.c b/net/netfilter/nf_tables_api.c
index 8b94b5e7dbdb..cb8a824bb3d9 100644
--- a/net/netfilter/nf_tables_api.c
+++ b/net/netfilter/nf_tables_api.c
@@ -13,6 +13,7 @@
 #include <linux/vmalloc.h>
 #include <linux/rhashtable.h>
 #include <linux/audit.h>
+#include <linux/atomic.h>
 #include <linux/netfilter.h>
 #include <linux/netfilter_ipv4.h>
 #include <linux/netfilter/nfnetlink.h>
@@ -9894,6 +9895,13 @@ static int nf_tables_flowtable_event(struct notifier_block *this,
 	int ret = NOTIFY_DONE;
 	struct net *net;
 
+#if IS_ENABLED(CONFIG_NF_FLOW_TABLE)
+	/* Publish the address change without waiting for GC from a
+	 * potentially reclaim-capable workqueue.
+	 */
+	if (event == NETDEV_CHANGEADDR || event == NETDEV_UNREGISTER)
+		atomic_inc_return_release(&dev_net(dev)->ft.src_genid);
+#endif
 	if (event != NETDEV_REGISTER &&
 	    event != NETDEV_UNREGISTER &&
 	    event != NETDEV_CHANGENAME)
diff --git a/net/netfilter/nft_flow_offload.c b/net/netfilter/nft_flow_offload.c
index 530e20c7fd45..ee62ce1dd886 100644
--- a/net/netfilter/nft_flow_offload.c
+++ b/net/netfilter/nft_flow_offload.c
@@ -1,4 +1,5 @@
 // SPDX-License-Identifier: GPL-2.0-only
+#include <linux/atomic.h>
 #include <linux/etherdevice.h>
 #include <linux/kernel.h>
 #include <linux/module.h>
@@ -64,6 +65,7 @@ static void nft_flow_offload_eval(const struct nft_expr *expr,
 	struct flow_offload *flow;
 	enum ip_conntrack_dir dir;
 	struct nf_conn *ct;
+	u32 src_genid;
 	int ret;
 
 	if (nft_flow_offload_skip(pkt->skb, nft_pf(pkt)))
@@ -110,6 +112,10 @@ static void nft_flow_offload_eval(const struct nft_expr *expr,
 	if (test_and_set_bit(IPS_OFFLOAD_BIT, &ct->status))
 		goto out;
 
+	/* Sample before resolving either path. A concurrent change must
+	 * be visible to GC even if the flow is inserted after the event.
+	 */
+	src_genid = atomic_read_acquire(&nf_ct_net(ct)->ft.src_genid);
 	dir = CTINFO2DIR(ctinfo);
 	if (nft_flow_route(pkt, ct, &route, dir, priv->flowtable) < 0)
 		goto err_flow_route;
@@ -118,6 +124,7 @@ static void nft_flow_offload_eval(const struct nft_expr *expr,
 	if (!flow)
 		goto err_flow_alloc;
 
+	flow->src_genid = src_genid;
 	flow_offload_route_init(flow, &route);
 	if (tcph)
 		flow_offload_ct_tcp(ct);

-- 
2.53.0

