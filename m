From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:05 +0530
Subject: [PATCH 4/4] mailbox: mtk-vcp-mailbox: Enable the interrupt with
 the channel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-vcp-mbox-fixes-v1-4-1718fed60012@yahoo.com>
References: <20261213-aries-vcp-mbox-fixes-v1-0-1718fed60012@yahoo.com>
In-Reply-To: <20261213-aries-vcp-mbox-fixes-v1-0-1718fed60012@yahoo.com>
To: Jassi Brar <jassisinghbrar@gmail.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jjian Zhou <jjian.zhou@mediatek.com>, Chen-Yu Tsai <wenst@chromium.org>
Cc: linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150781; l=2384;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=QAECQpiqdXmNVtL2ucAnDfoMQoaSjOoYZn8eGPvOUhY=;
 b=btL0MYlovLC3lug4AA4MarrsT60firMQ8fc8SXaQLmXS4svZgi4TcbDVNCQNRb3EtYFAYLxFI
 E5gVDC/N9+2BY9XppvWg4cZEi/VkBUsEA1S+N/84T4qxoou8qhpzfRG
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The firmware may send a message before any client has requested the
channel, which the mailbox core then delivers to no one. Only enable the
interrupt while the channel is in use.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/mailbox/mtk-vcp-mailbox.c | 31 +++++++++++++++++++++++++------
 1 file changed, 25 insertions(+), 6 deletions(-)

diff --git a/drivers/mailbox/mtk-vcp-mailbox.c b/drivers/mailbox/mtk-vcp-mailbox.c
index 8c04b36aba98..10f815f62ba3 100644
--- a/drivers/mailbox/mtk-vcp-mailbox.c
+++ b/drivers/mailbox/mtk-vcp-mailbox.c
@@ -21,6 +21,7 @@ struct mtk_vcp_mbox {
 	const struct mtk_vcp_mbox_cfg *cfg;
 	struct mtk_ipi_info ipi_recv;
 	struct mbox_chan chans;
+	int irq;
 };
 
 struct mtk_vcp_mbox_cfg {
@@ -95,9 +96,26 @@ static bool mtk_vcp_mbox_last_tx_done(struct mbox_chan *chan)
 	return !(readl(priv->base + priv->cfg->set_in) & BIT(ipi_info->index));
 }
 
+static int mtk_vcp_mbox_startup(struct mbox_chan *chan)
+{
+	struct mtk_vcp_mbox *priv = chan->con_priv;
+
+	enable_irq(priv->irq);
+	return 0;
+}
+
+static void mtk_vcp_mbox_shutdown(struct mbox_chan *chan)
+{
+	struct mtk_vcp_mbox *priv = chan->con_priv;
+
+	disable_irq(priv->irq);
+}
+
 static const struct mbox_chan_ops mtk_vcp_mbox_chan_ops = {
 	.send_data	= mtk_vcp_mbox_send_data,
 	.last_tx_done	= mtk_vcp_mbox_last_tx_done,
+	.startup	= mtk_vcp_mbox_startup,
+	.shutdown	= mtk_vcp_mbox_shutdown,
 };
 
 static int mtk_vcp_mbox_probe(struct platform_device *pdev)
@@ -105,7 +123,7 @@ static int mtk_vcp_mbox_probe(struct platform_device *pdev)
 	struct device *dev = &pdev->dev;
 	struct mtk_vcp_mbox *priv;
 	struct mbox_controller *mbox;
-	int ret, irq;
+	int ret;
 
 	priv = devm_kzalloc_obj(dev, *priv);
 	if (!priv)
@@ -138,12 +156,13 @@ static int mtk_vcp_mbox_probe(struct platform_device *pdev)
 
 	platform_set_drvdata(pdev, priv);
 
-	irq = platform_get_irq(pdev, 0);
-	if (irq < 0)
-		return irq;
+	priv->irq = platform_get_irq(pdev, 0);
+	if (priv->irq < 0)
+		return priv->irq;
 
-	ret = devm_request_threaded_irq(dev, irq, NULL,
-					mtk_vcp_mbox_irq_thread, IRQF_ONESHOT,
+	ret = devm_request_threaded_irq(dev, priv->irq, NULL,
+					mtk_vcp_mbox_irq_thread,
+					IRQF_ONESHOT | IRQF_NO_AUTOEN,
 					dev_name(dev), priv);
 	if (ret < 0)
 		return ret;

-- 
2.56.1

