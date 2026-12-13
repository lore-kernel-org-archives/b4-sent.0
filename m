From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sun, 13 Dec 2026 23:44:57 +0000
Subject: [PATCH RFC net-next v5 8/8] net: dsa: mt7530: add the MT7620
 integrated switch
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mt7620-dsa-rfc-draft-20261208-v5-8-04f79bebed10@gmail.com>
References: <20261213-mt7620-dsa-rfc-draft-20261208-v5-0-04f79bebed10@gmail.com>
In-Reply-To: <20261213-mt7620-dsa-rfc-draft-20261208-v5-0-04f79bebed10@gmail.com>
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Daniel Golle <daniel@makrotopia.org>, Qingfang Deng <dqfext@gmail.com>, 
 SkyLake Huang <SkyLake.Huang@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Vladimir Oltean <olteanv@gmail.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, 
 "Chester A. Unal" <chester.a.unal@arinc9.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 =?utf-8?q?Ar=C4=B1n=C3=A7_=C3=9CNAL?= <arinc.unal@arinc9.com>, 
 Landen Chao <Landen.Chao@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 devicetree@vger.kernel.org, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797205491; l=35568;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=kVPTCXhiMRW8FF5P9OnwOEYJSCCPH15ixwsg/S3EGGc=;
 b=uWu7BirLLThLRLvNB5BhcExoJm1SLQDm2GNC6vl8sKeeWTb5fYHfj5Ubs+pyvEqBSjjQJkXZ2
 hGqalYYj2YoDpficno6GLbZEpmW+cXpowPCAPU86u84ue/6CvsQzGbG
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MT7620 contains a memory mapped member of the MT7530 family with five
10/100 PHYs. It reuses the existing bridge, FDB, STP, flooding and
mirroring operations and differs in the following points:

- indirect PHY access and receive length registers at other offsets,
- no in-band CPU tag: the mtk-oob tag protocol is used and the CPU
  port carries plain 802.1Q tags,
- a 16-entry VLAN table addressed through a VID mapping, with entry
  zero reserved for VLAN-unaware bridging,
- packed 16/32-bit MIB counters that are extended in software; the
  gigabit CPU port is sampled every 20 ms and active user ports every
  tenth tick, stopping after the last user port closes,
- the embedded PHYs are polled by phylib and the common phylink
  callbacks program speed, duplex and pause in force mode,
- a shortest receive length mode of 1518 bytes whose VLAN allowance
  does not cover S-tags, so room for two VLAN headers is reserved when
  the mode is selected, without going beyond the 2 KB frame limit,
- no EEE, no TBF offload, no external port 5.

The hooks specific to MT7620 cover VID mapping, per-port counter
sampling, MDIO teardown, the VLAN receive allowance and a named
reset. Report VLAN table errors for chips with a VID mapping.

The PHY auto-polling mode ignores manual pause overrides. In MAC
force mode the switch link interrupt follows the forced link state.
On WE826 a physical link cycle generated two interrupts with hardware
polling enabled and none with the MAC forced up. Poll the embedded
PHYs directly so that phylink can apply manual pause settings while
still detecting link changes.

On WE826, receiving a PAUSE frame for 24576 quanta at 100 Mb/s
delayed ping replies by about 125 ms with RX pause enabled and
less than 1 ms with RX pause disabled. Forwarding to a slower
port raised TX_PAUSE_EVENT only with TX pause enabled.

Keep LOCAL_EN clear. On WE826 enabling it returned flooded ARP
requests to the ingress port and moved the source MAC entry on an
external bridge. Reject a mirror targeting the source port.

Keep both resets for the lifetime of the platform device. Release
the internal MDIO bus at DSA teardown so it can be registered again
if the tree is set up on the same device.

Drive EPHY_RST as a level reset. On a WE826-T2 (MT7620A rev 2 ECO 6),
uncached reads of RSTCTRL showed bit 24 still set 11 ms after assertion
and clear after explicit deassertion. Back-to-back assertion and
deassertion sufficed to bring up all five PHYs on that board.

The register differences were checked against the MT7620 Programming
Guide v1.3, Ethernet Switch, registers PMCR_Pn, PMSR_Pn and PPSC.

OpenAI Codex (GPT-6) assisted with the implementation, tests and
changelog in response to Sashiko review.

Link: https://github.com/openwrt/openwrt/pull/24493
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/dsa/Kconfig       |  15 +-
 drivers/net/dsa/mt7530-mmio.c |  14 +-
 drivers/net/dsa/mt7530.c      | 535 ++++++++++++++++++++++++++++++++++++++++--
 drivers/net/dsa/mt7530.h      |  37 ++-
 4 files changed, 576 insertions(+), 25 deletions(-)

diff --git a/drivers/net/dsa/Kconfig b/drivers/net/dsa/Kconfig
index 5af8bc1a4dce..969bfa6687c0 100644
--- a/drivers/net/dsa/Kconfig
+++ b/drivers/net/dsa/Kconfig
@@ -30,15 +30,15 @@ source "drivers/net/dsa/lantiq/Kconfig"
 
 config NET_DSA_MT7530
 	tristate "MediaTek MT7530 and MT7531 Ethernet switch support"
-	select NET_DSA_TAG_MTK
 	select REGMAP_IRQ
+	select NET_DSA_TAG_MTK
 	imply NET_DSA_MT7530_MDIO
 	imply NET_DSA_MT7530_MMIO
 	help
 	  This enables support for the MediaTek MT7530 and MT7531 Ethernet
 	  switch chips. Multi-chip module MT7530 in MT7621AT, MT7621DAT,
-	  MT7621ST and MT7623AI SoCs, and built-in switch in MT7988 SoC are
-	  supported as well.
+	  MT7621ST and MT7623AI SoCs, and built-in switches in MT7620 and
+	  MT7988 SoCs are supported as well.
 
 config NET_DSA_MT7530_MDIO
 	tristate "MediaTek MT7530 MDIO interface driver"
@@ -55,13 +55,12 @@ config NET_DSA_MT7530_MMIO
 	tristate "MediaTek MT7530 MMIO interface driver"
 	depends on NET_DSA_MT7530
 	depends on HAS_IOMEM
