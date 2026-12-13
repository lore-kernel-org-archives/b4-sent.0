From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sun, 13 Dec 2026 00:17:59 +0000
Subject: [PATCH RFC net-next v5 3/6] net: ethernet: mtk_eth_soc: unregister
 the MACs together on removal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mt7620-ethernet-rfc-20261208-v5-3-a301d5ab45d2@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797121085; l=6312;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=pZ+P7zoBU2h4g86pI3TqAv1JjsacLM3piwhk8+bvSTk=;
 b=RrKiHqQ2uzhrjIizcJesY86V7LvaZ/1nUs11jHygqhIUrTjukZ9suXm4IM8NWJmwKT3kccvuS
 iQnfcBn8262APbMWJ4Sb+fPsFtHI/bFXoV2xPbWAbTJyjri8DyQLPIH
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_remove() calls mtk_stop() on every MAC, open or not, and then
unregisters the net_devices, which runs ndo_stop once more for those
that were up. A closed MAC gets a phylink_stop() and a dma_refcnt
decrement that no open ever matched, and an open MAC is stopped twice.
The hardware is also deinitialised and the NAPI instances deleted
before the net_devices are unregistered, while the reset work and the
interrupt handlers can still run.

Unregister all registered MACs together, including on partial probe
failure. The last close stops the shared DMA and releases outstanding
TX buffers. Unregistering one MAC at a time could otherwise mask the
shared IRQs in ndo_uninit and wait for device references before the
last MAC has a chance to close.

Disable and drain the monitor and reset work before taking RTNL.
Release the IRQs before deleting NAPI, shut WED down before freeing
the MACs and keep the clocks enabled through the last register access.

Found by code inspection with OpenAI Codex. Sashiko identified the
multi-MAC ordering problem in the previous RFC. A host test of the
unregister loop with a model of netif_close_many() checked that all
running MACs close before the first uninit. With the full series on
a ZBT WE826-T2 (MT7620A), I unbound the switch, unbound and rebound
the FE with the interface up and down, and checked traffic after
rebinding. No pre-fix hang was reproduced. No multi-MAC hardware
test or kernel selftest was run.

Fixes: 79e9a4143852 ("net: ethernet: mediatek: fix issue of driver removal with interface is up")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 79 ++++++++++++++---------------
 1 file changed, 37 insertions(+), 42 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index c68e64d2102c..6267e3b67f33 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -4516,6 +4516,8 @@ static int mtk_free_dev(struct mtk_eth *eth)
 			unregister_netdevice_notifier(&mac->device_notifier);
 		phylink_destroy(mac->phylink);
 		free_netdev(eth->netdev[i]);
+		eth->netdev[i] = NULL;
+		eth->mac[i] = NULL;
 	}
 
 	for (i = 0; i < ARRAY_SIZE(eth->dsa_meta); i++) {
@@ -4527,21 +4529,35 @@ static int mtk_free_dev(struct mtk_eth *eth)
 	return 0;
 }
 
-static int mtk_unreg_dev(struct mtk_eth *eth)
+static void mtk_free_irqs(struct mtk_eth *eth)
 {
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SHARED_INT)) {
+		devm_free_irq(eth->dev, eth->irq[MTK_FE_IRQ_SHARED], eth);
+	} else {
+		devm_free_irq(eth->dev, eth->irq[MTK_FE_IRQ_TX], eth);
+		devm_free_irq(eth->dev, eth->irq[MTK_FE_IRQ_RX], eth);
+	}
+}
+
+static void mtk_unreg_dev(struct mtk_eth *eth)
+{
+	LIST_HEAD(unreg_list);
 	int i;
 
-	for (i = 0; i < MTK_MAX_DEVS; i++) {
-		if (!eth->netdev[i])
-			continue;
+	/* The monitor and TX watchdog can both queue a reset. */
+	disable_delayed_work_sync(&eth->reset.monitor_work);
+	disable_work_sync(&eth->pending_work);
 
-		if (eth->netdev[i]->reg_state != NETREG_REGISTERED)
-			continue;
+	/* Stop all users of the shared DMA before the first ndo_uninit. */
+	rtnl_lock();
+	for (i = 0; i < MTK_MAX_DEVS; i++) {
+		struct net_device *dev = eth->netdev[i];
 
-		unregister_netdev(eth->netdev[i]);
+		if (dev && dev->reg_state == NETREG_REGISTERED)
+			unregister_netdevice_queue(dev, &unreg_list);
 	}
-
-	return 0;
+	unregister_netdevice_many(&unreg_list);
+	rtnl_unlock();
 }
 
 static void mtk_sgmii_destroy(struct mtk_eth *eth)
@@ -4552,17 +4568,6 @@ static void mtk_sgmii_destroy(struct mtk_eth *eth)
 		mtk_pcs_lynxi_destroy(eth->sgmii_pcs[i]);
 }
 
