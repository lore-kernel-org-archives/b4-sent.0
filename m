From: Alex Novak <alx.linux.dev@gmail.com>
Date: Sat, 02 Jan 2027 01:33:38 +0100
Subject: [PATCH 1/2] drm/mediatek: ovl: enable SMI ID on MT8173
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mt8173-disp-qos-v1-1-7e7a764fc3d4@gmail.com>
References: <20270102-mt8173-disp-qos-v1-0-7e7a764fc3d4@gmail.com>
In-Reply-To: <20270102-mt8173-disp-qos-v1-0-7e7a764fc3d4@gmail.com>
To: Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: dri-devel@lists.freedesktop.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, Alex Novak <alx.linux.dev@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798850017; l=1150;
 i=alx.linux.dev@gmail.com; s=20261226; h=from:subject:message-id;
 bh=8YX7qncIsIO4R/z8DpbfMxOxfDT+uQnXaDMH+epV89M=;
 b=QANYHFXAV0n9ycJ3kHRgI3e5Iw2VOlhgWtjr9qfoDVwh+OLJpzxopXQEIoxcJ48dEF4kedFU3
 WS9cERi7rVyDzB7+e6CElxqQzC4RJQGxwzppr8tiix4yC/H34BUNvAl
X-Developer-Key: i=alx.linux.dev@gmail.com; a=ed25519;
 pk=G7jVgBc7XKQx+3Ek60SH4eVBlzoE+8TqkQ686Par6xk=
X-Endpoint-Received: by B4 Relay for alx.linux.dev@gmail.com/20261226 with auth_id=2002
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MT8173 OVL currently leaves .smi_id_en unset, unlike MT8167, MT8192
and MT8195. Without enabling the SMI ID bit in
DISP_REG_OVL_DATAPATH_CON, OVL layer transactions lack SMI ID tagging
for proper arbitration/QoS handling on the memory bus.

Set .smi_id_en = true in mt8173_ovl_driver_data to match the other
MediaTek SoCs and help prevent DISP_RDMA0 FIFO underflows under heavy
concurrent memory traffic on Xiaomi Mi Pad 3 (MT8176, 1536x2048@60
dual-DSI panel).

Signed-off-by: Alex Novak <alx.linux.dev@gmail.com>
---
 drivers/gpu/drm/mediatek/mtk_disp_ovl.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/gpu/drm/mediatek/mtk_disp_ovl.c b/drivers/gpu/drm/mediatek/mtk_disp_ovl.c
index efa19d02c..ea6eb4da0 100644
--- a/drivers/gpu/drm/mediatek/mtk_disp_ovl.c
+++ b/drivers/gpu/drm/mediatek/mtk_disp_ovl.c
@@ -685,6 +685,7 @@ static const struct mtk_disp_ovl_data mt8173_ovl_driver_data = {
 	.gmc_bits = 8,
 	.layer_nr = 4,
 	.fmt_rgb565_is_0 = true,
+	.smi_id_en = true,
 	.blend_modes = BIT(DRM_MODE_BLEND_COVERAGE),
 	.formats = mt8173_formats,
 	.num_formats = ARRAY_SIZE(mt8173_formats),

-- 
2.98.0

