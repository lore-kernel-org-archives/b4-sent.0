From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>
Date: Sun, 06 Dec 2026 04:08:35 +0100
Subject: [PATCH 4/5] drm/rockchip: lvds: Add RK3128 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261206-rk3128-lvds-v1-4-09543f8e1e9f@gmail.com>
References: <20261206-rk3128-lvds-v1-0-09543f8e1e9f@gmail.com>
In-Reply-To: <20261206-rk3128-lvds-v1-0-09543f8e1e9f@gmail.com>
To: Sandy Huang <hjc@rock-chips.com>, 
 =?utf-8?q?Heiko_St=C3=BCbner?= <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, Chaoyi Chen <chaoyi.chen@rock-chips.com>, 
 Damon Ding <damon.ding@rock-chips.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: dri-devel@lists.freedesktop.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 Albert Esteve <aesteve@redhat.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796526513; l=4959;
 i=matemolnar88@gmail.com; s=20261206; h=from:subject:message-id;
 bh=efs9adSRzv2qEJO7g5556RvJ1oxQohLn94NUZnvvGUY=;
 b=KOsihv/1J3XlMnEYkCTBD6pVLTTt7vm41+tiF9sWeWOCl2A8yyD3RKDz+8obyxLfzoNkmTCft
 +bSb/PN7p9JCG1v+wh9cXGKOqtgXFwNnzKnA2tqmbWbUzO3kfWy2Gpk
X-Developer-Key: i=matemolnar88@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for matemolnar88@gmail.com/20261206 with auth_id=1759
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RK3126/RK3128 LVDS transmitter works like the PX30 one: the
serializer is part of the shared MIPI/LVDS Inno D-PHY, and the LVDS
mode, P2S, MSB select and data format bits live in GRF_LVDS_CON0. There
is only one VOP, so there is no source select. The register layout comes
from the Rockchip 4.4 BSP rk3126_lvds_enable().

Move the D-PHY setup out of px30_lvds_probe() into a helper and use it
as the RK3128 probe function.

Tested on a Denver TAQ-10162 tablet (RK3126, 1024x600 LVDS panel).

Signed-off-by: Molnár Máté <matemolnar88@gmail.com>
---
 drivers/gpu/drm/rockchip/rockchip_lvds.c | 73 +++++++++++++++++++++++++++-----
 drivers/gpu/drm/rockchip/rockchip_lvds.h |  6 +++
 2 files changed, 69 insertions(+), 10 deletions(-)

diff --git a/drivers/gpu/drm/rockchip/rockchip_lvds.c b/drivers/gpu/drm/rockchip/rockchip_lvds.c
index 231258974..a187e1caf 100644
--- a/drivers/gpu/drm/rockchip/rockchip_lvds.c
+++ b/drivers/gpu/drm/rockchip/rockchip_lvds.c
@@ -422,6 +422,43 @@ struct drm_encoder_helper_funcs px30_lvds_encoder_helper_funcs = {
 	.atomic_check = rockchip_lvds_encoder_atomic_check,
 };
 
