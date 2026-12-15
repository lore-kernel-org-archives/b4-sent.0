From: Karp Arabachyan <karpacho8@gmail.com>
Date: Tue, 15 Dec 2026 12:10:48 +0300
Subject: [PATCH 1/2] drm/mediatek: ovl: Disable the interrupt at probe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-mtk-drm-probe-order-v1-1-67d5723e5fba@gmail.com>
References: <20261215-mtk-drm-probe-order-v1-0-67d5723e5fba@gmail.com>
In-Reply-To: <20261215-mtk-drm-probe-order-v1-0-67d5723e5fba@gmail.com>
To: Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: Rex-BC Chen <rex-bc.chen@mediatek.com>, dri-devel@lists.freedesktop.org, 
 linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, stable@vger.kernel.org, 
 Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797325850; l=1936;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=3LS+vOkmZg0bRQ6qKfdLa5CRjSrcCITN4J2SQ8vyTKg=;
 b=D6oVpjBmhgK+jVvYvaDOIw4nHfI0hz/t1sTQpB3EPuvLRiVCTIqRoRmnbGburTm89eNZqqf2v
 Po5Nra/+BG+AB4IEq8WU5DUmDlsri1gqd//uJhY4hAUwxB2fGJbDyey
X-Developer-Key: i=karpacho8@gmail.com; a=ed25519;
 pk=isAeDsLzAggQuxLMx36bYb1MGG32Hqe0nigmU/noZRY=
X-Endpoint-Received: by B4 Relay for karpacho8@gmail.com/20261214 with auth_id=1881
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_crtc_create() registers mtk_crtc_ddp_irq() as the vblank callback
of its components before it initializes the crtc, and the crtc gets
its state only later, at the mode config reset. From then on the OVL
interrupt handler calls the callback whenever the frame done interrupt
fires, but the OVL driver leaves the interrupt as it found it until
vblank is first enabled.

A bootloader that keeps a splash screen up may leave the interrupt
enabled, as the one of the Samsung Galaxy A13 (MT6768) does. A frame
done interrupt during the bind then reaches mtk_crtc_ddp_irq() before
the crtc is initialized, which dereferences crtc->dev while it is
still NULL.

Disable and clear the interrupt at probe, as the RDMA driver does.
mtk_ovl_enable_vblank() enables it when DRM turns vblank on.

Fixes: b74d921b900b ("drm/mediatek: Add vblank register/unregister callback functions")
Cc: stable@vger.kernel.org
Signed-off-by: Karp Arabachyan <karpacho8@gmail.com>
---
 drivers/gpu/drm/mediatek/mtk_disp_ovl.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/gpu/drm/mediatek/mtk_disp_ovl.c b/drivers/gpu/drm/mediatek/mtk_disp_ovl.c
index efa19d02c..eab5013b2 100644
--- a/drivers/gpu/drm/mediatek/mtk_disp_ovl.c
+++ b/drivers/gpu/drm/mediatek/mtk_disp_ovl.c
@@ -637,6 +637,14 @@ static int mtk_disp_ovl_probe(struct platform_device *pdev)
 	priv->data = of_device_get_match_data(dev);
 	platform_set_drvdata(pdev, priv);
 
+	/*
+	 * Disable and clear pending interrupts: the vblank callback is
+	 * registered when the crtc is created, before it has a state, and a
+	 * bootloader showing a splash screen may have left the interrupt on.
+	 */
+	writel(0x0, priv->regs + DISP_REG_OVL_INTEN);
+	writel(0x0, priv->regs + DISP_REG_OVL_INTSTA);
+
 	ret = devm_request_irq(dev, irq, mtk_disp_ovl_irq_handler,
 			       IRQF_TRIGGER_NONE, dev_name(dev), priv);
 	if (ret < 0)

-- 
2.53.0