+	select NET_DSA_TAG_MTK_OOB
 	imply MEDIATEK_GE_SOC_PHY
 	help
-	  This enables support for the built-in Ethernet switch found
-	  in the MediaTek MT7988 SoC.
-	  The switch is a similar design as MT7531, but the switch registers
-	  are directly mapped into the SoCs register space rather than being
-	  accessible via MDIO.
+	  This enables support for the integrated switches in the
+	  MediaTek MT7620 and MT7988 SoCs. Their switch registers are
+	  directly mapped into the SoC address space.
 
 config NET_DSA_MT7628
 	tristate "MediaTek MT7628 Embedded Ethernet switch support"
diff --git a/drivers/net/dsa/mt7530-mmio.c b/drivers/net/dsa/mt7530-mmio.c
index 5d467be2a32c..2187a7bf9af7 100644
--- a/drivers/net/dsa/mt7530-mmio.c
+++ b/drivers/net/dsa/mt7530-mmio.c
@@ -13,6 +13,8 @@ static const struct of_device_id mt7988_of_match[] = {
 	{ .compatible = "airoha,an7583-switch", .data = &mt753x_table[ID_AN7583], },
 	{ .compatible = "airoha,en7581-switch", .data = &mt753x_table[ID_EN7581], },
 	{ .compatible = "econet,en7528-switch", .data = &mt753x_table[ID_EN7528], },
+	{ .compatible = "mediatek,mt7620-switch",
+	  .data = &mt753x_table[ID_MT7620] },
 	{ .compatible = "mediatek,mt7988-switch", .data = &mt753x_table[ID_MT7988], },
 	{ /* sentinel */ }
 };
@@ -44,12 +46,20 @@ mt7988_probe(struct platform_device *pdev)
 	if (ret)
 		return ret;
 
-	priv->rstc = devm_reset_control_get(&pdev->dev, NULL);
+	priv->rstc = devm_reset_control_get_exclusive(&pdev->dev,
+						      priv->info->reset_name);
 	if (IS_ERR(priv->rstc)) {
 		dev_err(&pdev->dev, "Couldn't get our reset line\n");
 		return PTR_ERR(priv->rstc);
 	}
 
+	if (priv->id == ID_MT7620) {
+		priv->rst_ephy = devm_reset_control_get_exclusive(&pdev->dev,
+								  "ephy");
+		if (IS_ERR(priv->rst_ephy))
+			return PTR_ERR(priv->rst_ephy);
+	}
+
 	base_addr = devm_platform_ioremap_resource(pdev, 0);
 	if (IS_ERR(base_addr)) {
 		dev_err(&pdev->dev, "cannot request I/O memory space\n");
@@ -80,6 +90,8 @@ static void mt7988_shutdown(struct platform_device *pdev)
 		return;
 
 	dsa_switch_shutdown(priv->ds);
+	if (priv->id == ID_MT7620)
+		cancel_delayed_work_sync(&priv->stats_work);
 
 	dev_set_drvdata(&pdev->dev, NULL);
 }
diff --git a/drivers/net/dsa/mt7530.c b/drivers/net/dsa/mt7530.c
index 4fab10e89f0f..fa465939bc7a 100644
--- a/drivers/net/dsa/mt7530.c
+++ b/drivers/net/dsa/mt7530.c
@@ -43,6 +43,8 @@ struct mt7530_stats_ops {
 	void (*get_rmon_stats)(struct dsa_switch *ds, int port,
 			       struct ethtool_rmon_stats *stats,
 			       const struct ethtool_rmon_hist_range **ranges);
+	void (*port_enable)(struct mt7530_priv *priv, int port);
+	void (*port_disable)(struct mt7530_priv *priv, int port);
 	void (*update)(struct mt7530_priv *priv);
 	unsigned int poll_interval_ms;
 };
@@ -52,6 +54,151 @@ static struct mt753x_pcs *pcs_to_mt753x_pcs(struct phylink_pcs *pcs)
 	return container_of(pcs, struct mt753x_pcs, pcs);
 }
 
