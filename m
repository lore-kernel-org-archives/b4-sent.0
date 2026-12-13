From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sun, 13 Dec 2026 00:18:02 +0000
Subject: [PATCH RFC net-next v5 6/6] net: ethernet: mtk_eth_soc: report
 MT7620 CPU GDM1 statistics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mt7620-ethernet-rfc-20261208-v5-6-a301d5ab45d2@gmail.com>
References: <20261213-mt7620-ethernet-rfc-20261208-v5-0-a301d5ab45d2@gmail.com>
In-Reply-To: <20261213-mt7620-ethernet-rfc-20261208-v5-0-a301d5ab45d2@gmail.com>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Russell King <linux@armlinux.org.uk>, Sean Wang <sean.wang@mediatek.com>
Cc: netdev@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, 
 Nelson Chang <nelson.chang@mediatek.com>, Ho Jie Feng <hjf3108@gmail.com>, 
 Alex Guo <alexguo1023@gmail.com>, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797121085; l=9187;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=/raCTAFuty55G4v1bblXhrDRk/TIWR2T2H+ThPoa4vk=;
 b=vY0pKoz6HlJ05obsIby+Y/WmQpWSpGDLCI1rzZaHbbDgI/B1jvfRvRX+CtXagEg2fw1yaursT
 H7rO/3taKy0AJ2C9Wz8d+a80Hd7SnEsqRYwkjb9axfwLKYuihEM9AaV
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Read the CPU GDM1 clear-on-read counters while the conduit is up.
Accumulate the 32-bit samples in the existing 64-bit hardware stats.
Drain the counters after stopping PDMA and before a forced reset.
Readers use the cached totals, including while the interface is down.

Report good frames and FCS errors through the ethtool MAC group. Add
receive errors, collisions and aborts to the standard link statistics
while keeping their software traffic and watchdog counts.

GDM1 counts packets with a bad IP, TCP or UDP checksum and forwards
them to the stack. Report that device-wide count as rx-csum-bad via
the netdev family. There is no per-queue breakdown.

The good-byte counter does not specify IEEE data-and-padding octets.
The flow-control counter does not distinguish PAUSE from other control
frames in the register description. Leave those counters unexported.

Link: https://w.electrodragon.com/w/images/5/51/MT7620_ProgrammingGuide_20121101.pdf
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 120 +++++++++++++++++++++++++---
 drivers/net/ethernet/mediatek/mtk_eth_soc.h |   1 +
 2 files changed, 109 insertions(+), 12 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 1218fdfcd66e..02061c9cee73 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -27,6 +27,7 @@
 #include <net/dsa.h>
 #include <net/dst_metadata.h>
 #include <net/netdev_lock.h>
+#include <net/netdev_queues.h>
 #include <net/page_pool/helpers.h>
 #include <linux/genalloc.h>
 
@@ -1164,15 +1165,21 @@ void mtk_stats_update_mac(struct mtk_mac *mac)
 	struct mtk_hw_stats *hw_stats = mac->hw_stats;
 	struct mtk_eth *eth = mac->hw;
 
-	/* MT7620 uses a different MIB layout. The conduit keeps software
-	 * netdev counters.
-	 */
-	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
-		return;
-
 	u64_stats_update_begin(&hw_stats->syncp);
 
-	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628)) {
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		u32 base = eth->soc->reg_map->gdm1_cnt;
+
+		hw_stats->tx_packets += mtk_r32(eth, base + 0x04);
+		hw_stats->tx_skip += mtk_r32(eth, base + 0x08);
+		hw_stats->tx_collisions += mtk_r32(eth, base + 0x0c);
+		hw_stats->rx_packets += mtk_r32(eth, base + 0x24);
+		hw_stats->rx_overflow += mtk_r32(eth, base + 0x28);
+		hw_stats->rx_fcs_errors += mtk_r32(eth, base + 0x2c);
+		hw_stats->rx_short_errors += mtk_r32(eth, base + 0x30);
+		hw_stats->rx_long_errors += mtk_r32(eth, base + 0x34);
+		hw_stats->rx_checksum_errors += mtk_r32(eth, base + 0x38);
+	} else if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628)) {
 		hw_stats->tx_packets += mtk_r32(mac->hw, MT7628_SDM_TPCNT);
 		hw_stats->tx_bytes += mtk_r32(mac->hw, MT7628_SDM_TBCNT);
 		hw_stats->rx_packets += mtk_r32(mac->hw, MT7628_SDM_RPCNT);
@@ -1247,6 +1254,25 @@ static void mtk_stats_update(struct mtk_eth *eth)
 	}
 }
 
