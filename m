From: Gleb Pesin <dormancygrace@gmail.com>
Date: Fri, 11 Dec 2026 22:28:40 +0000
Subject: [PATCH RFC net-next v4 4/5] net: ethernet: mtk_eth_soc: add the
 MT7620A/N frame engine
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-mt7620-ethernet-rfc-20261208-v4-4-9c7c415f278f@gmail.com>
References: <20261211-mt7620-ethernet-rfc-20261208-v4-0-9c7c415f278f@gmail.com>
In-Reply-To: <20261211-mt7620-ethernet-rfc-20261208-v4-0-9c7c415f278f@gmail.com>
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
 linux-mediatek@lists.infradead.org, Ho Jie Feng <hjf3108@gmail.com>, 
 Alex Guo <alexguo1023@gmail.com>, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797028117; l=26037;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=oIjpqK609ybIDHH6wGUpGb0fi68Zyzht0RfubrKNdSk=;
 b=viDkhWepXfMCOSHLY2pz89N3OegeP18CM8KZyuL3m817mBo78Du6ZWHMxnd9cWRG2eW/AYCk9
 xMjQr+uyO+qBsvwKnFeHF6r/G0hFt6PovGRYljYrO3IOj0O9U9uxjeg
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT7620 frame engine uses the legacy PDMA descriptors also found on
MT7628, with a normal GDMA/CDMA path in front of the integrated gigabit
switch. It has no standalone GMAC block, no ethsys syscon and no NETSYS
error status, and its MDIO bus belongs to the switch.

Add the register map and SoC data, and keep the driver away from the
blocks that do not exist:

- The single MAC is an internal fixed link; the phylink MAC operations
  do not touch MTK_MAC_MCR() and EEE is not offered.
- The MAC address lives in the switch, so nothing is programmed here.
- The frame engine is reset through its own "fe" reset line. If DMA
  does not stop within the usual timeout, it is reset before the rings
  are released, and the state lost by that reset (interrupt moderation,
  receive length limit, checksum generation) is restored before DMA is
  started again. Retain the ring mappings if a busy engine cannot be
  reset. A later open retries the reset before replacing the rings.
- The TX watchdog queues recovery without consulting
  mtk_hw_reset_check(), because MT7620 assigns different meanings to
  that status register. The periodic NETSYS DMA monitor is not started.
- Receive uses aligned buffers with the hardware two-byte offset. RXD4
  carries no PPE reason or flow hash, and the VLAN fields in the receive
  descriptor are not an in-band DSA tag.
- The receive length limit is 2 KiB, programmed through the GDMA1
  forward configuration. The VLAN allowance of the non-jumbo mode does
  not cover S-tags, so room for two VLAN headers is reserved when the
  mode is selected.
- XDP is rejected.

Keep interface traffic statistics in software. MT7620 lacks the NETSYS
MIB block.

RX checksum offload is enabled. TX checksum offload and segmentation
depend on the silicon revision and are left disabled here. Frames are
sent with an empty destination port map, so the switch performs a normal
address lookup. The PPE, the external port 5 and hardware VLAN insertion
are not supported.

The register layout follows sections 2.18 and 2.19 of the MT7620
Programming Guide. At reset GDMA1 selects discard. Set the three-bit
destination explicitly and preserve the reserved bits. The PDMA ring
is initialized with TXD4 zero for ordinary address lookup.
The code is derived from the author's OpenWrt work for this SoC.

Link: https://github.com/openwrt/openwrt/pull/24557
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 300 +++++++++++++++++++++++++---
 drivers/net/ethernet/mediatek/mtk_eth_soc.h |   8 +
 2 files changed, 284 insertions(+), 24 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 17cd8062b2be..dc123447aac5 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -110,6 +110,35 @@ static const struct mtk_reg_map mt7628_reg_map = {
 	},
 };
 