+/* MT7620 differences within the MT7530 switch family. */
+#define MT7620_PHY_IAC		0x7004
+#define MT7620_IMR		0x7008
+#define MT7620_ISR		0x700c
+#define MT7620_PPSC		0x7000
+#define MT7620_VTIM(x)		(0x100 + ((x) / 2) * 4)
+#define MT7620_NUM_VLANS		16
+#define MT7620_MAX_MTU		(2048 - ETH_HLEN - ETH_FCS_LEN)
+
+struct mt7620_mib_desc {
+	u16 offset;
+	u8 shift;
+	u32 mask;
+	const char *name;
+	bool private;
+};
+
+static const struct mt7620_mib_desc mt7620_mib[] = {
+	{ 0x10, 0, U16_MAX, "tx_good_packets" },
+	{ 0x10, 16, U16_MAX, "tx_bad_packets" },
+	{ 0x14, 0, U32_MAX, "tx_bad_bytes", true },
+	{ 0x18, 0, U32_MAX, "tx_bytes" },
+	{ 0x1c, 0, U16_MAX, "tx_dropped" },
+	{ 0x20, 0, U16_MAX, "rx_good_packets" },
+	{ 0x20, 16, U16_MAX, "rx_bad_packets" },
+	{ 0x24, 0, U32_MAX, "rx_bad_bytes", true },
+	{ 0x28, 0, U32_MAX, "rx_bytes" },
+	{ 0x2c, 16, U16_MAX, "rx_ctrl_dropped", true },
+	{ 0x2c, 0, U16_MAX, "rx_ingress_dropped", true },
+	{ 0x30, 16, U16_MAX, "rx_arl_dropped", true },
+	{ 0x30, 0, U16_MAX, "rx_filtered", true },
+};
+
+/* Packet counters wrap in about 44 ms on the gigabit CPU port and
+ * 440 ms on 100BASE-T ports. Keep the CPU poll at 20 ms and sample
+ * the remaining ports every tenth tick, as in the OpenWrt driver.
+ */
+#define MT7620_MIB_PORT_INTERVALS 10
+
+static void mt7620_mib_read_port(struct mt7530_priv *priv, int port)
+{
+	u32 raw[ARRAY_SIZE(mt7620_mib)], val;
+	int i;
+
+	lockdep_assert_held(&priv->reg_mutex);
+
+	for (i = 0; i < ARRAY_SIZE(mt7620_mib); i++) {
+		const struct mt7620_mib_desc *m = &mt7620_mib[i];
+
+		/* Adjacent counters may share one register. */
+		if (!i || m->offset != mt7620_mib[i - 1].offset) {
+			if (regmap_read(priv->regmap, 0x4000 + port * 0x100 +
+					m->offset, &val))
+				return;
+		}
+		raw[i] = (val >> m->shift) & m->mask;
+	}
+
+	spin_lock_bh(&priv->stats_lock);
+	for (i = 0; i < ARRAY_SIZE(mt7620_mib); i++) {
+		struct mt7530_mib_counter *counter = &priv->ports[port].mib[i];
+
+		counter->value += (raw[i] - counter->last) & mt7620_mib[i].mask;
+		counter->last = raw[i];
+	}
+	spin_unlock_bh(&priv->stats_lock);
+}
+
+static void mt7620_mib_update(struct mt7530_priv *priv)
+{
+	int port;
+
+	mutex_lock(&priv->reg_mutex);
+	mt7620_mib_read_port(priv, 6);
+	if (++priv->mib_port_intervals == MT7620_MIB_PORT_INTERVALS) {
+		for_each_set_bit(port, &priv->mib_ports, MT7530_NUM_PHYS)
+			mt7620_mib_read_port(priv, port);
+		priv->mib_port_intervals = 0;
+	}
+	mutex_unlock(&priv->reg_mutex);
+}
+
+static void mt7620_mib_enable(struct mt7530_priv *priv, int port)
+{
+	mutex_lock(&priv->reg_mutex);
+	if (!priv->mib_ports) {
+		priv->mib_port_intervals = 0;
+		schedule_delayed_work(&priv->stats_work, 0);
+	}
+	priv->mib_ports |= BIT(port);
+	mutex_unlock(&priv->reg_mutex);
+}
+
+static void mt7620_mib_disable(struct mt7530_priv *priv, int port)
+{
+	bool stop = false;
+
+	if (port >= MT7530_NUM_PHYS)
+		return;
+
+	mutex_lock(&priv->reg_mutex);
+	if (priv->mib_ports & BIT(port)) {
+		mt7620_mib_read_port(priv, port);
+		priv->mib_ports &= ~BIT(port);
+		if (!priv->mib_ports) {
+			mt7620_mib_read_port(priv, 6);
+			stop = true;
+		}
+	}
+	mutex_unlock(&priv->reg_mutex);
+
+	if (stop)
+		cancel_delayed_work_sync(&priv->stats_work);
+}
+
+static void mt7620_get_stats64(struct dsa_switch *ds, int port,
+			       struct rtnl_link_stats64 *stats)
+{
+	struct mt7530_priv *priv = ds->priv;
+	struct mt7530_mib_counter *m = priv->ports[port].mib;
+
+	spin_lock_bh(&priv->stats_lock);
+	stats->tx_packets = m[0].value;
+	stats->tx_errors = m[1].value;
+	stats->tx_bytes = m[3].value - m[0].value * ETH_FCS_LEN;
+	stats->tx_dropped = m[4].value;
+	stats->rx_packets = m[5].value;
+	stats->rx_errors = m[6].value;
+	stats->rx_bytes = m[8].value - m[5].value * ETH_FCS_LEN;
+	stats->rx_dropped = m[9].value + m[10].value +
+			    m[11].value + m[12].value;
+	spin_unlock_bh(&priv->stats_lock);
+}
+
+static void mt7620_mac_port_get_caps(struct dsa_switch *ds, int port,
+				     struct phylink_config *config)
+{
+	if (port == 6 || port < MT7530_NUM_PHYS) {
+		__set_bit(PHY_INTERFACE_MODE_INTERNAL,
+			  config->supported_interfaces);
+		config->mac_capabilities |= port == 6 ? MAC_1000FD :
+			MAC_10 | MAC_100;
+	}
+}
+
 /* String, offset, and register size in bytes if different from 4 bytes */
 static const struct mt7530_mib_desc mt7530_mib[] = {
 	MIB_DESC(1, MT7530_PORT_MIB_TX_DROP, "TxDrop"),
@@ -708,6 +855,51 @@ mt753x_phy_write_c45(struct mii_bus *bus, int port, int devad, int regnum,
 	return priv->info->phy_write_c45(priv, port, devad, regnum, val);
 }
 
+/* Only user ports report standard counters through rtnl_link_stats64. */
+static bool mt7620_mib_visible(struct dsa_switch *ds, int port, int i)
+{
+	return dsa_is_cpu_port(ds, port) || mt7620_mib[i].private;
+}
+
+static void mt7620_get_strings(struct dsa_switch *ds, int port, u32 stringset,
+			       u8 *data)
+{
+	int i;
+
+	if (stringset != ETH_SS_STATS)
+		return;
+
+	for (i = 0; i < ARRAY_SIZE(mt7620_mib); i++)
+		if (mt7620_mib_visible(ds, port, i))
+			ethtool_puts(&data, mt7620_mib[i].name);
+}
+
+static int mt7620_get_sset_count(struct dsa_switch *ds, int port, int sset)
+{
+	int count = 0, i;
+
+	if (sset != ETH_SS_STATS)
+		return 0;
+
+	for (i = 0; i < ARRAY_SIZE(mt7620_mib); i++)
+		if (mt7620_mib_visible(ds, port, i))
+			count++;
+
+	return count;
+}
+
+static void mt7620_get_ethtool_stats(struct dsa_switch *ds, int port, u64 *data)
+{
+	struct mt7530_priv *priv = ds->priv;
+	int i;
+
+	spin_lock_bh(&priv->stats_lock);
+	for (i = 0; i < priv->info->num_mib_counters; i++)
+		if (mt7620_mib_visible(ds, port, i))
+			*data++ = priv->ports[port].mib[i].value;
+	spin_unlock_bh(&priv->stats_lock);
+}
+
 static void
 mt7530_get_strings(struct dsa_switch *ds, int port, u32 stringset,
 		   uint8_t *data)
@@ -975,6 +1167,17 @@ static void mt7530_get_eth_ctrl_stats(struct dsa_switch *ds, int port,
 			       &ctrl_stats->MACControlFramesReceived);
 }
 