+/*
+ * RK3126/RK3128: the LVDS serializer sits in the shared MIPI/LVDS Inno D-PHY
+ * and its mode bits are in GRF_LVDS_CON0. There is a single VOP, so there is
+ * no source select.
+ */
+static void rk3128_lvds_encoder_enable(struct drm_encoder *encoder)
+{
+	struct rockchip_lvds *lvds = encoder_to_lvds(encoder);
+	int ret;
+
+	ret = pm_runtime_resume_and_get(lvds->dev);
+	if (ret < 0) {
+		DRM_DEV_ERROR(lvds->dev, "failed to get pm runtime: %d\n", ret);
+		return;
+	}
+
+	regmap_write(lvds->grf, RK3128_GRF_LVDS_CON0,
+		     RK3128_LVDS_P2S_EN(1) | RK3128_LVDS_MODE_EN(1) |
+		     RK3128_LVDS_MSBSEL(1) | RK3128_LVDS_FORMAT(lvds->format));
+}
+
+static void rk3128_lvds_encoder_disable(struct drm_encoder *encoder)
+{
+	struct rockchip_lvds *lvds = encoder_to_lvds(encoder);
+
+	regmap_write(lvds->grf, RK3128_GRF_LVDS_CON0,
+		     RK3128_LVDS_P2S_EN(0) | RK3128_LVDS_MODE_EN(0));
+	pm_runtime_put(lvds->dev);
+}
+
+static const
+struct drm_encoder_helper_funcs rk3128_lvds_encoder_helper_funcs = {
+	.enable = rk3128_lvds_encoder_enable,
+	.disable = rk3128_lvds_encoder_disable,
+	.atomic_check = rockchip_lvds_encoder_atomic_check,
+};
+
 static int rk3288_lvds_probe(struct platform_device *pdev,
 			     struct rockchip_lvds *lvds)
 {
@@ -456,19 +493,11 @@ static int rk3288_lvds_probe(struct platform_device *pdev,
 	return 0;
 }
 
-static int px30_lvds_probe(struct platform_device *pdev,
-			   struct rockchip_lvds *lvds)
+static int rockchip_lvds_dphy_init(struct platform_device *pdev,
+				   struct rockchip_lvds *lvds)
 {
 	int ret;
 
-	/* MSB */
-	ret =  regmap_update_bits(lvds->grf, PX30_LVDS_GRF_PD_VO_CON1,
-				  PX30_LVDS_MSBSEL(1),
-				  PX30_LVDS_MSBSEL(1));
-	if (ret)
-		return ret;
-
-	/* PHY */
 	lvds->dphy = devm_phy_get(&pdev->dev, "dphy");
 	if (IS_ERR(lvds->dphy))
 		return PTR_ERR(lvds->dphy);
@@ -484,6 +513,26 @@ static int px30_lvds_probe(struct platform_device *pdev,
 	return phy_power_on(lvds->dphy);
 }
 
+static int px30_lvds_probe(struct platform_device *pdev,
+			   struct rockchip_lvds *lvds)
+{
+	int ret;
+
+	/* MSB */
+	ret =  regmap_update_bits(lvds->grf, PX30_LVDS_GRF_PD_VO_CON1,
+				  PX30_LVDS_MSBSEL(1),
+				  PX30_LVDS_MSBSEL(1));
+	if (ret)
+		return ret;
+
+	return rockchip_lvds_dphy_init(pdev, lvds);
+}
+
+static const struct rockchip_lvds_soc_data rk3128_lvds_data = {
+	.probe = rockchip_lvds_dphy_init,
+	.helper_funcs = &rk3128_lvds_encoder_helper_funcs,
+};
+
 static const struct rockchip_lvds_soc_data rk3288_lvds_data = {
 	.probe = rk3288_lvds_probe,
 	.helper_funcs = &rk3288_lvds_encoder_helper_funcs,
@@ -495,6 +544,10 @@ static const struct rockchip_lvds_soc_data px30_lvds_data = {
 };
 
 static const struct of_device_id rockchip_lvds_dt_ids[] = {
+	{
+		.compatible = "rockchip,rk3128-lvds",
+		.data = &rk3128_lvds_data
+	},
 	{
 		.compatible = "rockchip,rk3288-lvds",
 		.data = &rk3288_lvds_data
diff --git a/drivers/gpu/drm/rockchip/rockchip_lvds.h b/drivers/gpu/drm/rockchip/rockchip_lvds.h
index 2d92447d8..1a2d639cb 100644
--- a/drivers/gpu/drm/rockchip/rockchip_lvds.h
+++ b/drivers/gpu/drm/rockchip/rockchip_lvds.h
@@ -109,6 +109,12 @@
 #define LVDS_VESA_18				2
 #define LVDS_JEIDA_18				3
 
+#define RK3128_GRF_LVDS_CON0			0x150
+#define   RK3128_LVDS_P2S_EN(val)		FIELD_PREP_WM16(BIT(9), (val))
+#define   RK3128_LVDS_MODE_EN(val)		FIELD_PREP_WM16(BIT(6), (val))
+#define   RK3128_LVDS_MSBSEL(val)		FIELD_PREP_WM16(BIT(3), (val))
+#define   RK3128_LVDS_FORMAT(val)		FIELD_PREP_WM16(GENMASK(2, 1), (val))
+
 #define PX30_LVDS_GRF_PD_VO_CON0		0x434
 #define   PX30_LVDS_TIE_CLKS(val)		FIELD_PREP_WM16(BIT(8), (val))
 #define   PX30_LVDS_INVERT_CLKS(val)		FIELD_PREP_WM16(BIT(9), (val))

-- 
2.43.0

