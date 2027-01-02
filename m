From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sat, 02 Jan 2027 09:59:45 +0000
Subject: [PATCH net v2 1/3] net: ethernet: mtk_eth_soc: remove offloaded
 flows when their block is unbound
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mtk-ppe-flow-fixes-v2-1-f1dba0cd65bf@gmail.com>
References: <20270102-mtk-ppe-flow-fixes-v2-0-f1dba0cd65bf@gmail.com>
In-Reply-To: <20270102-mtk-ppe-flow-fixes-v2-0-f1dba0cd65bf@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Pablo Neira Ayuso <pablo@netfilter.org>
Cc: Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 netfilter-devel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798883987; l=13259;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=uuvbwZy4c5hAMZgEBKqW7hNodJvv1a7gm52BDWii/l4=;
 b=WyshNbyoAJZKRz8xLBSl594rMv5Bu5g8OXMORNBXo4/D9eKtpAU7ZrSAQyETjtJBT59Ov4C53
 DIjumhJSXuYA1cSOoEySxBB2I47JmOBjQZLpgYx7Y/UxDNqsRvVkWl3
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a netfilter flowtable with hardware offload is deleted, or the
ruleset is flushed, the flow block is unbound from the device before
the flows are torn down. Once the callback is gone the driver is never
asked to destroy them, so the PPE keeps forwarding the flows from its
own table and the entries stay in the driver's cookie table.

The cookie is the address of the flow tuple, which the allocator hands
out again. A new flow that gets the cookie of a stale entry is rejected
with -EEXIST and stays on the software path.

On a Zbtlink Z8102AX (MT7981), 40 re-creations of the flowtable under
16 bidirectional flows leave 32 bound entries with no flowtable present
and 130 entries in the cookie table, and 40 more leave 60 and 192. New
TCP streams on a gigabit link then run at 178 to 189 Mbit/s. The same is
seen on MT7620 with an out-of-tree PPE port of this driver.

Keep a list of the flows that each block callback installed, and remove
what is left on it when the callback is released. At that point the
core can no longer reach the callback, and for a tc block the filters
have already been destroyed through it, so the tc offload counters stay
correct. WED registers its own callback and can own flows too, so do
the same there. Until now it freed its private data on unbind, before
tc replays the destroy commands.

The release can run after mtk_remove() has switched the clocks off,
because the netdevs are unregistered later. Do not access the PPE
registers then. mtk_ppe_stop() has already invalidated the table.

If a flowtable keeps some of this driver's devices and drops the one
whose callback installed the flows, those flows are removed too and
fall back to software.

With the change both counts are 0 after the same test and the streams
run at 939 to 941 Mbit/s. A tc flower rule on a block shared by two
ports loses in_hw when either port leaves the block, and the driver can
be unbound with live flows. The WED part is only compile-tested.

This change was written with Claude (claude-fable-5-2, claude-opus-5-6).

Fixes: 502e84e2382d ("net: ethernet: mtk_eth_soc: add flow offloading support")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.h     |  14 ++-
 drivers/net/ethernet/mediatek/mtk_ppe.c         |   4 +
 drivers/net/ethernet/mediatek/mtk_ppe.h         |   1 +
 drivers/net/ethernet/mediatek/mtk_ppe_offload.c | 108 ++++++++++++++++++------
 drivers/net/ethernet/mediatek/mtk_wed.c         |  21 +++--
 5 files changed, 111 insertions(+), 37 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.h b/drivers/net/ethernet/mediatek/mtk_eth_soc.h
index 88a9b3b23bea..4db4f7e63197 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.h
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.h
@@ -1512,8 +1512,18 @@ int mtk_gmac_rgmii_path_setup(struct mtk_eth *eth, int mac_id);
 int mtk_eth_offload_init(struct mtk_eth *eth, u8 id);
 int mtk_eth_setup_tc(struct net_device *dev, enum tc_setup_type type,
 		     void *type_data);
-int mtk_flow_offload_cmd(struct mtk_eth *eth, struct flow_cls_offload *cls,
-			 int ppe_index);
+
+/* Embedded in the private data of a flow block callback. Tracks the flows
+ * which that callback installed.
+ */
+struct mtk_flow_block {
+	struct mtk_eth *eth;
+	struct hlist_head flows;
+};
+
+int mtk_flow_offload_cmd(struct mtk_flow_block *block,
+			 struct flow_cls_offload *cls, int ppe_index);
+void mtk_flow_block_purge(struct mtk_flow_block *block);
 void mtk_flow_offload_cleanup(struct mtk_eth *eth, struct list_head *list);
 void mtk_eth_set_dma_device(struct mtk_eth *eth, struct device *dma_dev);
 
diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.c b/drivers/net/ethernet/mediatek/mtk_ppe.c
index c60aac7fcf03..59814a22bd66 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.c
@@ -129,6 +129,10 @@ static int mtk_mib_entry_read(struct mtk_ppe *ppe, u16 index, u64 *bytes, u64 *p
 
 static void mtk_ppe_cache_clear(struct mtk_ppe *ppe)
 {
+	/* On driver removal flows can go away after the clocks are off. */
+	if (!test_bit(MTK_HW_INIT, &ppe->eth->state))
+		return;
+
 	ppe_set(ppe, MTK_PPE_CACHE_CTL, MTK_PPE_CACHE_CTL_CLEAR);
 	ppe_clear(ppe, MTK_PPE_CACHE_CTL, MTK_PPE_CACHE_CTL_CLEAR);
 }
diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.h b/drivers/net/ethernet/mediatek/mtk_ppe.h
index ba85e39a155b..1e0abdca1c99 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.h
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.h
@@ -304,6 +304,7 @@ struct mtk_flow_entry {
 		} l2_data;
 	};
 	struct rhash_head node;
+	struct hlist_node block_node;
 	unsigned long cookie;
 };
 
diff --git a/drivers/net/ethernet/mediatek/mtk_ppe_offload.c b/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
index 816fd1cfdc1e..2afc59251f49 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
@@ -273,11 +273,12 @@ mtk_flow_is_valid_idev(const struct mtk_eth *eth, const struct net_device *idev)
 }
 
 static int
