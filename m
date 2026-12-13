From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sun, 13 Dec 2026 00:17:58 +0000
Subject: [PATCH RFC net-next v5 2/6] net: ethernet: mtk_wed: serialize
 hardware lookup with teardown
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mt7620-ethernet-rfc-20261208-v5-2-a301d5ab45d2@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797121085; l=5290;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=2EZ5Axc02hIH/F5SeFkkf0jTk8OZrOmJS9bJzQysH7w=;
 b=89/9p5rrbmHmwNa0bJGHoThvf8FWCxdwrVL7vEB5a6I6J5BzblGyy+h9wLKKfhnUWa9W7DH7i
 34Gmocw67pWCLTYTnDxIyQxqH7kMaXKiFNHH2PrZOrrvPD+Jm2HFhVl
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_wed_attach() drops the RCU read lock before taking hw_lock.
Waiting for an RCU grace period in mtk_wed_exit() therefore does
not drain an attach walking the MACs in mtk_eth_set_dma_device().
The flow callbacks also fetch the hardware pointer before locking.

Remove the hardware under hw_lock and move the flow lookups under
the same lock. Do not publish WED until the last fallible step in
Ethernet probe has succeeded. Otherwise an attach can also see a
partially constructed MAC or race with probe rollback.

Sashiko identified the teardown race in the previous RFC. Inspection
with OpenAI Codex confirmed the RCU and mutex ordering above. This
covers lookup and attach, not the lifetime of an already attached
WLAN client. Compile-tested with WED enabled on arm64 and x86. No
runtime reproduction, WED hardware test or kernel selftest was done.

Fixes: 804775dfc288 ("net: ethernet: mtk_eth_soc: add support for Wireless Ethernet Dispatch (WED)")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 53 ++++++++++++++---------------
 drivers/net/ethernet/mediatek/mtk_wed.c     | 11 +++---
 2 files changed, 33 insertions(+), 31 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 37c68311a7f4..c68e64d2102c 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -5253,30 +5253,9 @@ static int mtk_probe(struct platform_device *pdev)
 		}
 	}
 
-	if (eth->soc->offload_version) {
-		for (i = 0;; i++) {
-			struct device_node *np;
-			phys_addr_t wdma_phy;
-			u32 wdma_base;
-
-			if (i >= ARRAY_SIZE(eth->soc->reg_map->wdma_base))
-				break;
-
-			np = of_parse_phandle(pdev->dev.of_node,
-					      "mediatek,wed", i);
-			if (!np)
-				break;
-
-			wdma_base = eth->soc->reg_map->wdma_base[i];
-			wdma_phy = res ? res->start + wdma_base : 0;
-			mtk_wed_add_hw(np, eth, eth->base + wdma_base,
-				       wdma_phy, i);
-		}
-	}
-
 	err = mtk_get_irqs(pdev, eth);
 	if (err)
-		goto err_wed_exit;
+		goto err_destroy_sgmii;
 
 	for (i = 0; i < ARRAY_SIZE(eth->clks); i++) {
 		eth->clks[i] = devm_clk_get(eth->dev,
@@ -5284,13 +5263,13 @@ static int mtk_probe(struct platform_device *pdev)
 		if (IS_ERR(eth->clks[i])) {
 			if (PTR_ERR(eth->clks[i]) == -EPROBE_DEFER) {
 				err = -EPROBE_DEFER;
-				goto err_wed_exit;
+				goto err_destroy_sgmii;
 			}
 			if (eth->soc->required_clks & BIT_ULL(i)) {
 				dev_err(&pdev->dev, "clock %s not found\n",
 					mtk_clks_source_name[i]);
 				err = -EINVAL;
-				goto err_wed_exit;
+				goto err_destroy_sgmii;
 			}
 			eth->clks[i] = NULL;
 		}
@@ -5301,7 +5280,7 @@ static int mtk_probe(struct platform_device *pdev)
 
 	err = mtk_hw_init(eth, false);
 	if (err)
-		goto err_wed_exit;
+		goto err_destroy_sgmii;
 
 	eth->hwlro = MTK_HAS_CAPS(eth->soc->caps, MTK_HWLRO);
 
@@ -5396,6 +5375,28 @@ static int mtk_probe(struct platform_device *pdev)
 				   eth->netdev[i]->base_addr, eth->irq[MTK_FE_IRQ_SHARED]);
 	}
 
+	/* WED attach can walk the MACs via mtk_eth_set_dma_device(). */
+	if (eth->soc->offload_version) {
+		for (i = 0;; i++) {
+			struct device_node *np;
+			phys_addr_t wdma_phy;
+			u32 wdma_base;
+
+			if (i >= ARRAY_SIZE(eth->soc->reg_map->wdma_base))
+				break;
+
+			np = of_parse_phandle(pdev->dev.of_node,
+					      "mediatek,wed", i);
+			if (!np)
+				break;
+
+			wdma_base = eth->soc->reg_map->wdma_base[i];
+			wdma_phy = res ? res->start + wdma_base : 0;
+			mtk_wed_add_hw(np, eth, eth->base + wdma_base,
+				       wdma_phy, i);
+		}
+	}
+
 	platform_set_drvdata(pdev, eth);
 	schedule_delayed_work(&eth->reset.monitor_work,
 			      MTK_DMA_MONITOR_TIMEOUT);
@@ -5420,8 +5421,6 @@ static int mtk_probe(struct platform_device *pdev)
 err_free_dev:
 	mtk_free_dev(eth);
 	mtk_hw_deinit(eth);
-err_wed_exit:
-	mtk_wed_exit();
 err_destroy_sgmii:
 	mtk_sgmii_destroy(eth);
 
diff --git a/drivers/net/ethernet/mediatek/mtk_wed.c b/drivers/net/ethernet/mediatek/mtk_wed.c
index 0f215dd3d2d4..880d57608b5d 100644
--- a/drivers/net/ethernet/mediatek/mtk_wed.c
+++ b/drivers/net/ethernet/mediatek/mtk_wed.c
@@ -2650,11 +2650,11 @@ mtk_wed_irq_set_mask(struct mtk_wed_device *dev, u32 mask)
 
 int mtk_wed_flow_add(int index)
 {
-	struct mtk_wed_hw *hw = hw_list[index];
+	struct mtk_wed_hw *hw;
 	int ret = 0;
 
 	mutex_lock(&hw_lock);
-
+	hw = hw_list[index];
 	if (!hw || !hw->wed_dev) {
 		ret = -ENODEV;
 		goto out;
@@ -2681,10 +2681,10 @@ int mtk_wed_flow_add(int index)
 
 void mtk_wed_flow_remove(int index)
 {
-	struct mtk_wed_hw *hw = hw_list[index];
+	struct mtk_wed_hw *hw;
 
 	mutex_lock(&hw_lock);
-
+	hw = hw_list[index];
 	if (!hw || !hw->wed_dev)
 		goto out;
 
@@ -2913,6 +2913,8 @@ void mtk_wed_exit(void)
 
 	synchronize_rcu();
 
+	/* attach drops its RCU read lock before looking up the hardware. */
+	mutex_lock(&hw_lock);
 	for (i = 0; i < ARRAY_SIZE(hw_list); i++) {
 		struct mtk_wed_hw *hw;
 
@@ -2926,4 +2928,5 @@ void mtk_wed_exit(void)
 		of_node_put(hw->node);
 		kfree(hw);
 	}
+	mutex_unlock(&hw_lock);
 }

-- 
2.53.0