-static int mtk_cleanup(struct mtk_eth *eth)
-{
-	mtk_sgmii_destroy(eth);
-	mtk_unreg_dev(eth);
-	mtk_free_dev(eth);
-	cancel_work_sync(&eth->pending_work);
-	cancel_delayed_work_sync(&eth->reset.monitor_work);
-
-	return 0;
-}
-
 static int mtk_get_link_ksettings(struct net_device *ndev,
 				  struct ethtool_link_ksettings *cmd)
 {
@@ -5313,6 +5318,8 @@ static int mtk_probe(struct platform_device *pdev)
 		err = devm_request_irq(eth->dev, eth->irq[MTK_FE_IRQ_RX],
 				       mtk_handle_irq_rx, 0,
 				       dev_name(eth->dev), eth);
+		if (err)
+			devm_free_irq(eth->dev, eth->irq[MTK_FE_IRQ_TX], eth);
 	}
 	if (err)
 		goto err_free_dev;
@@ -5321,7 +5328,7 @@ static int mtk_probe(struct platform_device *pdev)
 	if (!MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628)) {
 		err = mtk_mdio_init(eth);
 		if (err)
-			goto err_free_dev;
+			goto err_free_irqs;
 	}
 
 	if (eth->soc->offload_version) {
@@ -5406,18 +5413,15 @@ static int mtk_probe(struct platform_device *pdev)
 err_unreg_netdev:
 	mtk_unreg_dev(eth);
 err_deinit_ppe:
-	/* A netdev opened while probe was still registering can have queued
-	 * the frame-engine reset worker, which takes rtnl and drives the
-	 * hardware; cancel it before anything below is torn down.
-	 */
-	cancel_work_sync(&eth->pending_work);
+	mtk_ppe_deinit(eth);
+	mtk_mdio_cleanup(eth);
+err_free_irqs:
+	mtk_free_irqs(eth);
 	if (eth->dummy_dev) {
 		netif_napi_del(&eth->tx_napi);
 		netif_napi_del(&eth->rx_napi);
 		free_netdev(eth->dummy_dev);
 	}
-	mtk_ppe_deinit(eth);
-	mtk_mdio_cleanup(eth);
 err_free_dev:
 	mtk_free_dev(eth);
 	mtk_hw_deinit(eth);
@@ -5430,26 +5434,17 @@ static int mtk_probe(struct platform_device *pdev)
 static void mtk_remove(struct platform_device *pdev)
 {
 	struct mtk_eth *eth = platform_get_drvdata(pdev);
-	struct mtk_mac *mac;
-	int i;
-
-	/* stop all devices to make sure that dma is properly shut down */
-	for (i = 0; i < MTK_MAX_DEVS; i++) {
-		if (!eth->netdev[i])
-			continue;
-		mtk_stop(eth->netdev[i]);
-		mac = netdev_priv(eth->netdev[i]);
-		phylink_disconnect_phy(mac->phylink);
-	}
 
+	mtk_unreg_dev(eth);
 	mtk_wed_exit();
-	mtk_hw_deinit(eth);
-
+	mtk_free_irqs(eth);
 	netif_napi_del(&eth->tx_napi);
 	netif_napi_del(&eth->rx_napi);
-	mtk_cleanup(eth);
+	mtk_free_dev(eth);
+	mtk_sgmii_destroy(eth);
 	free_netdev(eth->dummy_dev);
 	mtk_mdio_cleanup(eth);
+	mtk_hw_deinit(eth);
 }
 
 static const struct mtk_soc_data mt2701_data = {

-- 
2.53.0

