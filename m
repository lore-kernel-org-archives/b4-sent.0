From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:02 +0530
Subject: [PATCH 1/4] mailbox: mtk-vcp-mailbox: Clear the interrupt before
 delivering the message
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-vcp-mbox-fixes-v1-1-1718fed60012@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150781; l=1573;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=htCOc2+yAX30Gsv9MiFZFqenAeZvAE1aJJhuOG6qPh8=;
 b=9KT4+F/5vHNHPEg8yt62Rl59JwGyvqoG1C8rBsfjMz1K104fc5x7a8O+2OYlvEgZXGNpmak70
 EEkFuyjJSnwDFUGPglzQdMcBb8RkVBhfMxiXWnIVNW4MF1f53tdqjkP
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The interrupt is cleared after the client callback returns. A client may
reply from the callback, and the firmware may then answer on the same
bit before it is cleared: that interrupt is then lost.

Clear the interrupt once the message is copied, before delivering it,
and don't deliver anything when no interrupt is pending.

Fixes: b562abd95672 ("mailbox: mediatek: Add mtk-vcp-mailbox driver")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/mailbox/mtk-vcp-mailbox.c | 11 ++++++++---
 1 file changed, 8 insertions(+), 3 deletions(-)

diff --git a/drivers/mailbox/mtk-vcp-mailbox.c b/drivers/mailbox/mtk-vcp-mailbox.c
index fa1f7117393b..0732767b906b 100644
--- a/drivers/mailbox/mtk-vcp-mailbox.c
+++ b/drivers/mailbox/mtk-vcp-mailbox.c
@@ -34,14 +34,19 @@ static irqreturn_t mtk_vcp_mbox_irq_thread(int irq, void *data)
 
 	/* get irq status */
 	priv->ipi_recv.irq_status = readl(priv->base + priv->cfg->clr_out);
+	if (!priv->ipi_recv.irq_status)
+		return IRQ_NONE;
 
 	__ioread32_copy(priv->ipi_recv.msg, priv->base,
 			MTK_VCP_MBOX_SLOT_MAX_SIZE / 4);
 
-	mbox_chan_received_data(&priv->chans, &priv->ipi_recv);
-
-	/* clear irq status */
+	/*
+	 * A client can reply as soon as it gets the message: clear the
+	 * interrupt before the firmware can send the next message on it.
+	 */
 	writel(priv->ipi_recv.irq_status, priv->base + priv->cfg->clr_out);
+	readl(priv->base + priv->cfg->clr_out);
+	mbox_chan_received_data(&priv->chans, &priv->ipi_recv);
 
 	return IRQ_HANDLED;
 }

-- 
2.56.1