+static void mt7620_stats_read(struct mtk_eth *eth)
+{
+	struct mtk_mac *mac = eth->mac[0];
+
+	spin_lock_bh(&mac->hw_stats->stats_lock);
+	mtk_stats_update_mac(mac);
+	spin_unlock_bh(&mac->hw_stats->stats_lock);
+}
+
+static void mt7620_stats_poll(struct work_struct *work)
+{
+	struct delayed_work *dw = to_delayed_work(work);
+	struct mtk_eth *eth = container_of(dw, struct mtk_eth,
+					   mt7620_stats_work);
+
+	mt7620_stats_read(eth);
+	schedule_delayed_work(&eth->mt7620_stats_work, HZ);
+}
+
 static void mtk_get_stats64(struct net_device *dev,
 			    struct rtnl_link_stats64 *storage)
 {
@@ -1255,7 +1281,24 @@ static void mtk_get_stats64(struct net_device *dev,
 	unsigned int start;
 
 	if (MTK_HAS_CAPS(mac->hw->soc->caps, MTK_SOC_MT7620)) {
+		u64 checksum_errors;
+
 		dev_get_tstats64(dev, storage);
+		do {
+			start = u64_stats_fetch_begin(&hw_stats->syncp);
+			checksum_errors = hw_stats->rx_checksum_errors;
+			storage->collisions = hw_stats->tx_collisions;
+			storage->tx_aborted_errors = hw_stats->tx_skip;
+			storage->rx_over_errors = hw_stats->rx_overflow;
+			storage->rx_crc_errors = hw_stats->rx_fcs_errors;
+			storage->rx_length_errors = hw_stats->rx_short_errors +
+						    hw_stats->rx_long_errors;
+		} while (u64_stats_fetch_retry(&hw_stats->syncp, start));
+		storage->tx_errors += storage->tx_aborted_errors;
+		storage->rx_errors += checksum_errors +
+				      storage->rx_over_errors +
+				      storage->rx_crc_errors +
+				      storage->rx_length_errors;
 		return;
 	}
 
@@ -3813,8 +3856,12 @@ static int mtk_open(struct net_device *dev)
 	phylink_start(mac->phylink);
 	netif_tx_start_all_queues(dev);
 
-	if (mtk_is_netsys_v2_or_greater(eth) ||
-	    MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		schedule_delayed_work(&eth->mt7620_stats_work, HZ);
+		return 0;
+	}
+
+	if (mtk_is_netsys_v2_or_greater(eth))
 		return 0;
 
 	if (mtk_uses_dsa(dev) && !eth->prog) {
@@ -3869,7 +3916,10 @@ static bool mtk_stop_dma(struct mtk_eth *eth, u32 glo_cfg)
 		break;
 	}
 	if (i == 10 && MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
-		int err = mt7620_reset_fe(eth);
+		int err;
+
+		mt7620_stats_read(eth);
+		err = mt7620_reset_fe(eth);
 
 		if (err) {
 			dev_err(eth->dev, "PDMA reset failed: %d\n", err);
@@ -3902,6 +3952,9 @@ static int mtk_stop(struct net_device *dev)
 	if (!refcount_dec_and_test(&eth->dma_refcnt))
 		return 0;
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+		cancel_delayed_work_sync(&eth->mt7620_stats_work);
+
 	for (i = 0; i < MTK_MAX_DEVS; i++)
 		mtk_gdm_config(eth, i, MTK_GDMA_DROP_ALL);
 
@@ -3915,8 +3968,11 @@ static int mtk_stop(struct net_device *dev)
 
 	if (MTK_HAS_CAPS(eth->soc->caps, MTK_QDMA))
 		mtk_stop_dma(eth, eth->soc->reg_map->qdma.glo_cfg);
-	if (mtk_stop_dma(eth, eth->soc->reg_map->pdma.glo_cfg))
+	if (mtk_stop_dma(eth, eth->soc->reg_map->pdma.glo_cfg)) {
+		if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+			mt7620_stats_read(eth);
 		mtk_dma_free(eth);
+	}
 
 	for (i = 0; i < ARRAY_SIZE(eth->ppe); i++)
 		mtk_ppe_stop(eth->ppe[i]);
@@ -4995,7 +5051,44 @@ static u16 mtk_select_queue(struct net_device *dev, struct sk_buff *skb,
 	return queue;
 }
 
+static void mt7620_get_base_stats(struct net_device *dev,
+				  struct netdev_queue_stats_rx *rx,
+				  struct netdev_queue_stats_tx *tx)
+{
+	struct mtk_mac *mac = netdev_priv(dev);
+	struct mtk_hw_stats *hw = mac->hw_stats;
+	unsigned int start;
+
+	do {
+		start = u64_stats_fetch_begin(&hw->syncp);
+		rx->csum_bad = hw->rx_checksum_errors;
+	} while (u64_stats_fetch_retry(&hw->syncp, start));
+}
+
+static const struct netdev_stat_ops mt7620_stat_ops = {
+	.get_base_stats	= mt7620_get_base_stats,
+};
+
+static void mt7620_get_eth_mac_stats(struct net_device *dev,
+				     struct ethtool_eth_mac_stats *stats)
+{
+	struct mtk_mac *mac = netdev_priv(dev);
+	struct mtk_hw_stats *hw = mac->hw_stats;
+	unsigned int start;
+
+	if (stats->src == ETHTOOL_MAC_STATS_SRC_PMAC)
+		return;
+
+	do {
+		start = u64_stats_fetch_begin(&hw->syncp);
+		stats->FramesTransmittedOK = hw->tx_packets;
+		stats->FramesReceivedOK = hw->rx_packets;
+		stats->FrameCheckSequenceErrors = hw->rx_fcs_errors;
+	} while (u64_stats_fetch_retry(&hw->syncp, start));
+}
+
 static const struct ethtool_ops mt7620_ethtool_ops = {
+	.get_eth_mac_stats	= mt7620_get_eth_mac_stats,
 	.get_link_ksettings	= mtk_get_link_ksettings,
 	.get_drvinfo		= mtk_get_drvinfo,
 	.get_msglevel		= mtk_get_msglevel,
@@ -5223,8 +5316,10 @@ static int mtk_add_mac(struct mtk_eth *eth, struct device_node *np)
 	mac->phylink = phylink;
 
 	SET_NETDEV_DEV(eth->netdev[id], eth->dev);
-	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
 		eth->netdev[id]->pcpu_stat_type = NETDEV_PCPU_STAT_TSTATS;
+		eth->netdev[id]->stat_ops = &mt7620_stat_ops;
+	}
 	eth->netdev[id]->watchdog_timeo = 5 * HZ;
 	eth->netdev[id]->netdev_ops = &mtk_netdev_ops;
 	eth->netdev[id]->base_addr = (unsigned long)eth->base;
@@ -5399,6 +5494,7 @@ static int mtk_probe(struct platform_device *pdev)
 	eth->rx_dim.mode = DIM_CQ_PERIOD_MODE_START_FROM_EQE;
 	INIT_WORK(&eth->rx_dim.work, mtk_dim_rx);
 	INIT_DELAYED_WORK(&eth->reset.monitor_work, mtk_hw_reset_monitor_work);
+	INIT_DELAYED_WORK(&eth->mt7620_stats_work, mt7620_stats_poll);
 
 	eth->tx_dim.mode = DIM_CQ_PERIOD_MODE_START_FROM_EQE;
 	INIT_WORK(&eth->tx_dim.work, mtk_dim_tx);
diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.h b/drivers/net/ethernet/mediatek/mtk_eth_soc.h
index ec1dfea10905..8b2c4b824c80 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.h
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.h
@@ -1328,6 +1328,7 @@ struct mtk_eth {
 	struct clk			*clks[MTK_CLK_MAX];
 	struct reset_control		*rst_fe;
 	bool				fe_reset_pending;
+	struct delayed_work		mt7620_stats_work;
 
 	struct mii_bus			*mii_bus;
 	unsigned int			mdc_divider;

-- 
2.53.0