+/* MT7620 shares the legacy PDMA layout with MT7628, but has a normal
+ * GDMA/CDMA path in front of its integrated gigabit switch.
+ */
+static const struct mtk_reg_map mt7620_reg_map = {
+	.tx_irq_mask		= 0x0a28,
+	.tx_irq_status		= 0x0a20,
+	.pdma = {
+		.rx_ptr		= 0x0900,
+		.rx_cnt_cfg	= 0x0904,
+		.pcrx_ptr	= 0x0908,
+		.glo_cfg	= 0x0a04,
+		.rst_idx	= 0x0a08,
+		.delay_irq	= 0x0a0c,
+		.irq_status	= 0x0a20,
+		.irq_mask	= 0x0a28,
+		.int_grp	= 0x0a50,
+	},
+	.gdm1_cnt		= 0x1300,
+};
+
+#define MT7620_CDMA_CSG_CFG	0x0400
+#define MT7620_GDMA1_FWD_CFG	0x0600
+#define MT7620_CDMA_CSUM_EN	GENMASK(2, 0)
+#define MT7620_GDMA_FRC_P	GENMASK(2, 0)
+#define MT7620_GDMA_STRPCRC	BIT(16)
+#define MT7620_GDMA_CSUM_EN	GENMASK(22, 20)
+#define MT7620_PDMA_BT_16DWORDS	(2 << 4)
+#define MT7620_RX_DMA_L4_VALID	BIT(23)
+
 static const struct mtk_reg_map mt7986_reg_map = {
 	.tx_irq_mask		= 0x461c,
 	.tx_irq_status		= 0x4618,
@@ -972,7 +1001,7 @@ static void rt5350_mac_link_up(struct phylink_config *config,
 {
 }
 
-/* MT76x8 (rt5350-eth) does not expose any MAC control registers */
+/* The integrated switches on MT76x8 and MT7620 own the MAC controls. */
 static const struct phylink_mac_ops rt5350_phylink_ops = {
 	.mac_config = rt5350_mac_config,
 	.mac_link_down = rt5350_mac_link_down,
@@ -1107,6 +1136,10 @@ static int mtk_set_mac_address(struct net_device *dev, void *p)
 	if (unlikely(test_bit(MTK_RESETTING, &mac->hw->state)))
 		return -EBUSY;
 
+	/* MT7620 keeps the conduit MAC in the integrated switch. */
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+		return 0;
+
 	spin_lock_bh(&mac->hw->page_lock);
 	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628)) {
 		mtk_w32(mac->hw, (macaddr[0] << 8) | macaddr[1],
@@ -1131,6 +1164,12 @@ void mtk_stats_update_mac(struct mtk_mac *mac)
 	struct mtk_hw_stats *hw_stats = mac->hw_stats;
 	struct mtk_eth *eth = mac->hw;
 
+	/* MT7620 uses a different MIB layout. The conduit keeps software
+	 * netdev counters.
+	 */
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+		return;
+
 	u64_stats_update_begin(&hw_stats->syncp);
 
 	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628)) {
@@ -1215,6 +1254,11 @@ static void mtk_get_stats64(struct net_device *dev,
 	struct mtk_hw_stats *hw_stats = mac->hw_stats;
 	unsigned int start;
 
+	if (MTK_HAS_CAPS(mac->hw->soc->caps, MTK_SOC_MT7620)) {
+		dev_get_tstats64(dev, storage);
+		return;
+	}
+
 	if (netif_running(dev) && netif_device_present(dev)) {
 		if (spin_trylock_bh(&hw_stats->stats_lock)) {
 			mtk_stats_update_mac(mac);
@@ -2269,6 +2313,8 @@ static int mtk_poll_rx(struct napi_struct *napi, int budget,
 			default:
 				break;
 			}
+		} else if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+			mac = 0;
 		} else if (!MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628) &&
 			   !(trxd.rxd4 & RX_DMA_SPECIAL_TAG)) {
 			mac = RX_DMA_GET_SPORT(trxd.rxd4) - 1;
@@ -2371,7 +2417,12 @@ static int mtk_poll_rx(struct napi_struct *napi, int budget,
 		skb->dev = netdev;
 		bytes += skb->len;
 
-		if (mtk_is_netsys_v3_or_greater(eth)) {
+		if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+			/* RXD4 has no usable flow hash with PPE disabled. */
+			reason = 0;
+			hash = 0;
+			rxdcsum = &trxd.rxd4;
+		} else if (mtk_is_netsys_v3_or_greater(eth)) {
 			reason = FIELD_GET(MTK_RXD5_PPE_CPU_REASON, trxd.rxd5);
 			hash = trxd.rxd5 & MTK_RXD5_FOE_ENTRY;
 			if (hash != MTK_RXD5_FOE_ENTRY)
@@ -2392,12 +2443,15 @@ static int mtk_poll_rx(struct napi_struct *napi, int budget,
 			skb->ip_summed = CHECKSUM_UNNECESSARY;
 		else
 			skb_checksum_none_assert(skb);
+		if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+			dev_sw_netstats_rx_add(netdev, skb->len);
 		skb->protocol = eth_type_trans(skb, netdev);
 
 		/* When using VLAN untagging in combination with DSA, the
 		 * hardware treats the MTK special tag as a VLAN and untags it.
 		 */
-		if (mtk_is_netsys_v1(eth) && (trxd.rxd2 & RX_DMA_VTAG) &&
+		if (!MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620) &&
+		    mtk_is_netsys_v1(eth) && (trxd.rxd2 & RX_DMA_VTAG) &&
 		    netdev_uses_dsa(netdev)) {
 			unsigned int port = RX_DMA_VPID(trxd.rxd3) & GENMASK(2, 0);
 
@@ -2477,6 +2531,9 @@ mtk_poll_tx_done(struct mtk_eth *eth, struct mtk_poll_state *state, u8 mac,
 	if (!dev)
 		return;
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+		dev_sw_netstats_tx_add(dev, 1, bytes);
+
 	txq = netdev_get_tx_queue(dev, skb_get_queue_mapping(skb));
 	if (state->txq == txq) {
 		state->done++;
@@ -2652,7 +2709,8 @@ static int mtk_napi_rx(struct napi_struct *napi, int budget)
 	const struct mtk_reg_map *reg_map = eth->soc->reg_map;
 	int rx_done_total = 0;
 
-	mtk_handle_status_irq(eth);
+	if (!MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+		mtk_handle_status_irq(eth);
 
 	do {
 		int rx_done;
@@ -2719,7 +2777,7 @@ static int mtk_tx_alloc(struct mtk_eth *eth)
 		}
 	}
 
-	/* On MT7688 (PDMA only) this driver uses the ring->dma structs
+	/* On PDMA-only SoCs this driver uses the ring->dma structs
 	 * only as the framework. The real HW descriptors are the PDMA
 	 * descriptors in ring->dma_pdma.
 	 */
@@ -3384,7 +3442,9 @@ static void mtk_tx_timeout(struct net_device *dev, unsigned int txqueue)
 	if (test_bit(MTK_RESETTING, &eth->state))
 		return;
 
-	if (!mtk_hw_reset_check(eth))
+	/* MT7620 FE interrupt status does not contain the NETSYS error bits. */
+	if (!MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620) &&
+	    !mtk_hw_reset_check(eth))
 		return;
 
 	eth->netdev[mac->id]->stats.tx_errors++;
@@ -3499,12 +3559,37 @@ static void mtk_poll_controller(struct net_device *dev)
 }
 #endif
 
+static void mtk_set_mcr_max_rx(struct mtk_mac *mac, u32 val);
+static void mtk_dim_rx(struct work_struct *work);
+static void mtk_dim_tx(struct work_struct *work);
+
+/* Let the CDMA generate TX checksums only where the offload is offered. */
+static void mtk_mt7620_csum_gen(struct mtk_eth *eth)
+{
+	bool on = eth->netdev[0] &&
+		  (eth->netdev[0]->hw_features & NETIF_F_IP_CSUM);
+
+	mtk_m32(eth, MT7620_CDMA_CSUM_EN, on ? MT7620_CDMA_CSUM_EN : 0,
+		MT7620_CDMA_CSG_CFG);
+}
+
+static int mt7620_reset_fe(struct mtk_eth *eth);
+
 static int mtk_start_dma(struct mtk_eth *eth)
 {
 	u32 val, rx_2b_offset = (NET_IP_ALIGN == 2) ? MTK_RX_2B_OFFSET : 0;
 	const struct mtk_reg_map *reg_map = eth->soc->reg_map;
 	int err;
 
+	if (eth->fe_reset_pending) {
+		err = mt7620_reset_fe(eth);
+		if (err)
+			return err;
+		eth->fe_reset_pending = false;
+		if (eth->tx_ring.dma)
+			mtk_dma_free(eth);
+	}
+
 	err = mtk_dma_init(eth);
 	if (err) {
 		mtk_dma_free(eth);
@@ -3529,6 +3614,16 @@ static int mtk_start_dma(struct mtk_eth *eth)
 			MTK_RX_DMA_EN | rx_2b_offset |
 			MTK_RX_BT_32DWORDS | MTK_MULTI_EN,
 			reg_map->pdma.glo_cfg);
+	} else if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		/* Program the reset-sensitive registers before enabling RX. */
+		mtk_dim_rx(&eth->rx_dim.work);
+		mtk_dim_tx(&eth->tx_dim.work);
+		mtk_set_mcr_max_rx(eth->mac[0],
+				   eth->netdev[0]->mtu + MTK_RX_ETH_HLEN);
+		mtk_mt7620_csum_gen(eth);
+		mtk_w32(eth, MTK_TX_WB_DDONE | MTK_TX_DMA_EN |
+			MTK_RX_DMA_EN | rx_2b_offset | MT7620_PDMA_BT_16DWORDS,
+			reg_map->pdma.glo_cfg);
 	} else {
 		mtk_w32(eth, MTK_TX_WB_DDONE | MTK_TX_DMA_EN | MTK_RX_DMA_EN |
 			MTK_MULTI_EN | MTK_PDMA_SIZE_8DWORDS,
@@ -3545,6 +3640,17 @@ static void mtk_gdm_config(struct mtk_eth *eth, u32 id, u32 config)
 	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628))
 		return;
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		if (id)
+			return;
+
+		val = MT7620_GDMA_CSUM_EN | MT7620_GDMA_STRPCRC;
+		if (config == MTK_GDMA_DROP_ALL)
+			val |= MT7620_GDMA_FRC_P;
+		mtk_m32(eth, MT7620_GDMA_FRC_P, val, MT7620_GDMA1_FWD_CFG);
+		return;
+	}
+
 	val = mtk_r32(eth, MTK_GDMA_FWD_CFG(id));
 
 	/* default setup the forward port to send frame to PDMA */
@@ -3561,6 +3667,22 @@ static void mtk_gdm_config(struct mtk_eth *eth, u32 id, u32 config)
 	mtk_w32(eth, val, MTK_GDMA_FWD_CFG(id));
 }
 
+static int mt7620_reset_fe(struct mtk_eth *eth)
+{
+	int ret;
+
+	ret = reset_control_assert(eth->rst_fe);
+	if (ret)
+		return ret;
+	usleep_range(60, 120);
+	ret = reset_control_deassert(eth->rst_fe);
+	if (ret)
+		return ret;
+	usleep_range(1000, 1200);
+	mtk_gdm_config(eth, 0, MTK_GDMA_DROP_ALL);
+
+	return 0;
+}
 
 static bool mtk_uses_dsa(struct net_device *dev)
 {
@@ -3693,7 +3815,8 @@ static int mtk_open(struct net_device *dev)
 	phylink_start(mac->phylink);
 	netif_tx_start_all_queues(dev);
 
-	if (mtk_is_netsys_v2_or_greater(eth))
+	if (mtk_is_netsys_v2_or_greater(eth) ||
+	    MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
 		return 0;
 
 	if (mtk_uses_dsa(dev) && !eth->prog) {
@@ -3726,7 +3849,7 @@ static int mtk_open(struct net_device *dev)
 	return 0;
 }
 
-static void mtk_stop_dma(struct mtk_eth *eth, u32 glo_cfg)
+static bool mtk_stop_dma(struct mtk_eth *eth, u32 glo_cfg)
 {
 	u32 val;
 	int i;
@@ -3747,6 +3870,17 @@ static void mtk_stop_dma(struct mtk_eth *eth, u32 glo_cfg)
 		}
 		break;
 	}
+	if (i == 10 && MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		int err = mt7620_reset_fe(eth);
+
+		if (err) {
+			dev_err(eth->dev, "failed to reset busy PDMA: %d\n", err);
+			eth->fe_reset_pending = true;
+			return false;
+		}
+	}
+
+	return true;
 }
 
 static int mtk_stop(struct net_device *dev)
@@ -3755,6 +3889,11 @@ static int mtk_stop(struct net_device *dev)
 	struct mtk_eth *eth = mac->hw;
 	int i;
 
+	/* Recovery may already have stopped the sole MT7620 MAC. */
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620) &&
+	    !refcount_read(&eth->dma_refcnt))
+		return 0;
+
 	phylink_stop(mac->phylink);
 
 	netif_tx_disable(dev);
@@ -3778,9 +3917,8 @@ static int mtk_stop(struct net_device *dev)
 
 	if (MTK_HAS_CAPS(eth->soc->caps, MTK_QDMA))
 		mtk_stop_dma(eth, eth->soc->reg_map->qdma.glo_cfg);
-	mtk_stop_dma(eth, eth->soc->reg_map->pdma.glo_cfg);
-
-	mtk_dma_free(eth);
+	if (mtk_stop_dma(eth, eth->soc->reg_map->pdma.glo_cfg))
+		mtk_dma_free(eth);
 
 	for (i = 0; i < ARRAY_SIZE(eth->ppe); i++)
 		mtk_ppe_stop(eth->ppe[i]);
@@ -3796,6 +3934,11 @@ static int mtk_xdp_setup(struct net_device *dev, struct bpf_prog *prog,
 	struct bpf_prog *old_prog;
 	bool need_update;
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		NL_SET_ERR_MSG_MOD(extack, "MT7620 PDMA does not support XDP");
+		return -EOPNOTSUPP;
+	}
+
 	if (eth->hwlro) {
 		NL_SET_ERR_MSG_MOD(extack, "XDP not supported with HWLRO");
 		return -EOPNOTSUPP;
@@ -3949,6 +4092,18 @@ static void mtk_set_mcr_max_rx(struct mtk_mac *mac, u32 val)
 	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628))
 		return;
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		u32 jumbo = 0;
+
+		/* The non-jumbo length allowance does not recognize S-tags. */
+		val += 2 * VLAN_HLEN;
+		if (val > ETH_FRAME_LEN + ETH_FCS_LEN)
+			jumbo = BIT(19) | FIELD_PREP(GENMASK(31, 28), 2);
+		mtk_m32(eth, BIT(19) | GENMASK(31, 28), jumbo,
+			MT7620_GDMA1_FWD_CFG);
+		return;
+	}
+
 	mcr_cur = mtk_r32(mac->hw, MTK_MAC_MCR(mac->id));
 	mcr_new = mcr_cur & ~MAC_MCR_MAX_RX_MASK;
 
