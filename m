From: Hank Liou <hank.liou@mediatek.com>
Date: Fri, 11 Dec 2026 10:13:38 +0800
Subject: [PATCH v2] drm/mediatek: dp: Order bridge detach before remove
 with a device link
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-mtk-dp-hpd-irq-v2-1-5c5ea04bd70c@mediatek.com>
X-B4-Tracking: v=1; b=H4sIAFFcG2sC/3XMQQ6CMBCF4auQWTumLbFUV97DsAA6tRNSwJY0G
 sLdrexd/i953waJIlOCW7VBpMyJ56mEOlUw+G56ErItDUooLaXSGNYR7YJ+scjxhRc3mF67RpE
 mKKclkuP3AT7a0p7TOsfP4Wf5W/9SWaJE0Rut66sRTa3ugSx3K43nYQ7Q7vv+BZQr7havAAAA
X-Change-ID: 20261126-mtk-dp-hpd-irq-5fc8b6f72e6e
To: Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 CK Hu <ck.hu@mediatek.com>, Jitao Shi <jitao.shi@mediatek.com>, 
 dri-devel@lists.freedesktop.org, linux-mediatek@lists.infradead.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Hank Liou <hank.liou@mediatek.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796955217; l=2684;
 i=hank.liou@mediatek.com; s=20261126; h=from:subject:message-id;
 bh=VGRPbb0OLS0d/Psg8Uw6zSxehT+3JVjT3RiyQHtyzM8=;
 b=Ym0yIYb3QaRQ32vrQG73RpfubaSm+eL4p5YTBg8F/UxwPOvuA73+X9aoFBNiO/YJoOkU9xPiT
 3jh9R4dyk+0CEEhBOc2UZoHHbdYUixGet/o8AnLUw70szBwX+VrtGA3
X-Developer-Key: i=hank.liou@mediatek.com; a=ed25519;
 pk=oQN2zU+HMrJQgqX4bhL5CVRrBmac4amZ/53yK20L/6M=
X-Endpoint-Received: by B4 Relay for hank.liou@mediatek.com/20261126 with auth_id=1646
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_dp_remove() cancels debounce_timer while the HPD IRQ that re-arms
it stays enabled until devres frees it, so an HPD edge after the
cancellation can re-arm the timer and let it fire after struct mtk_dp
is freed.

.detach already disables the HPD IRQ. Add a device link in .attach so
the DRM device is unbound first and .detach runs before .remove, and
cancel the timer in .detach once the IRQ is disabled.

Fixes: 4652e95e7ea6 ("drm/mediatek: dp: Add hpd debounce")
Signed-off-by: Hank Liou <hank.liou@mediatek.com>
---
Make .detach run before .remove with a device link, and cancel the debounce timer in .detach.

Tested on an MT8188 Chromebook (Ciri) with a ChromeOS 6.1 backport:
- unbinding the DP device runs .detach before .remove (checked with ftrace)
- after .detach, replugging the monitor leaves the HPD interrupt count unchanged
- suspend/resume (5 cycles) and monitor hotplug work as before
---
Changes in v2:
- Add a device link between the DRM device and mtk_dp in .attach so .detach runs before .remove.
- Cancel the debounce timer in .detach after the HPD IRQ is disabled.
- Drop the v1 change in mtk_dp_remove(), now covered by .detach.
- Take the device link before the HPD IRQ is enabled in .attach, which keeps the error path simple.
- Link to v1: https://lore.kernel.org/r/20261126-mtk-dp-hpd-irq-v1-1-0b8663980732@mediatek.com
---
 drivers/gpu/drm/mediatek/mtk_dp.c | 12 ++++++++++++
 1 file changed, 12 insertions(+)

diff --git a/drivers/gpu/drm/mediatek/mtk_dp.c b/drivers/gpu/drm/mediatek/mtk_dp.c
index 974c4fff6f..7730d91869 100644
--- a/drivers/gpu/drm/mediatek/mtk_dp.c
+++ b/drivers/gpu/drm/mediatek/mtk_dp.c
@@ -2329,6 +2329,17 @@ static int mtk_dp_bridge_attach(struct drm_bridge *bridge,
 		return ret;
 	}
 
+	/*
+	 * The DRM device uses this bridge until drm_encoder_cleanup() calls
+	 * .detach. Make it a consumer so it is always unbound before us and
+	 * .detach runs before .remove.
+	 */
+	if (!device_link_add(bridge->dev->dev, mtk_dp->dev,
+			     DL_FLAG_AUTOREMOVE_CONSUMER)) {
+		ret = -EINVAL;
+		goto err_aux_register;
+	}
+
 	ret = mtk_dp_poweron(mtk_dp);
 	if (ret)
 		goto err_aux_register;
@@ -2367,6 +2378,7 @@ static void mtk_dp_bridge_detach(struct drm_bridge *bridge)
 	if (mtk_dp->bridge.type != DRM_MODE_CONNECTOR_eDP) {
 		mtk_dp_hwirq_enable(mtk_dp, false);
 		disable_irq(mtk_dp->irq);
+		timer_delete_sync(&mtk_dp->debounce_timer);
 	}
 	mtk_dp->drm_dev = NULL;
 	mtk_dp_poweroff(mtk_dp);

---
base-commit: ebb7a8dc1e74c705daffe11c2faf38ec2628f838
change-id: 20261126-mtk-dp-hpd-irq-5fc8b6f72e6e

Best regards,
-- 
Hank Liou <hank.liou@mediatek.com>

