From: ehb beh <github@couchlock.de>
Date: Mon, 28 Dec 2026 12:00:05 +0100
Subject: [PATCH net] net: dsa: keep hw-tc-offload on while a port has rules
 in hardware
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-offload-off-v1-1-034ee45b9919@couchlock.de>
X-B4-Tracking: v=1; b=H4sIADRBMmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3fy0tJz8xBQQrQsSSTRONDM0TzNXAuooKEpNy6wAmxatlJdaohQ
 LESwuTcpKTS4BmaNUWwsAoi+JOXQAAAA=
X-Change-ID: 20261228-offload-off-6122a3a617f7
To: Andrew Lunn <andrew@lunn.ch>, Vladimir Oltean <olteanv@gmail.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Russell King <linux@armlinux.org.uk>, Jiri Pirko <jiri@resnulli.us>
Cc: netdev@vger.kernel.org, ehb beh <github@couchlock.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798455604; l=7412;
 i=github@couchlock.de; s=20261228; h=from:subject:message-id;
 bh=JsOiQv9xMAEe9FPt9yryCdiongwSonlYYLRaoQ73dFk=;
 b=x9K+bmXzNqRSwfpw2e/kvHgMVSweiPpQDUL+QnT8zhXuJYtZqnamtYDtnzIbqo5/0oBhJHOmd
 8Z6+/Nl0CEsDaf9ijarXYT919m8iBcEDQP0OJDzCGfQVkoRoAOBk2hn
X-Developer-Key: i=github@couchlock.de; a=ed25519;
 pk=WhcGlZXwrzHFs3vCOV8oM73KgaJpg2VlYLcJf3S+2MA=
X-Endpoint-Received: by B4 Relay for github@couchlock.de/20261228 with auth_id=2026
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With "ethtool -K <port> hw-tc-offload off" the tc block callback turns
down every command. That is right for a new rule. But a rule that was
offloaded before stays in the hardware when it is deleted, or replaced by
one without skip_sw: tc forgets it, the driver never hears of it, and the
switch goes on dropping, redirecting or mirroring frames until it is reset.
After

  tc qdisc add dev lan1 clsact
  tc filter add dev lan1 ingress protocol ip flower skip_sw \
          dst_ip 203.0.113.215 action drop
  ethtool -K lan1 hw-tc-offload off
  tc filter del dev lan1 ingress

frames to that address are still dropped, and nothing in tc shows why. A
rule of an nft chain with "flags offload" cannot be deleted at all then.

Refuse to turn the feature off while the port has rules in hardware, as
mlxsw, mlx5, i40e and others do. The rules have to be deleted first; the
kernel log says so. DSA knows the matchall rules of a port already. Store
the cookies of the flower rules as well, in an xarray, as that has its own
lock and nft calls in without the rtnl lock.

To let the deletion through instead is not enough: "nft replace rule"
deletes the old rule, has the new one refused, and cannot put the old one
back, which ends in the WARN_ON_ONCE() of nft_flow_rule_offload_abort().

Tested on a D-Link DGS-1210-10P (RTL8380M) with the 6.18 kernel of OpenWrt
and its DSA driver, which is not in the tree: without this patch none of 5
frames to that address arrives after the rule has been deleted. With it
ethtool reports that the feature stays on, and after the deletion all 5
arrive. Tested on net in User Mode Linux with flower, mirred and police
from tc and with an nft chain. dsa_loop was given tc callbacks for that,
which log each call: without this patch the driver is not told about the
deletion, with it the feature stays on and the driver is told. Not tested
on hardware with a driver from the tree. No selftests were run.

An AI coding assistant (Claude Code with Claude Opus 5.6) was used for
this work: it found the bug by reading the code, wrote the change, the
tests and the first version of this changelog, and ran the tests, also on
my switch. An AI model (Gemini Neon) found the nft case in review of an
earlier version. I reviewed the change, the results and this text.