@@ -4066,7 +4221,8 @@ static bool mtk_hw_check_dma_hang(struct mtk_eth *eth)
 	bool qfsm_hang, qfwd_hang;
 	bool ret = false;
 
-	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628))
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628) ||
+	    MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
 		return false;
 
 	/* WDMA sanity checks */
@@ -4175,11 +4331,21 @@ static int mtk_hw_init(struct mtk_eth *eth, bool reset)
 		regmap_update_bits(eth->ethsys, ETHSYS_DMA_AG_MAP, dma_mask,
 				   of_dma_is_coherent(eth->dma_dev->of_node) * dma_mask);
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		ret = mt7620_reset_fe(eth);
+		if (ret)
+			goto err_disable_clks;
+
+		mtk_tx_irq_disable(eth, ~0);
+		mtk_rx_irq_disable(eth, ~0);
+		return 0;
+	}
+
 	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628)) {
 		ret = device_reset(eth->dev);
 		if (ret) {
 			dev_err(eth->dev, "MAC reset failed!\n");
-			goto err_disable_pm;
+			goto err_disable_clks;
 		}
 
 		/* set interrupt delays based on current Net DIM sample */
@@ -4337,8 +4503,12 @@ static int mtk_hw_init(struct mtk_eth *eth, bool reset)
 
 	return 0;
 
+err_disable_clks:
+	if (!reset)
+		mtk_clk_disable(eth);
 err_disable_pm:
 	if (!reset) {
+		clear_bit(MTK_HW_INIT, &eth->state);
 		pm_runtime_put_sync(eth->dev);
 		pm_runtime_disable(eth->dev);
 	}
@@ -4413,6 +4583,9 @@ static void mtk_prepare_for_reset(struct mtk_eth *eth)
 	u32 val;
 	int i;
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+		return;
+
 	/* set FE PPE ports link down */
 	for (i = MTK_GMAC1_ID;
 	     i <= (mtk_is_netsys_v3_or_greater(eth) ? MTK_GMAC3_ID : MTK_GMAC2_ID);
@@ -4470,7 +4643,11 @@ static void mtk_pending_work(struct work_struct *work)
 	if (eth->dev->pins)
 		pinctrl_select_state(eth->dev->pins->p,
 				     eth->dev->pins->default_state);
-	mtk_hw_init(eth, true);
+	/* Retry a failed MT7620 reset on the next open, before ring setup. */
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+		eth->fe_reset_pending = true;
+	else
+		mtk_hw_init(eth, true);
 
 	/* restart DMA and enable IRQs */
 	for (i = 0; i < MTK_MAX_DEVS; i++) {
@@ -4484,6 +4661,9 @@ static void mtk_pending_work(struct work_struct *work)
 		}
 	}
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+		goto out_reset;
+
 	/* set FE PPE ports link up */
 	for (i = MTK_GMAC1_ID;
 	     i <= (mtk_is_netsys_v3_or_greater(eth) ? MTK_GMAC3_ID : MTK_GMAC2_ID);
@@ -4497,6 +4677,7 @@ static void mtk_pending_work(struct work_struct *work)
 		mtk_w32(eth, val, MTK_FE_GLO_CFG(i));
 	}
 
+out_reset:
 	clear_bit(MTK_RESETTING, &eth->state);
 
 	mtk_wed_fe_reset_complete();
@@ -4583,7 +4764,8 @@ static void mtk_get_drvinfo(struct net_device *dev,
 
 	strscpy(info->driver, mac->hw->dev->driver->name, sizeof(info->driver));
 	strscpy(info->bus_info, dev_name(mac->hw->dev), sizeof(info->bus_info));
-	info->n_stats = ARRAY_SIZE(mtk_ethtool_stats);
+	info->n_stats = MTK_HAS_CAPS(mac->hw->soc->caps, MTK_SOC_MT7620) ?
+			0 : ARRAY_SIZE(mtk_ethtool_stats);
 }
 
 static u32 mtk_get_msglevel(struct net_device *dev)
@@ -4615,12 +4797,14 @@ static int mtk_nway_reset(struct net_device *dev)
 
 static void mtk_get_strings(struct net_device *dev, u32 stringset, u8 *data)
 {
+	struct mtk_mac *mac = netdev_priv(dev);
 	int i;
 
+	if (MTK_HAS_CAPS(mac->hw->soc->caps, MTK_SOC_MT7620))
+		return;
+
 	switch (stringset) {
 	case ETH_SS_STATS: {
-		struct mtk_mac *mac = netdev_priv(dev);
-
 		for (i = 0; i < ARRAY_SIZE(mtk_ethtool_stats); i++)
 			ethtool_puts(&data, mtk_ethtool_stats[i].str);
 		if (mtk_page_pool_enabled(mac->hw))
@@ -4634,10 +4818,14 @@ static void mtk_get_strings(struct net_device *dev, u32 stringset, u8 *data)
 
 static int mtk_get_sset_count(struct net_device *dev, int sset)
 {
+	struct mtk_mac *mac = netdev_priv(dev);
+
+	if (MTK_HAS_CAPS(mac->hw->soc->caps, MTK_SOC_MT7620))
+		return sset == ETH_SS_STATS ? 0 : -EOPNOTSUPP;
+
 	switch (sset) {
 	case ETH_SS_STATS: {
 		int count = ARRAY_SIZE(mtk_ethtool_stats);
-		struct mtk_mac *mac = netdev_priv(dev);
 
 		if (mtk_page_pool_enabled(mac->hw))
 			count += page_pool_ethtool_stats_get_count();
@@ -4673,6 +4861,10 @@ static void mtk_get_ethtool_stats(struct net_device *dev,
 	unsigned int start;
 	int i;
 
+	/* MT7620 has no NETSYS MIB block; rtnetlink uses software counters. */
+	if (MTK_HAS_CAPS(mac->hw->soc->caps, MTK_SOC_MT7620))
+		return;
+
 	if (unlikely(test_bit(MTK_RESETTING, &mac->hw->state)))
 		return;
 
@@ -4858,7 +5050,8 @@ static int mtk_add_mac(struct mtk_eth *eth, struct device_node *np)
 	}
 
 	id = be32_to_cpup(_id);
-	if (id >= MTK_MAX_DEVS) {
+	if (id >= MTK_MAX_DEVS ||
+	    (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620) && id)) {
 		dev_err(eth->dev, "%d is not a valid mac id\n", id);
 		return -EINVAL;
 	}
@@ -4984,6 +5177,16 @@ static int mtk_add_mac(struct mtk_eth *eth, struct device_node *np)
 		__set_bit(PHY_INTERFACE_MODE_INTERNAL,
 			  mac->phylink_config.supported_interfaces);
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		phy_interface_zero(mac->phylink_config.supported_interfaces);
+		__set_bit(PHY_INTERFACE_MODE_INTERNAL,
+			  mac->phylink_config.supported_interfaces);
+		mac_ops = &rt5350_phylink_ops;
+		mac->phylink_config.mac_capabilities = MAC_1000FD |
+			MAC_SYM_PAUSE | MAC_ASYM_PAUSE;
+		mac->phylink_config.lpi_capabilities = 0;
+	}
+
 	/* LPI wake-up timing is only verified on MTK_GMAC_EEE SoCs */
 	if (MTK_HAS_CAPS(eth->soc->caps, MTK_GMAC_EEE)) {
 		phy_interface_copy(mac->phylink_config.lpi_interfaces,
@@ -5007,6 +5210,8 @@ static int mtk_add_mac(struct mtk_eth *eth, struct device_node *np)
 	mac->phylink = phylink;
 
 	SET_NETDEV_DEV(eth->netdev[id], eth->dev);
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+		eth->netdev[id]->pcpu_stat_type = NETDEV_PCPU_STAT_TSTATS;
 	eth->netdev[id]->watchdog_timeo = 5 * HZ;
 	eth->netdev[id]->netdev_ops = &mtk_netdev_ops;
 	eth->netdev[id]->base_addr = (unsigned long)eth->base;
@@ -5148,9 +5353,17 @@ static int mtk_probe(struct platform_device *pdev)
 	if (IS_ERR(eth->base))
 		return PTR_ERR(eth->base);
 
+	/* MT7620 uses PDMA's RX_2B_OFFSET with an aligned DMA address. */
 	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628))
 		eth->ip_align = NET_IP_ALIGN;
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		eth->rst_fe = devm_reset_control_get_exclusive(eth->dev, "fe");
+		if (IS_ERR(eth->rst_fe))
+			return dev_err_probe(eth->dev, PTR_ERR(eth->rst_fe),
+					     "failed to get FE reset\n");
+	}
+
 	if (MTK_HAS_CAPS(eth->soc->caps, MTK_36BIT_DMA)) {
 		err = dma_set_mask(&pdev->dev, DMA_BIT_MASK(36));
 		if (!err)
@@ -5174,7 +5387,8 @@ static int mtk_probe(struct platform_device *pdev)
 	eth->tx_dim.mode = DIM_CQ_PERIOD_MODE_START_FROM_EQE;
 	INIT_WORK(&eth->tx_dim.work, mtk_dim_tx);
 
-	if (!MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628)) {
+	if (!MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628) &&
+	    !MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
 		eth->ethsys = syscon_regmap_lookup_by_phandle(pdev->dev.of_node,
 							      "mediatek,ethsys");
 		if (IS_ERR(eth->ethsys)) {
@@ -5329,8 +5543,9 @@ static int mtk_probe(struct platform_device *pdev)
 	if (err)
 		goto err_free_dev;
 
-	/* No MT7628/88 support yet */
-	if (!MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628)) {
+	/* MT7620 MDIO belongs to the integrated switch. */
+	if (!MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628) &&
+	    !MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
 		err = mtk_mdio_init(eth);
 		if (err)
 			goto err_free_dev;
@@ -5373,6 +5588,13 @@ static int mtk_probe(struct platform_device *pdev)
 	netif_napi_add(eth->dummy_dev, &eth->tx_napi, mtk_napi_tx);
 	netif_napi_add(eth->dummy_dev, &eth->rx_napi, mtk_napi_rx);
 
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620)) {
+		if (!eth->netdev[0]) {
+			err = -EINVAL;
+			goto err_unreg_netdev;
+		}
+	}
+
 	for (i = 0; i < MTK_MAX_DEVS; i++) {
 		if (!eth->netdev[i])
 			continue;
@@ -5388,8 +5610,9 @@ static int mtk_probe(struct platform_device *pdev)
 	}
 
 	platform_set_drvdata(pdev, eth);
-	schedule_delayed_work(&eth->reset.monitor_work,
-			      MTK_DMA_MONITOR_TIMEOUT);
+	if (!MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7620))
+		schedule_delayed_work(&eth->reset.monitor_work,
+				      MTK_DMA_MONITOR_TIMEOUT);
 
 	return 0;
 
@@ -5437,6 +5660,12 @@ static void mtk_remove(struct platform_device *pdev)
 
 	netif_napi_del(&eth->tx_napi);
 	netif_napi_del(&eth->rx_napi);
+	if (eth->fe_reset_pending && eth->tx_ring.dma) {
+		if (!mt7620_reset_fe(eth))
+			mtk_dma_free(eth);
+		else
+			dev_err(eth->dev, "PDMA still busy, retaining DMA buffers\n");
+	}
 	mtk_free_dev(eth);
 	mtk_sgmii_destroy(eth);
 	free_netdev(eth->dummy_dev);
@@ -5695,7 +5924,30 @@ static const struct mtk_soc_data rt5350_data = {
 	},
 };
 
+static const struct mtk_soc_data mt7620_data = {
+	.reg_map = &mt7620_reg_map,
+	.caps = MT7620_CAPS,
+	.required_clks = BIT_ULL(MTK_CLK_FE),
+	.hw_features = NETIF_F_RXCSUM,
+	.version = 1,
+	.tx = {
+		.desc_size = sizeof(struct mtk_tx_dma),
+		.dma_max_len = MTK_TX_DMA_BUF_LEN,
+		.dma_len_offset = 16,
+		.dma_size = MTK_DMA_SIZE(256),
+	},
+	.rx = {
+		.desc_size = sizeof(struct mtk_rx_dma),
+		.irq_done_mask = MTK_RX_DONE_INT,
+		.dma_l4_valid = MT7620_RX_DMA_L4_VALID,
+		.dma_max_len = MTK_TX_DMA_BUF_LEN,
+		.dma_len_offset = 16,
+		.dma_size = MTK_DMA_SIZE(256),
+	},
+};
+
 const struct of_device_id of_mtk_match[] = {
+	{ .compatible = "mediatek,mt7620-eth", .data = &mt7620_data },
 	{ .compatible = "mediatek,mt2701-eth", .data = &mt2701_data },
 	{ .compatible = "mediatek,mt7621-eth", .data = &mt7621_data },
 	{ .compatible = "mediatek,mt7622-eth", .data = &mt7622_data },
diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.h b/drivers/net/ethernet/mediatek/mtk_eth_soc.h
index 88a9b3b23bea..ec1dfea10905 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.h
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.h
@@ -22,6 +22,8 @@
 #include <linux/bpf_trace.h>
 #include "mtk_ppe.h"
 
+struct reset_control;
+
 #define MTK_MAX_DSA_PORTS	7
 #define MTK_DSA_PORT_MASK	GENMASK(2, 0)
 
@@ -988,6 +990,7 @@ enum mkt_eth_capabilities {
 	MTK_SHARED_INT_BIT,
 	MTK_TRGMII_MT7621_CLK_BIT,
 	MTK_QDMA_BIT,
+	MTK_SOC_MT7620_BIT,
 	MTK_SOC_MT7628_BIT,
 	MTK_RSTCTRL_PPE1_BIT,
 	MTK_RSTCTRL_PPE2_BIT,
@@ -1029,6 +1032,7 @@ enum mkt_eth_capabilities {
 #define MTK_SHARED_INT		BIT_ULL(MTK_SHARED_INT_BIT)
 #define MTK_TRGMII_MT7621_CLK	BIT_ULL(MTK_TRGMII_MT7621_CLK_BIT)
 #define MTK_QDMA		BIT_ULL(MTK_QDMA_BIT)
+#define MTK_SOC_MT7620		BIT_ULL(MTK_SOC_MT7620_BIT)
 #define MTK_SOC_MT7628		BIT_ULL(MTK_SOC_MT7628_BIT)
 #define MTK_RSTCTRL_PPE1	BIT_ULL(MTK_RSTCTRL_PPE1_BIT)
 #define MTK_RSTCTRL_PPE2	BIT_ULL(MTK_RSTCTRL_PPE2_BIT)
@@ -1108,6 +1112,8 @@ enum mkt_eth_capabilities {
 #define MT7623_CAPS  (MTK_GMAC1_RGMII | MTK_GMAC1_TRGMII | MTK_GMAC2_RGMII | \
 		      MTK_QDMA)
 
+#define MT7620_CAPS  (MTK_SHARED_INT | MTK_SOC_MT7620)
+
 #define MT7628_CAPS  (MTK_SHARED_INT | MTK_SOC_MT7628)
 
 #define MT7629_CAPS  (MTK_GMAC1_SGMII | MTK_GMAC2_SGMII | MTK_GMAC2_GEPHY | \
@@ -1320,6 +1326,8 @@ struct mtk_eth {
 	dma_addr_t			phy_scratch_ring;
 	void				*scratch_head[MTK_FQ_DMA_HEAD];
 	struct clk			*clks[MTK_CLK_MAX];
+	struct reset_control		*rst_fe;
+	bool				fe_reset_pending;
 
 	struct mii_bus			*mii_bus;
 	unsigned int			mdc_divider;

-- 
2.53.0