-mtk_flow_offload_replace(struct mtk_eth *eth, struct flow_cls_offload *f,
-			 int ppe_index)
+mtk_flow_offload_replace(struct mtk_flow_block *block,
+			 struct flow_cls_offload *f, int ppe_index)
 {
 	struct flow_rule *rule = flow_cls_offload_flow_rule(f);
 	struct net_device *idev = NULL, *odev = NULL;
+	struct mtk_eth *eth = block->eth;
 	struct flow_action_entry *act;
 	struct mtk_flow_data data = {};
 	struct mtk_foe_entry foe;
@@ -515,6 +516,8 @@ mtk_flow_offload_replace(struct mtk_eth *eth, struct flow_cls_offload *f,
 	if (err < 0)
 		goto clear;
 
+	hlist_add_head(&entry->block_node, &block->flows);
+
 	return 0;
 
 clear:
@@ -527,23 +530,42 @@ mtk_flow_offload_replace(struct mtk_eth *eth, struct flow_cls_offload *f,
 }
 
 static void
-mtk_flow_offload_update_stats(struct mtk_eth *eth, struct flow_cls_offload *f,
+mtk_flow_offload_update_stats(struct mtk_eth *eth, struct flow_stats *stats,
 			      struct mtk_flow_entry *entry)
 {
 	struct mtk_foe_accounting diff;
 	u32 idle;
 
+	/* On driver removal the clocks go off before the flows are gone. */
+	if (!test_bit(MTK_HW_INIT, &eth->state))
+		return;
+
 	idle = mtk_foe_entry_idle_time(eth->ppe[entry->ppe_index], entry);
-	f->stats.lastused = jiffies - idle * HZ;
+	stats->lastused = jiffies - idle * HZ;
 
 	if (entry->hash != 0xFFFF &&
 	    mtk_foe_entry_get_mib(eth->ppe[entry->ppe_index], entry->hash,
 				  &diff)) {
-		f->stats.pkts += diff.packets;
-		f->stats.bytes += diff.bytes;
+		stats->pkts += diff.packets;
+		stats->bytes += diff.bytes;
 	}
 }
 
+static void
+mtk_flow_offload_remove(struct mtk_eth *eth, struct flow_stats *stats,
+			struct mtk_flow_entry *entry)
+{
+	mtk_flow_offload_update_stats(eth, stats, entry);
+
+	mtk_foe_entry_clear(eth->ppe[entry->ppe_index], entry);
+	rhashtable_remove_fast(&eth->flow_table, &entry->node,
+			       mtk_flow_ht_params);
+	hlist_del(&entry->block_node);
+	if (entry->wed_index >= 0)
+		mtk_wed_flow_remove(entry->wed_index);
+	kfree(entry);
+}
+
 static int
 mtk_flow_offload_destroy(struct mtk_eth *eth, struct flow_cls_offload *f)
 {
@@ -554,14 +576,7 @@ mtk_flow_offload_destroy(struct mtk_eth *eth, struct flow_cls_offload *f)
 	if (!entry)
 		return -ENOENT;
 
-	mtk_flow_offload_update_stats(eth, f, entry);
-
-	mtk_foe_entry_clear(eth->ppe[entry->ppe_index], entry);
-	rhashtable_remove_fast(&eth->flow_table, &entry->node,
-			       mtk_flow_ht_params);
-	if (entry->wed_index >= 0)
-		mtk_wed_flow_remove(entry->wed_index);
-	kfree(entry);
+	mtk_flow_offload_remove(eth, &f->stats, entry);
 
 	return 0;
 }
@@ -576,22 +591,23 @@ mtk_flow_offload_stats(struct mtk_eth *eth, struct flow_cls_offload *f)
 	if (!entry)
 		return -ENOENT;
 
-	mtk_flow_offload_update_stats(eth, f, entry);
+	mtk_flow_offload_update_stats(eth, &f->stats, entry);
 
 	return 0;
 }
 
 static DEFINE_MUTEX(mtk_flow_offload_mutex);
 
-int mtk_flow_offload_cmd(struct mtk_eth *eth, struct flow_cls_offload *cls,
-			 int ppe_index)
+int mtk_flow_offload_cmd(struct mtk_flow_block *block,
+			 struct flow_cls_offload *cls, int ppe_index)
 {
+	struct mtk_eth *eth = block->eth;
 	int err;
 
 	mutex_lock(&mtk_flow_offload_mutex);
 	switch (cls->command) {
 	case FLOW_CLS_REPLACE:
-		err = mtk_flow_offload_replace(eth, cls, ppe_index);
+		err = mtk_flow_offload_replace(block, cls, ppe_index);
 		break;
 	case FLOW_CLS_DESTROY:
 		err = mtk_flow_offload_destroy(eth, cls);
@@ -608,24 +624,49 @@ int mtk_flow_offload_cmd(struct mtk_eth *eth, struct flow_cls_offload *cls,
 	return err;
 }
 
+/* Remove the flows that the driver was not asked to destroy. netfilter unbinds
+ * the block of a flowtable before it tears down the flows. Call this from the
+ * release callback: nothing can reach the block callback any more, and tc has
+ * already destroyed its filters.
+ */
+void mtk_flow_block_purge(struct mtk_flow_block *block)
+{
+	struct mtk_flow_entry *entry;
+	struct flow_stats stats = {};
+	struct hlist_node *tmp;
+
+	mutex_lock(&mtk_flow_offload_mutex);
+	hlist_for_each_entry_safe(entry, tmp, &block->flows, block_node)
+		mtk_flow_offload_remove(block->eth, &stats, entry);
+	mutex_unlock(&mtk_flow_offload_mutex);
+}
+
+struct mtk_eth_block_priv {
+	struct mtk_flow_block block;
+	struct net_device *dev;
+};
+
+static void mtk_eth_block_release(void *cb_priv)
+{
+	struct mtk_eth_block_priv *priv = cb_priv;
+
+	mtk_flow_block_purge(&priv->block);
+	kfree(priv);
+}
+
 static int
 mtk_eth_setup_tc_block_cb(enum tc_setup_type type, void *type_data, void *cb_priv)
 {
+	struct mtk_eth_block_priv *priv = cb_priv;
 	struct flow_cls_offload *cls = type_data;
-	struct net_device *dev = cb_priv;
-	struct mtk_mac *mac;
-	struct mtk_eth *eth;
 
-	mac = netdev_priv(dev);
-	eth = mac->hw;
-
-	if (!tc_can_offload(dev))
+	if (!tc_can_offload(priv->dev))
 		return -EOPNOTSUPP;
 
 	if (type != TC_SETUP_CLSFLOWER)
 		return -EOPNOTSUPP;
 
-	return mtk_flow_offload_cmd(eth, cls, 0);
+	return mtk_flow_offload_cmd(&priv->block, cls, 0);
 }
 
 static int
@@ -634,6 +675,7 @@ mtk_eth_setup_tc_block(struct net_device *dev, struct flow_block_offload *f)
 	struct mtk_mac *mac = netdev_priv(dev);
 	struct mtk_eth *eth = mac->hw;
 	static LIST_HEAD(block_cb_list);
+	struct mtk_eth_block_priv *priv;
 	struct flow_block_cb *block_cb;
 	flow_setup_cb_t *cb;
 
@@ -653,9 +695,19 @@ mtk_eth_setup_tc_block(struct net_device *dev, struct flow_block_offload *f)
 			flow_block_cb_incref(block_cb);
 			return 0;
 		}
-		block_cb = flow_block_cb_alloc(cb, dev, dev, NULL);
-		if (IS_ERR(block_cb))
+
+		priv = kzalloc_obj(*priv);
+		if (!priv)
+			return -ENOMEM;
+
+		priv->block.eth = eth;
+		priv->dev = dev;
+		block_cb = flow_block_cb_alloc(cb, dev, priv,
+					       mtk_eth_block_release);
+		if (IS_ERR(block_cb)) {
+			kfree(priv);
 			return PTR_ERR(block_cb);
+		}
 
 		flow_block_cb_incref(block_cb);
 		flow_block_cb_add(block_cb, f);
diff --git a/drivers/net/ethernet/mediatek/mtk_wed.c b/drivers/net/ethernet/mediatek/mtk_wed.c
index 0f215dd3d2d4..7c04906f9321 100644
--- a/drivers/net/ethernet/mediatek/mtk_wed.c
+++ b/drivers/net/ethernet/mediatek/mtk_wed.c
@@ -52,6 +52,7 @@ static struct mtk_wed_hw *hw_list[3];
 static DEFINE_MUTEX(hw_lock);
 
 struct mtk_wed_flow_block_priv {
+	struct mtk_flow_block block;
 	struct mtk_wed_hw *hw;
 	struct net_device *dev;
 };
@@ -2701,21 +2702,27 @@ void mtk_wed_flow_remove(int index)
 	mutex_unlock(&hw_lock);
 }
 
+static void mtk_wed_flow_block_release(void *cb_priv)
+{
+	struct mtk_wed_flow_block_priv *priv = cb_priv;
+
+	mtk_flow_block_purge(&priv->block);
+	kfree(priv);
+}
+
 static int
 mtk_wed_setup_tc_block_cb(enum tc_setup_type type, void *type_data, void *cb_priv)
 {
 	struct mtk_wed_flow_block_priv *priv = cb_priv;
 	struct flow_cls_offload *cls = type_data;
-	struct mtk_wed_hw *hw = NULL;
 
-	if (!priv || !tc_can_offload(priv->dev))
+	if (!tc_can_offload(priv->dev))
 		return -EOPNOTSUPP;
 
 	if (type != TC_SETUP_CLSFLOWER)
 		return -EOPNOTSUPP;
 
-	hw = priv->hw;
-	return mtk_flow_offload_cmd(hw->eth, cls, hw->index);
+	return mtk_flow_offload_cmd(&priv->block, cls, priv->hw->index);
 }
 
 static int
@@ -2749,9 +2756,11 @@ mtk_wed_setup_tc_block(struct mtk_wed_hw *hw, struct net_device *dev,
 		if (!priv)
 			return -ENOMEM;
 
+		priv->block.eth = eth;
 		priv->hw = hw;
 		priv->dev = dev;
-		block_cb = flow_block_cb_alloc(cb, dev, priv, NULL);
+		block_cb = flow_block_cb_alloc(cb, dev, priv,
+					       mtk_wed_flow_block_release);
 		if (IS_ERR(block_cb)) {
 			kfree(priv);
 			return PTR_ERR(block_cb);
@@ -2769,8 +2778,6 @@ mtk_wed_setup_tc_block(struct mtk_wed_hw *hw, struct net_device *dev,
 		if (!flow_block_cb_decref(block_cb)) {
 			flow_block_cb_remove(block_cb, f);
 			list_del(&block_cb->driver_list);
-			kfree(block_cb->cb_priv);
-			block_cb->cb_priv = NULL;
 		}
 		return 0;
 	default:

-- 
2.53.0

