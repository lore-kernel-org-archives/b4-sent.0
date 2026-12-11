From: Gleb Pesin <dormancygrace@gmail.com>
Date: Fri, 11 Dec 2026 22:28:38 +0000
Subject: [PATCH RFC net-next v4 2/5] net: ethernet: mtk_eth_soc: let
 unregister_netdev() stop MACs on removal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-mt7620-ethernet-rfc-20261208-v4-2-9c7c415f278f@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797028117; l=3278;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=Y04dtZNYGIZtThKMz0VaF8axTS2A62FPP04Wwl8e9+8=;
 b=OEmknTceCNFl8jTfPrKfoG81ZTukWjUzEZ2GHlGmAJUpGt7KD7dMYt1OB4JROw05IyotmBsNT
 71WJTcS7KSWD+516IMCmFeNSeF2hHR7iyP+k95X4r+QhbQVAvBealxJ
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

Disable the monitor first, then disable and drain reset work before
unregistering the devices. The TX watchdog can also queue reset work
while the devices are registered. Let unregister_netdev() stop each
running MAC, release the interrupt handlers before deleting NAPI, and
keep the FE clock enabled until the last register access is complete.

Found by code inspection. Driver unbind and rebind were tested on
MT7620A hardware with an out-of-tree port that shares this path; other
MediaTek SoCs were not tested.

Fixes: 79e9a4143852 ("net: ethernet: mediatek: fix issue of driver removal with interface is up")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 38 +++++++++++------------------
 1 file changed, 14 insertions(+), 24 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 4d2baee8a645..17cd8062b2be 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -4554,17 +4554,6 @@ static void mtk_sgmii_destroy(struct mtk_eth *eth)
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
@@ -5433,26 +5422,27 @@ static int mtk_probe(struct platform_device *pdev)
 static void mtk_remove(struct platform_device *pdev)
 {
 	struct mtk_eth *eth = platform_get_drvdata(pdev);
-	struct mtk_mac *mac;
-	int i;
 
-	/* stop all devices to make sure that dma is properly shut down */
-	for (i = 0; i < MTK_MAX_DEVS; i++) {
-		if (!eth->netdev[i])
-			continue;
-		mtk_stop(eth->netdev[i]);
-		mac = netdev_priv(eth->netdev[i]);
-		phylink_disconnect_phy(mac->phylink);
-	}
+	/* The monitor and TX watchdog can both queue a reset. */
+	disable_delayed_work_sync(&eth->reset.monitor_work);
+	disable_work_sync(&eth->pending_work);
+	mtk_unreg_dev(eth);
 
-	mtk_wed_exit();
-	mtk_hw_deinit(eth);
+	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SHARED_INT)) {
+		devm_free_irq(eth->dev, eth->irq[MTK_FE_IRQ_SHARED], eth);
+	} else {
+		devm_free_irq(eth->dev, eth->irq[MTK_FE_IRQ_TX], eth);
+		devm_free_irq(eth->dev, eth->irq[MTK_FE_IRQ_RX], eth);
+	}
 
 	netif_napi_del(&eth->tx_napi);
 	netif_napi_del(&eth->rx_napi);
-	mtk_cleanup(eth);
+	mtk_free_dev(eth);
+	mtk_sgmii_destroy(eth);
 	free_netdev(eth->dummy_dev);
+	mtk_wed_exit();
 	mtk_mdio_cleanup(eth);
+	mtk_hw_deinit(eth);
 }
 
 static const struct mtk_soc_data mt2701_data = {

-- 
2.53.0