+static const struct mt7530_stats_ops mt7620_stats_ops = {
+	.get_strings = mt7620_get_strings,
+	.get_ethtool_stats = mt7620_get_ethtool_stats,
+	.get_sset_count = mt7620_get_sset_count,
+	.get_stats64 = mt7620_get_stats64,
+	.port_enable = mt7620_mib_enable,
+	.port_disable = mt7620_mib_disable,
+	.update = mt7620_mib_update,
+	.poll_interval_ms = 20,
+};
+
 static const struct mt7530_stats_ops mt7530_stats_ops = {
 	.get_strings = mt7530_get_strings,
 	.get_ethtool_stats = mt7530_get_ethtool_stats,
@@ -1429,6 +1632,9 @@ mt7530_port_enable(struct dsa_switch *ds, int port,
 
 	mutex_unlock(&priv->reg_mutex);
 
+	if (priv->info->stats_ops->port_enable && dsa_port_is_user(dp))
+		priv->info->stats_ops->port_enable(priv, port);
+
 	if (priv->id != ID_MT7530 && priv->id != ID_MT7621)
 		return 0;
 
@@ -1445,6 +1651,9 @@ mt7530_port_disable(struct dsa_switch *ds, int port)
 {
 	struct mt7530_priv *priv = ds->priv;
 
+	if (priv->info->stats_ops->port_disable)
+		priv->info->stats_ops->port_disable(priv, port);
+
 	mutex_lock(&priv->reg_mutex);
 
 	/* Clear up all port matrix which could be restored in the next
@@ -1484,8 +1693,10 @@ mt7530_port_change_mtu(struct dsa_switch *ds, int port, int new_mtu)
 	regmap_read(priv->regmap, reg, &val);
 	val &= ~MAX_RX_PKT_LEN_MASK;
 
-	/* Include the Ethernet header, any in-band CPU tag, and FCS. */
-	length = new_mtu + ETH_HLEN + priv->info->tag_len + ETH_FCS_LEN;
+	/* Reserve VLAN headers without exceeding the hardware frame limit. */
+	length = min_t(unsigned int, new_mtu + priv->info->rx_vlan_len,
+		       priv->info->max_mtu);
+	length += ETH_HLEN + priv->info->tag_len + ETH_FCS_LEN;
 	if (length <= priv->info->max_rx_pkt_len0) {
 		val |= MAX_RX_PKT_LEN_1522;
 	} else if (length <= 1536) {
@@ -1664,12 +1875,56 @@ mt7530_port_bridge_join(struct dsa_switch *ds, int port,
 	return 0;
 }
 
+static int mt7620_vlan_index(struct mt7530_priv *priv, u16 vid)
+{
+	int slot;
+
+	for (slot = 0; slot < priv->info->num_vlan_entries; slot++)
+		if ((priv->vlan_used & BIT(slot)) &&
+		    priv->vlan_ids[slot] == vid)
+			return slot;
+
+	return -ENOENT;
+}
+
+static int mt7620_vlan_prepare(struct mt7530_priv *priv, u16 vid,
+			       bool *allocated)
+{
+	int slot;
+
+	slot = mt7620_vlan_index(priv, vid);
+	if (slot >= 0)
+		return slot;
+
+	for (slot = 1; slot < priv->info->num_vlan_entries; slot++)
+		if (!(priv->vlan_used & BIT(slot)))
+			break;
+	if (slot == priv->info->num_vlan_entries)
+		return -ENOSPC;
+
+	priv->vlan_ids[slot] = vid;
+	priv->vlan_used |= BIT(slot);
+	*allocated = true;
+	regmap_update_bits(priv->regmap, MT7620_VTIM(slot),
+			   0xfff << ((slot % 2) * 12),
+			   vid << ((slot % 2) * 12));
+
+	return slot;
+}
+
 static int
 mt7530_vlan_cmd(struct mt7530_priv *priv, enum mt7530_vlan_cmd cmd, u16 vid)
 {
 	u32 val;
 	int ret;
 
+	if (priv->info->vlan_index) {
+		ret = priv->info->vlan_index(priv, vid);
+		if (ret < 0)
+			return ret;
+		vid = ret;
+	}
+
 	val = VTCR_BUSY | VTCR_FUNC(cmd) | VTCR_VID(vid);
 	ret = regmap_write(priv->regmap, MT7530_VTCR, val);
 	if (ret)
@@ -2025,15 +2280,18 @@ mt7530_hw_vlan_del(struct mt7530_priv *priv,
 	}
 }
 
-static void
+static int
 mt7530_hw_vlan_update(struct mt7530_priv *priv, u16 vid,
 		      struct mt7530_hw_vlan_entry *entry,
 		      mt7530_vlan_op vlan_op)
 {
 	u32 val;
+	int ret;
 
 	/* Fetch entry */
-	mt7530_vlan_cmd(priv, MT7530_VTCR_RD_VID, vid);
+	ret = mt7530_vlan_cmd(priv, MT7530_VTCR_RD_VID, vid);
+	if (ret && priv->info->vlan_index)
+		return ret;
 
 	regmap_read(priv->regmap, MT7530_VAWD1, &val);
 
@@ -2043,7 +2301,10 @@ mt7530_hw_vlan_update(struct mt7530_priv *priv, u16 vid,
 	vlan_op(priv, entry);
 
 	/* Flush result to hardware */
-	mt7530_vlan_cmd(priv, MT7530_VTCR_WR_VID, vid);
+	ret = mt7530_vlan_cmd(priv, MT7530_VTCR_WR_VID, vid);
+
+	/* Only switches with a VID mapping report table command errors. */
+	return priv->info->vlan_index ? ret : 0;
 }
 
 static int
@@ -2055,9 +2316,22 @@ mt7530_port_vlan_add(struct dsa_switch *ds, int port,
 	bool pvid = vlan->flags & BRIDGE_VLAN_INFO_PVID;
 	struct mt7530_hw_vlan_entry new_entry;
 	struct mt7530_priv *priv = ds->priv;
+	int ret = 0, slot = -1;
+	bool allocated = false;
 
 	mutex_lock(&priv->reg_mutex);
 
+	if (priv->info->vlan_prepare && vlan->vid) {
+		slot = priv->info->vlan_prepare(priv, vlan->vid, &allocated);
+		if (slot < 0) {
+			if (slot == -ENOSPC)
+				NL_SET_ERR_MSG_MOD(extack,
+						   "VLAN table is full");
+			ret = slot;
+			goto out;
+		}
+	}
+
 	/* VID 0 is managed exclusively by mt7530_setup_vlan0() for
 	 * VLAN-unaware bridge operation. Don't let the bridge overwrite
 	 * its EG_CON flag with VTAG_EN and corrupt PORT_MEM.
@@ -2066,7 +2340,10 @@ mt7530_port_vlan_add(struct dsa_switch *ds, int port,
 		goto skip_vlan_table;
 
 	mt7530_hw_vlan_entry_init(&new_entry, port, untagged);
-	mt7530_hw_vlan_update(priv, vlan->vid, &new_entry, mt7530_hw_vlan_add);
+	ret = mt7530_hw_vlan_update(priv, vlan->vid, &new_entry,
+				    mt7530_hw_vlan_add);
+	if (ret)
+		goto out;
 
 skip_vlan_table:
 
@@ -2096,9 +2373,12 @@ mt7530_port_vlan_add(struct dsa_switch *ds, int port,
 				   G0_PORT_VID_MASK, G0_PORT_VID_DEF);
 	}
 
+out:
+	if (ret && allocated)
+		priv->vlan_used &= ~BIT(slot);
 	mutex_unlock(&priv->reg_mutex);
 
-	return 0;
+	return ret;
 }
 
 static int
@@ -2107,16 +2387,25 @@ mt7530_port_vlan_del(struct dsa_switch *ds, int port,
 {
 	struct mt7530_hw_vlan_entry target_entry;
 	struct mt7530_priv *priv = ds->priv;
+	int ret = 0, slot = -1;
 
 	mutex_lock(&priv->reg_mutex);
 
+	if (priv->info->vlan_index && vlan->vid) {
+		slot = priv->info->vlan_index(priv, vlan->vid);
+		if (slot < 0)
+			goto out;
+	}
+
 	/* VID 0 is managed exclusively by mt7530_setup_vlan0(). */
 	if (vlan->vid == 0)
 		goto skip_vlan_table;
 
 	mt7530_hw_vlan_entry_init(&target_entry, port, 0);
-	mt7530_hw_vlan_update(priv, vlan->vid, &target_entry,
-			      mt7530_hw_vlan_del);
+	ret = mt7530_hw_vlan_update(priv, vlan->vid, &target_entry,
+				    mt7530_hw_vlan_del);
+	if (ret)
+		goto out;
 
 skip_vlan_table:
 	/* PVID is being restored to the default whenever the PVID port
@@ -2135,10 +2424,18 @@ mt7530_port_vlan_del(struct dsa_switch *ds, int port,
 				   G0_PORT_VID_MASK, G0_PORT_VID_DEF);
 	}
 
+	if (slot > 0 && slot < priv->info->num_vlan_entries) {
+		u32 val;
+
+		regmap_read(priv->regmap, MT7530_VAWD1, &val);
+		if (!(val & VLAN_VALID))
+			priv->vlan_used &= ~BIT(slot);
+	}
 
+out:
 	mutex_unlock(&priv->reg_mutex);
 
-	return 0;
+	return ret;
 }
 
 static int mt753x_port_mirror_add(struct dsa_switch *ds, int port,
@@ -2149,6 +2446,11 @@ static int mt753x_port_mirror_add(struct dsa_switch *ds, int port,
 	int monitor_port;
 	u32 val;
 
+	if (priv->id == ID_MT7620 && port == mirror->to_local_port) {
+		NL_SET_ERR_MSG_MOD(extack, "MT7620 cannot mirror to the source port");
+		return -EOPNOTSUPP;
+	}
+
 	/* Check for existent entry */
 	if ((ingress ? priv->mirror_rx : priv->mirror_tx) & BIT(port))
 		return -EEXIST;
@@ -2449,8 +2751,10 @@ mt7530_register_mdio(struct mt7530_priv *priv)
 	snprintf(bus->id, MII_BUS_ID_SIZE, KBUILD_MODNAME "-%d", idx++);
 	bus->read = mt753x_phy_read_c22;
 	bus->write = mt753x_phy_write_c22;
-	bus->read_c45 = mt753x_phy_read_c45;
-	bus->write_c45 = mt753x_phy_write_c45;
+	if (priv->info->phy_read_c45 && priv->info->phy_write_c45) {
+		bus->read_c45 = mt753x_phy_read_c45;
+		bus->write_c45 = mt753x_phy_write_c45;
+	}
 	bus->parent = dev;
 	bus->phy_mask = ~ds->phys_mii_mask;
 
@@ -2480,6 +2784,29 @@ static int mt7530_setup_mdio(struct mt7530_priv *priv)
 	return mt7530_register_mdio(priv);
 }
 
+static void mt7620_teardown_mdio(struct mt7530_priv *priv)
+{
+	devres_release_group(priv->dev, priv);
+	priv->ds->user_mii_bus = NULL;
+}
+
+static int mt7620_setup_mdio(struct mt7530_priv *priv)
+{
+	int ret;
+
+	/* DSA can tear down the tree without removing the platform device. */
+	if (!devres_open_group(priv->dev, priv, GFP_KERNEL))
+		return -ENOMEM;
+
+	ret = mt7530_register_mdio(priv);
+	if (ret)
+		mt7620_teardown_mdio(priv);
+	else
+		devres_close_group(priv->dev, priv);
+
+	return ret;
+}
+
 static int
 mt7530_setup(struct dsa_switch *ds)
 {
@@ -3296,6 +3623,126 @@ static const struct phylink_pcs_ops mt7530_pcs_ops = {
 	.pcs_an_restart = mt7530_pcs_an_restart,
 };
 
+static int mt7620_setup(struct dsa_switch *ds)
+{
+	struct mt7530_priv *priv = ds->priv;
+	int ret, port;
+
+	if (!dsa_is_cpu_port(ds, 6) || !dsa_is_unused_port(ds, 5))
+		return -EINVAL;
+
+	for (port = 0; port < MT7530_NUM_PHYS; port++)
+		if (!dsa_is_unused_port(ds, port) && !dsa_is_user_port(ds, port))
+			return -EINVAL;
+
+	priv->sysc = syscon_regmap_lookup_by_phandle(priv->dev->of_node,
+						     "mediatek,sysc");
+	if (IS_ERR(priv->sysc))
+		return PTR_ERR(priv->sysc);
+
+	ret = reset_control_assert(priv->rstc);
+	if (ret)
+		return ret;
+	usleep_range(60, 120);
+	ret = reset_control_deassert(priv->rstc);
+	if (ret)
+		return ret;
+	usleep_range(1000, 1200);
+
+	/* Setup resets the counters, including on reprobe. */
+	priv->mib_ports = 0;
+	spin_lock_bh(&priv->stats_lock);
+	for (port = 0; port < MT7530_NUM_PORTS; port++)
+		memset(priv->ports[port].mib, 0,
+		       array_size(priv->info->num_mib_counters,
+				  sizeof(*priv->ports[port].mib)));
+	spin_unlock_bh(&priv->stats_lock);
+
+	/* Integrated Ethernet requires RC mode and port 4's embedded PHY. */
+	ret = regmap_update_bits(priv->sysc, 0x14, BIT(8) | GENMASK(15, 14),
+				 BIT(8) | GENMASK(15, 14));
+	if (ret)
+		return ret;
+
+	regmap_write(priv->regmap, MT7620_IMR, ~0);
+	regmap_write(priv->regmap, MT7620_ISR, GENMASK(6, 0));
+	regmap_clear_bits(priv->regmap, 0x3ff0, GENMASK(5, 4));
+	regmap_clear_bits(priv->regmap, 0x7014, GENMASK(28, 24) |
+			  GENMASK(20, 16));
+
+	ret = reset_control_assert(priv->rst_ephy);
+	if (ret)
+		return ret;
+	ret = reset_control_deassert(priv->rst_ephy);
+	if (ret)
+		return ret;
+
+	/* Force mode also forces the link state seen by the switch IRQ.
+	 * Let phylib poll the PHYs and phylink program the resolved settings,
+	 * including manual pause overrides. Keep the SMI clock and preamble.
+	 */
+	regmap_write(priv->regmap, MT7620_PPSC, BIT(30) | (5 << 24));
+	regmap_write(priv->regmap, MT753X_MFC,
+		     BC_FFP(BIT(6)) | UNM_FFP(BIT(6)) | UNU_FFP(BIT(6)) |
+		     MT7530_CPU_EN | MT7530_CPU_PORT(6));
+	/* LOCAL_EN also reflects ordinary flooded frames to their source. */
+	regmap_clear_bits(priv->regmap, MT753X_AGC, LOCAL_EN);
+
+	ds->assisted_learning_on_cpu_port = true;
+	ds->untag_vlan_aware_bridge_pvid = true;
+	ds->mtu_enforcement_ingress = true;
+	ds->ageing_time_min = 2 * 1000;
+	ds->ageing_time_max = 256 * 4096 * 1000;
+
+	for (port = 0; port < MT7530_NUM_PORTS; port++) {
+		priv->ports[port].pm = port == 6 ?
+			PCR_MATRIX(dsa_user_ports(ds)) : 0;
+		regmap_write(priv->regmap, MT753X_PMCR_P(port),
+			     PMCR_IFG_XMIT(1) | PMCR_MAC_MODE |
+			     MT7530_FORCE_MODE | PMCR_BACKOFF_EN |
+			     PMCR_BACKPR_EN);
+		regmap_update_bits(priv->regmap, MT7530_PCR_P(port),
+				   PCR_MATRIX_MASK | PCR_PORT_VLAN_MASK,
+				   port == 6 ? PCR_MATRIX(dsa_user_ports(ds)) |
+				   MT7530_PORT_FALLBACK_MODE : 0);
+		regmap_set_bits(priv->regmap, MT7530_PSC_P(port), SA_DIS);
+		regmap_write(priv->regmap, MT7530_PVC_P(port),
+			     STAG_VPID(ETH_P_8021Q) |
+			     VLAN_ATTR(MT7530_VLAN_TRANSPARENT) |
+			     PVC_EG_TAG(MT7530_VLAN_EG_CONSISTENT));
+		regmap_update_bits(priv->regmap, MT7530_PPBV1_P(port),
+				   G0_PORT_VID_MASK, 0);
+	}
+
+	regmap_update_bits(priv->regmap, MT7620_GMACCR,
+			   MAX_RX_JUMBO_MASK | MAX_RX_PKT_LEN_MASK,
+			   MAX_RX_JUMBO(2) | MAX_RX_PKT_LEN_JUMBO);
+	regmap_set_bits(priv->regmap, 0x4800, GENMASK(30, 24));
+
+	/* Reserve slot zero for VLAN-unaware bridges. */
+	for (port = 0; port < MT7620_NUM_VLANS; port++) {
+		u32 val;
+
+		regmap_write(priv->regmap, MT7530_VAWD1, 0);
+		regmap_write(priv->regmap, MT7530_VAWD2, 0);
+		regmap_write(priv->regmap, MT7530_VTCR,
+			     VTCR_BUSY | VTCR_FUNC(MT7530_VTCR_WR_VID) | port);
+		ret = regmap_read_poll_timeout(priv->regmap, MT7530_VTCR, val,
+					       !(val & VTCR_BUSY), 20, 20000);
+		if (ret)
+			return ret;
+	}
+	priv->vlan_used = BIT(0);
+	priv->vlan_ids[0] = 0;
+	regmap_update_bits(priv->regmap, MT7620_VTIM(0), GENMASK(11, 0), 0);
+	ret = mt7530_setup_vlan0(priv);
+	if (ret)
+		return ret;
+
+	mt753x_trap_frames(priv);
+	return mt7530_fdb_cmd(priv, MT7530_FDB_FLUSH, NULL);
+}
+
 static int
 mt753x_setup(struct dsa_switch *ds)
 {
@@ -3338,8 +3785,14 @@ mt753x_teardown(struct dsa_switch *ds)
 {
 	struct mt7530_priv *priv = ds->priv;
 
-	if (priv->bus)
-		cancel_delayed_work_sync(&priv->stats_work);
+	cancel_delayed_work_sync(&priv->stats_work);
+	if (priv->info->teardown_mdio)
+		priv->info->teardown_mdio(priv);
+}
+
+static bool mt753x_support_eee(struct dsa_switch *ds, int port)
+{
+	return phylink_mac_implements_lpi(ds->phylink_mac_ops);
 }
 
 static int mt753x_set_mac_eee(struct dsa_switch *ds, int port,
@@ -3477,6 +3930,9 @@ static int mt753x_setup_tc(struct dsa_switch *ds, int port,
 {
 	struct mt7530_priv *priv = ds->priv;
 
+	if (!priv->info->setup_tc)
+		return -EOPNOTSUPP;
+
 	return priv->info->setup_tc(ds, port, type, type_data);
 }
 
@@ -3541,7 +3997,7 @@ static const struct dsa_switch_ops mt7530_switch_ops = {
 	.port_mirror_add	= mt753x_port_mirror_add,
 	.port_mirror_del	= mt753x_port_mirror_del,
 	.phylink_get_caps	= mt753x_phylink_get_caps,
-	.support_eee		= dsa_supports_eee,
+	.support_eee		= mt753x_support_eee,
 	.set_mac_eee		= mt753x_set_mac_eee,
 	.conduit_state_change	= mt753x_conduit_state_change,
 	.port_setup_tc		= mt753x_setup_tc,
@@ -3549,6 +4005,12 @@ static const struct dsa_switch_ops mt7530_switch_ops = {
 	.port_hsr_leave		= dsa_port_simple_hsr_leave,
 };
 
+static const struct phylink_mac_ops mt7620_phylink_mac_ops = {
+	.mac_config	= mt753x_phylink_mac_config,
+	.mac_link_down	= mt753x_phylink_mac_link_down,
+	.mac_link_up	= mt753x_phylink_mac_link_up,
+};
+
 static const struct phylink_mac_ops mt753x_phylink_mac_ops = {
 	.mac_select_pcs	= mt753x_phylink_mac_select_pcs,
 	.mac_config	= mt753x_phylink_mac_config,
@@ -3559,6 +4021,29 @@ static const struct phylink_mac_ops mt753x_phylink_mac_ops = {
 };
 
 const struct mt753x_info mt753x_table[] = {
+	[ID_MT7620] = {
+		.id = ID_MT7620,
+		.stats_ops = &mt7620_stats_ops,
+		.setup_mdio = mt7620_setup_mdio,
+		.teardown_mdio = mt7620_teardown_mdio,
+		.phylink_mac_ops = &mt7620_phylink_mac_ops,
+		.phy_iac = MT7620_PHY_IAC,
+		.gmaccr = MT7620_GMACCR,
+		.max_mtu = MT7620_MAX_MTU,
+		.max_rx_pkt_len0 = ETH_FRAME_LEN + ETH_FCS_LEN,
+		.rx_vlan_len = 2 * VLAN_HLEN,
+		.tag_protocol = DSA_TAG_PROTO_MTK_OOB,
+		.cpu_vlan_egress = MT7530_VLAN_EGRESS_TAG,
+		.reset_name = "esw",
+		.num_mib_counters = ARRAY_SIZE(mt7620_mib),
+		.num_vlan_entries = MT7620_NUM_VLANS,
+		.vlan_index = mt7620_vlan_index,
+		.vlan_prepare = mt7620_vlan_prepare,
+		.sw_setup = mt7620_setup,
+		.phy_read_c22 = mt7531_ind_c22_phy_read,
+		.phy_write_c22 = mt7531_ind_c22_phy_write,
+		.mac_port_get_caps = mt7620_mac_port_get_caps,
+	},
 	[ID_MT7621] = {
 		.id = ID_MT7621,
 		.setup_tc = mt7530_setup_tc,
@@ -3720,6 +4205,7 @@ int
 mt7530_probe_common(struct mt7530_priv *priv)
 {
 	struct device *dev = priv->dev;
+	int port;
 
 	priv->ds = devm_kzalloc_obj(dev, *priv->ds);
 	if (!priv->ds)
@@ -3735,6 +4221,25 @@ mt7530_probe_common(struct mt7530_priv *priv)
 	if (!priv->info)
 		return -EINVAL;
 
+	if (priv->info->num_vlan_entries) {
+		priv->vlan_ids = devm_kcalloc(dev, priv->info->num_vlan_entries,
+					      sizeof(*priv->vlan_ids),
+					      GFP_KERNEL);
+		if (!priv->vlan_ids)
+			return -ENOMEM;
+	}
+
+	if (priv->info->num_mib_counters) {
+		for (port = 0; port < MT7530_NUM_PORTS; port++) {
+			priv->ports[port].mib =
+				devm_kcalloc(dev, priv->info->num_mib_counters,
+					     sizeof(*priv->ports[port].mib),
+					     GFP_KERNEL);
+			if (!priv->ports[port].mib)
+				return -ENOMEM;
+		}
+	}
+
 	priv->id = priv->info->id;
 	priv->dev = dev;
 	priv->ds->priv = priv;
diff --git a/drivers/net/dsa/mt7530.h b/drivers/net/dsa/mt7530.h
index d3329ee60134..56c777a31467 100644
--- a/drivers/net/dsa/mt7530.h
+++ b/drivers/net/dsa/mt7530.h
@@ -24,6 +24,7 @@ enum mt753x_id {
 	ID_EN7581 = 4,
 	ID_AN7583 = 5,
 	ID_EN7528 = 6,
+	ID_MT7620 = 7,
 };
 
 #define	NUM_TRGMII_CTRL			5
@@ -424,6 +425,7 @@ enum mt7530_vlan_port_acc_frm {
 #define  MT7531_DIS_CLR			BIT(31)
 
 #define MT7530_GMACCR			0x30e0
+#define MT7620_GMACCR			0x3fe0
 #define  MAX_RX_JUMBO_MASK		GENMASK(5, 2)
 #define  MAX_RX_JUMBO(x)		FIELD_PREP(MAX_RX_JUMBO_MASK, x)
 #define  MAX_RX_PKT_LEN_MASK		GENMASK(1, 0)
@@ -815,6 +817,11 @@ struct mt7530_fdb {
 	bool noarp;
 };
 
+struct mt7530_mib_counter {
+	u64 value;
+	u32 last;
+};
+
 /* struct mt7530_port -	This is the main data structure for holding the state
  *			of the port.
  * @enable:	The status used for show port is enabled or not.
@@ -823,6 +830,7 @@ struct mt7530_fdb {
  *		untagged frames will be assigned to the related VLAN.
  * @sgmii_pcs:	Pointer to PCS instance for SerDes ports
  * @stats:	Cached port statistics for MDIO-connected switches
+ * @mib:	Software extension of narrow hardware counters
  */
 struct mt7530_port {
 	bool enable;
@@ -831,6 +839,7 @@ struct mt7530_port {
 	u16 pvid;
 	struct phylink_pcs *sgmii_pcs;
 	struct rtnl_link_stats64 stats;
+	struct mt7530_mib_counter *mib;
 };
 
 /* Port 5 mode definitions of the MT7530 switch */
@@ -855,15 +864,22 @@ struct mt753x_pcs {
  * @gmaccr:		Global receive frame length register
  * @max_mtu:		Maximum supported IP MTU
  * @max_rx_pkt_len0:	Frame length threshold for RX length mode zero
+ * @rx_vlan_len:		VLAN headroom in the RX length limit
  * @tag_protocol:	CPU port tagging protocol
  * @tag_len:		In-band CPU port tag length
  * @cpu_vlan_egress:	VLAN egress mode of the CPU port
+ * @reset_name:		Name of the MMIO switch reset, or NULL
+ * @num_mib_counters:	Number of narrow counters requiring software extension
+ * @num_vlan_entries:	VID map size, or zero for direct indexing
  * @phylink_mac_ops:	MAC link management operations
  * @lpi_capabilities:	Speeds with supported transmit LPI
  * @pcs_ops:		Holding the pointer to the MAC PCS operations structure
  * @setup_tc:		Optional hardware traffic control operations
+ * @vlan_index:		Map VID to slot, or NULL for direct indexing
+ * @vlan_prepare:	Reserve a VID mapping before adding a table entry
  * @stats_ops:		Counter layout, readout and polling operations
  * @setup_mdio:		Register the internal MDIO bus and its interrupt source
+ * @teardown_mdio:	Release the internal MDIO bus at switch teardown
  * @sw_setup:		Holding the handler to a device initialization
  * @phy_read_c22:	Holding the way reading PHY port using C22
  * @phy_write_c22:	Holding the way writing PHY port using C22
@@ -879,9 +895,13 @@ struct mt753x_info {
 	u32 gmaccr;
 	unsigned int max_mtu;
 	u16 max_rx_pkt_len0;
+	u8 rx_vlan_len;
 	enum dsa_tag_protocol tag_protocol;
 	u8 tag_len;
 	u8 cpu_vlan_egress;
+	const char *reset_name;
+	unsigned int num_mib_counters;
+	unsigned int num_vlan_entries;
 
 	const struct mt7530_stats_ops *stats_ops;
 	const struct phylink_mac_ops *phylink_mac_ops;
@@ -890,7 +910,10 @@ struct mt753x_info {
 
 	int (*setup_tc)(struct dsa_switch *ds, int port,
 			enum tc_setup_type type, void *type_data);
+	int (*vlan_index)(struct mt7530_priv *priv, u16 vid);
+	int (*vlan_prepare)(struct mt7530_priv *priv, u16 vid, bool *allocated);
 	int (*setup_mdio)(struct mt7530_priv *priv);
+	void (*teardown_mdio)(struct mt7530_priv *priv);
 	int (*sw_setup)(struct dsa_switch *ds);
 	int (*phy_read_c22)(struct mt7530_priv *priv, int port, int regnum);
 	int (*phy_write_c22)(struct mt7530_priv *priv, int port, int regnum,
@@ -912,7 +935,8 @@ struct mt753x_info {
  * @ds:			The pointer to the dsa core structure
  * @bus:		The bus used for the device and built-in PHY
  * @regmap:		The regmap instance representing all switch registers
- * @rstc:		The pointer to reset control used by MCM
+ * @rstc:		Reset control for the switch
+ * @rst_ephy:		Reset control for the integrated MT7620 PHYs
  * @core_pwr:		The power supplied into the core
  * @io_pwr:		The power supplied into the I/O
  * @reset:		The descriptor for GPIO line tied to its reset pin
@@ -931,6 +955,11 @@ struct mt753x_info {
  * @stats_lock:		Protects cached per-port stats from concurrent access
  * @stats_work:		Delayed work for polling MIB counters on MDIO switches
  * @stats_last:		Jiffies timestamp of last MIB counter poll
+ * @mib_ports:		MT7620 user ports with active counters
+ * @mib_port_intervals:	MT7620 CPU polls since the last full-port sample
+ * @sysc:		System controller containing the integrated switch mode
+ * @vlan_ids:		VID assigned to each hardware VLAN slot
+ * @vlan_used:		Bitmap of allocated VLAN slots, protected by reg_mutex
  */
 struct mt7530_priv {
 	struct device		*dev;
@@ -938,6 +967,7 @@ struct mt7530_priv {
 	struct mii_bus		*bus;
 	struct regmap		*regmap;
 	struct reset_control	*rstc;
+	struct reset_control	*rst_ephy;
 	struct regulator	*core_pwr;
 	struct regulator	*io_pwr;
 	struct gpio_desc	*reset;
@@ -959,6 +989,11 @@ struct mt7530_priv {
 	spinlock_t stats_lock; /* protects cached stats counters */
 	struct delayed_work stats_work;
 	unsigned long stats_last;
+	unsigned long mib_ports;
+	u8 mib_port_intervals;
+	struct regmap *sysc;
+	u16 *vlan_ids;
+	unsigned long vlan_used;
 };
 
 struct mt7530_hw_vlan_entry {

-- 
2.53.0