Fixes: 44ae12a768b7 ("net: sched: move the can_offload check from binding phase to rule insertion phase")
Signed-off-by: ehb beh <github@couchlock.de>
---
nfp had the same bug, fixed in the same way in d692403e5cf8 ("nfp: forbid
disabling hw-tc-offload on representors while offload active"): "All
netdevs which can accept TC offloads must implement .ndo_set_features()."

Things to know. The first two are the same with the other drivers that
refuse:
- The request stays in wanted_features. ethtool over netlink does nothing
  when the same one comes again, so after the rules are gone the feature
  has to be turned on and then off. Until then a change of another feature
  of the port fails as well.
- nft adds a rule without the rtnl lock. One that is added at the very
  moment the feature is turned off can still end up in the hardware with
  the feature off.
- Offloaded qdiscs (TBF, ETS, RED) check the feature in the same way and
  are not covered here.

checkpatch.pl --strict without findings, x86_64 allmodconfig and
allyesconfig of net/dsa with W=1 without warnings.

Test script for the switch:
https://github.com/ehb/openwrt-realtek-agent/blob/main/tests/tc-offload-off.sh
Cases 3 and 4a fail without the patch.
---
 net/dsa/user.c | 38 +++++++++++++++++++++++++++++++++++++-
 net/dsa/user.h |  4 ++++
 2 files changed, 41 insertions(+), 1 deletion(-)

diff --git a/net/dsa/user.c b/net/dsa/user.c
index d4c855271e9c..9a2156313b93 100644
--- a/net/dsa/user.c
+++ b/net/dsa/user.c
@@ -1593,13 +1593,24 @@ static int dsa_user_add_cls_flower(struct net_device *dev,
 				   bool ingress)
 {
 	struct dsa_port *dp = dsa_user_to_port(dev);
+	struct dsa_user_priv *p = netdev_priv(dev);
 	struct dsa_switch *ds = dp->ds;
 	int port = dp->index;
+	int err;
 
 	if (!ds->ops->cls_flower_add)
 		return -EOPNOTSUPP;
 
-	return ds->ops->cls_flower_add(ds, port, cls, ingress);
+	err = xa_err(xa_store(&p->flower_rules[ingress], cls->cookie,
+			      xa_mk_value(0), GFP_KERNEL));
+	if (err)
+		return err;
+
+	err = ds->ops->cls_flower_add(ds, port, cls, ingress);
+	if (err)
+		xa_erase(&p->flower_rules[ingress], cls->cookie);
+
+	return err;
 }
 
 static int dsa_user_del_cls_flower(struct net_device *dev,
@@ -1607,12 +1618,15 @@ static int dsa_user_del_cls_flower(struct net_device *dev,
 				   bool ingress)
 {
 	struct dsa_port *dp = dsa_user_to_port(dev);
+	struct dsa_user_priv *p = netdev_priv(dev);
 	struct dsa_switch *ds = dp->ds;
 	int port = dp->index;
 
 	if (!ds->ops->cls_flower_del)
 		return -EOPNOTSUPP;
 
+	xa_erase(&p->flower_rules[ingress], cls->cookie);
+
 	return ds->ops->cls_flower_del(ds, port, cls, ingress);
 }
 
@@ -1676,6 +1690,23 @@ static int dsa_user_setup_tc_block_cb_eg(enum tc_setup_type type,
 	return dsa_user_setup_tc_block_cb(type, type_data, cb_priv, false);
 }
 
+static int dsa_user_set_features(struct net_device *dev,
+				 netdev_features_t features)
+{
+	struct dsa_user_priv *p = netdev_priv(dev);
+
+	if (!(dev->features & ~features & NETIF_F_HW_TC))
+		return 0;
+
+	if (list_empty(&p->mall_tc_list) && xa_empty(&p->flower_rules[0]) &&
+	    xa_empty(&p->flower_rules[1]))
+		return 0;
+
+	netdev_err(dev, "Active offloaded tc filters, can't turn hw_tc_offload off\n");
+
+	return -EBUSY;
+}
+
 static LIST_HEAD(dsa_user_block_cb_list);
 
 static int dsa_user_setup_tc_block(struct net_device *dev,
@@ -2598,6 +2629,7 @@ static const struct net_device_ops dsa_user_netdev_ops = {
 	.ndo_netpoll_cleanup	= dsa_user_netpoll_cleanup,
 	.ndo_poll_controller	= dsa_user_poll_controller,
 #endif
+	.ndo_set_features	= dsa_user_set_features,
 	.ndo_setup_tc		= dsa_user_setup_tc,
 	.ndo_get_stats64	= dsa_user_get_stats64,
 	.ndo_vlan_rx_add_vid	= dsa_user_vlan_rx_add_vid,
@@ -2813,6 +2845,8 @@ int dsa_user_create(struct dsa_port *port)
 
 	p->dp = port;
 	INIT_LIST_HEAD(&p->mall_tc_list);
+	xa_init(&p->flower_rules[0]);
+	xa_init(&p->flower_rules[1]);
 	port->user = user_dev;
 	dsa_user_setup_tagger(user_dev);
 
@@ -2889,6 +2923,8 @@ void dsa_user_destroy(struct net_device *user_dev)
 
 	dsa_port_phylink_destroy(dp);
 	gro_cells_destroy(&p->gcells);
+	xa_destroy(&p->flower_rules[0]);
+	xa_destroy(&p->flower_rules[1]);
 	free_netdev(user_dev);
 }
 
diff --git a/net/dsa/user.h b/net/dsa/user.h
index 016884bead3c..3ac2e8a671b6 100644
--- a/net/dsa/user.h
+++ b/net/dsa/user.h
@@ -8,6 +8,7 @@
 #include <linux/list.h>
 #include <linux/netpoll.h>
 #include <linux/types.h>
+#include <linux/xarray.h>
 #include <net/dsa.h>
 #include <net/gro_cells.h>
 
@@ -33,6 +34,9 @@ struct dsa_user_priv {
 
 	/* TC context */
 	struct list_head	mall_tc_list;
+
+	/* Cookies of the flower rules in hardware, egress and ingress */
+	struct xarray		flower_rules[2];
 };
 
 void dsa_user_mii_bus_init(struct dsa_switch *ds);

---
base-commit: 38541e1876059ae879107224d2e9e86d11bb7504
change-id: 20261228-offload-off-6122a3a617f7

Best regards,
--  
ehb beh <github@couchlock.de>

