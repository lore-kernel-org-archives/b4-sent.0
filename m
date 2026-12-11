From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Fri, 11 Dec 2026 21:41:54 +0100
Subject: [PATCH NOT FOR MERGE RFC/RFT 11/11] VCLK to CCF
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-aml_pll_clock-v1-11-2c8087f6b0f1@aliel.fr>
References: <20261211-aml_pll_clock-v1-0-2c8087f6b0f1@aliel.fr>
In-Reply-To: <20261211-aml_pll_clock-v1-0-2c8087f6b0f1@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>
Cc: linux-amlogic@lists.infradead.org, linux-clk@vger.kernel.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=38523;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=CDfreO32HWDys0padmi/m8iZvcu7p8EZTEmFLFbHRmw=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7ZMgssOK9MJ3woU/wRYd2Uqah1RXXGP+7zF5j9bTPdkS
 Z679+tjRykLgxgXg6yYIkv/XMsT7y4fPfN1j3oKzBxWJpAhDFycAjCRjn5GhqVmLsurf8uq7O26
 UbzHoNCR3944Ps2Pk+3dw8bXUf/2Pmb476bj5d7D+OHiDJm0+F4WF/9zf77N8OwTzGM4fUnNS3Y
 aCwA=
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This commit is for illustration only. It will be sent in its own series.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/gpu/drm/meson/Makefile             |   1 +
 drivers/gpu/drm/meson/meson_drm_g12a.c     |  34 ++
 drivers/gpu/drm/meson/meson_drm_gx.c       |  34 ++
 drivers/gpu/drm/meson/meson_drv.c          |  58 +++
 drivers/gpu/drm/meson/meson_drv.h          |  43 ++
 drivers/gpu/drm/meson/meson_encoder_cvbs.c |   2 +
 drivers/gpu/drm/meson/meson_encoder_hdmi.c |   2 +
 drivers/gpu/drm/meson/meson_vclk.c         | 675 +++++++++--------------------
 drivers/gpu/drm/meson/meson_vclk.h         |   2 +
 9 files changed, 370 insertions(+), 481 deletions(-)

diff --git a/drivers/gpu/drm/meson/Makefile b/drivers/gpu/drm/meson/Makefile
index 43071bdbd4b9..17ec65379e43 100644
--- a/drivers/gpu/drm/meson/Makefile
+++ b/drivers/gpu/drm/meson/Makefile
@@ -3,6 +3,7 @@ meson-drm-y := meson_drv.o meson_plane.o meson_crtc.o meson_encoder_cvbs.o
 meson-drm-y += meson_viu.o meson_vpp.o meson_venc.o meson_vclk.o meson_overlay.o
 meson-drm-y += meson_rdma.o meson_osd_afbcd.o
 meson-drm-y += meson_encoder_hdmi.o meson_encoder_dsi.o
+meson-drm-y += meson_drm_g12a.o meson_drm_gx.o
 
 obj-$(CONFIG_DRM_MESON) += meson-drm.o
 obj-$(CONFIG_DRM_MESON_DW_HDMI) += meson_dw_hdmi.o
diff --git a/drivers/gpu/drm/meson/meson_drm_g12a.c b/drivers/gpu/drm/meson/meson_drm_g12a.c
new file mode 100644
index 000000000000..c812dd12f204
--- /dev/null
+++ b/drivers/gpu/drm/meson/meson_drm_g12a.c
@@ -0,0 +1,34 @@
+// SPDX-License-Identifier: GPL-2.0-or-later
+
+#include <dt-bindings/clock/g12a-clkc.h>
+#include "meson_drv.h"
+
+const struct meson_drm_clk_ids g12a_hdmi_clk_ids = {
+	.ids = {
+		[MESON_CLK_VCLK_SEL] = CLKID_VCLK_SEL,
+		[MESON_CLK_VCLK_DIV] = CLKID_VCLK_DIV,
+		[MESON_CLK_VCLK_DIV1] = CLKID_VCLK_DIV1,
+		[MESON_CLK_VCLK_DIV2] = CLKID_VCLK_DIV2,
+		[MESON_CLK_VCLK_DIV4] = CLKID_VCLK_DIV4,
+		[MESON_CLK_VCLK_DIV6] = CLKID_VCLK_DIV6,
+		[MESON_CLK_VCLK_DIV12] = CLKID_VCLK_DIV12,
+		[MESON_CLK_VCLK2_SEL] = CLKID_VCLK2_SEL,
+		[MESON_CLK_VCLK2_DIV] = CLKID_VCLK2_DIV,
+		[MESON_CLK_VCLK2_DIV1] = CLKID_VCLK2_DIV1,
+		[MESON_CLK_CTS_ENCI_SEL] = CLKID_CTS_ENCI_SEL,
+		[MESON_CLK_CTS_ENCP_SEL] = CLKID_CTS_ENCP_SEL,
+		[MESON_CLK_CTS_VDAC_SEL] = CLKID_CTS_VDAC_SEL,
+		[MESON_CLK_HDMI_TX_SEL] = CLKID_HDMI_TX_SEL,
+		[MESON_CLK_CTS_ENCI] = CLKID_CTS_ENCI,
+		[MESON_CLK_CTS_ENCP] = CLKID_CTS_ENCP,
+		[MESON_CLK_CTS_VDAC] = CLKID_CTS_VDAC,
+		[MESON_CLK_HDMI_TX] = CLKID_HDMI_TX,
+		[MESON_CLK_HDMI_PLL_DCO] = CLKID_HDMI_PLL_DCO,
+		[MESON_CLK_HDMI_PLL_OD] = CLKID_HDMI_PLL_OD,
+		[MESON_CLK_HDMI_PLL_OD2] = CLKID_HDMI_PLL_OD2,
+		[MESON_CLK_HDMI_PLL] = CLKID_HDMI_PLL,
+		[MESON_CLK_VID_PLL] = CLKID_VID_PLL,
+		[MESON_CLK_VID_PLL_SEL] = CLKID_VID_PLL_SEL,
+		[MESON_CLK_VID_PLL_DIV] = CLKID_VID_PLL_DIV,
+	},
+};
diff --git a/drivers/gpu/drm/meson/meson_drm_gx.c b/drivers/gpu/drm/meson/meson_drm_gx.c
new file mode 100644
index 000000000000..8248e01518c6
--- /dev/null
+++ b/drivers/gpu/drm/meson/meson_drm_gx.c
@@ -0,0 +1,34 @@
+// SPDX-License-Identifier: GPL-2.0-or-later
+
+#include <dt-bindings/clock/gxbb-clkc.h>
+#include "meson_drv.h"
+
+const struct meson_drm_clk_ids gx_hdmi_clk_ids = {
+	.ids = {
+		[MESON_CLK_VCLK_SEL] = CLKID_VCLK_SEL,
+		[MESON_CLK_VCLK_DIV] = CLKID_VCLK_DIV,
+		[MESON_CLK_VCLK_DIV1] = CLKID_VCLK_DIV1,
+		[MESON_CLK_VCLK_DIV2] = CLKID_VCLK_DIV2,
+		[MESON_CLK_VCLK_DIV4] = CLKID_VCLK_DIV4,
+		[MESON_CLK_VCLK_DIV6] = CLKID_VCLK_DIV6,
+		[MESON_CLK_VCLK_DIV12] = CLKID_VCLK_DIV12,
+		[MESON_CLK_VCLK2_SEL] = CLKID_VCLK2_SEL,
+		[MESON_CLK_VCLK2_DIV] = CLKID_VCLK2_DIV,
+		[MESON_CLK_VCLK2_DIV1] = CLKID_VCLK2_DIV1,
+		[MESON_CLK_CTS_ENCI_SEL] = CLKID_CTS_ENCI_SEL,
+		[MESON_CLK_CTS_ENCP_SEL] = CLKID_CTS_ENCP_SEL,
+		[MESON_CLK_CTS_VDAC_SEL] = CLKID_CTS_VDAC_SEL,
+		[MESON_CLK_HDMI_TX_SEL] = CLKID_HDMI_TX_SEL,
+		[MESON_CLK_CTS_ENCI] = CLKID_CTS_ENCI,
+		[MESON_CLK_CTS_ENCP] = CLKID_CTS_ENCP,
+		[MESON_CLK_CTS_VDAC] = CLKID_CTS_VDAC,
+		[MESON_CLK_HDMI_TX] = CLKID_HDMI_TX,
+		[MESON_CLK_HDMI_PLL_DCO] = CLKID_HDMI_PLL_DCO,
+		[MESON_CLK_HDMI_PLL_OD] = CLKID_HDMI_PLL_OD,
+		[MESON_CLK_HDMI_PLL_OD2] = CLKID_HDMI_PLL_OD2,
+		[MESON_CLK_HDMI_PLL] = CLKID_HDMI_PLL,
+		[MESON_CLK_VID_PLL] = CLKID_VID_PLL,
+		[MESON_CLK_VID_PLL_SEL] = CLKID_VID_PLL_SEL,
+		[MESON_CLK_VID_PLL_DIV] = CLKID_VID_PLL_DIV,
+	},
+};
diff --git a/drivers/gpu/drm/meson/meson_drv.c b/drivers/gpu/drm/meson/meson_drv.c
index 920e43b93d09..702c01d84ab7 100644
--- a/drivers/gpu/drm/meson/meson_drv.c
+++ b/drivers/gpu/drm/meson/meson_drv.c
@@ -9,6 +9,7 @@
  */
 
 #include <linux/aperture.h>
+#include <linux/clk.h>
 #include <linux/component.h>
 #include <linux/module.h>
 #include <linux/of_graph.h>
@@ -178,6 +179,51 @@ static const struct meson_drm_soc_attr meson_drm_soc_attrs[] = {
 	},
 };
 
+static void meson_clk_put(void *data)
+{
+	clk_put(data);
+}
+
+static struct clk *meson_drm_get_clk(struct device *dev, const char *clkc_compat,
+				     const unsigned int id)
+{
+	struct of_phandle_args args = { .args_count = 1, .args[0] = id };
+	struct clk *clk;
+	int ret;
+
+	args.np = of_find_compatible_node(NULL, NULL, clkc_compat);
+	if (!args.np)
+		return ERR_PTR(-ENODEV);
+
+	clk = of_clk_get_from_provider(&args);
+	of_node_put(args.np);
+	if (IS_ERR(clk))
+		return clk;
+
+	ret = devm_add_action_or_reset(dev, meson_clk_put, clk);
+	if (ret)
+		return ERR_PTR(ret);
+
+	return clk;
+}
+
+static int meson_drm_get_provider_clks(struct device *dev,
+					    const char *clkc_compat,
+					    const struct meson_drm_clk_ids *clk_ids,
+					    struct meson_drm *priv)
+{
+	int i;
+
+	for (i = 0; i < MESON_CLK_COUNT; i++) {
+		priv->clks[i] = meson_drm_get_clk(dev, clkc_compat,
+						  clk_ids->ids[i]);
+		if (IS_ERR(priv->clks[i]))
+			return PTR_ERR(priv->clks[i]);
+	}
+
+	return 0;
+}
+
 static int meson_drv_bind_master(struct device *dev, bool has_components)
 {
 	struct platform_device *pdev = to_platform_device(dev);
@@ -241,6 +287,10 @@ static int meson_drv_bind_master(struct device *dev, bool has_components)
 		goto free_drm;
 	}
 
+	ret = meson_drm_get_provider_clks(dev, match->clkc_compat, match->clk_ids, priv);
+	if (ret)
+		goto free_drm;
+
 	priv->canvas = meson_canvas_get(dev);
 	if (IS_ERR(priv->canvas)) {
 		ret = PTR_ERR(priv->canvas);
@@ -525,20 +575,28 @@ static void meson_drv_remove(struct platform_device *pdev)
 
 static struct meson_drm_match_data meson_drm_gxbb_data = {
 	.compat = VPU_COMPATIBLE_GXBB,
+	.clk_ids = &gx_hdmi_clk_ids,
+	.clkc_compat = "amlogic,gxbb-clkc",
 };
 
 static struct meson_drm_match_data meson_drm_gxl_data = {
 	.compat = VPU_COMPATIBLE_GXL,
+	.clk_ids = &gx_hdmi_clk_ids,
+	.clkc_compat = "amlogic,gxl-clkc",
 };
 
 static struct meson_drm_match_data meson_drm_gxm_data = {
 	.compat = VPU_COMPATIBLE_GXM,
 	.afbcd_ops = &meson_afbcd_gxm_ops,
+	.clk_ids = &gx_hdmi_clk_ids,
+	.clkc_compat = "amlogic,gxl-clkc",
 };
 
 static struct meson_drm_match_data meson_drm_g12a_data = {
 	.compat = VPU_COMPATIBLE_G12A,
 	.afbcd_ops = &meson_afbcd_g12a_ops,
+	.clk_ids = &g12a_hdmi_clk_ids,
+	.clkc_compat = "amlogic,g12a-clkc",
 };
 
 static const struct of_device_id dt_match[] = {
diff --git a/drivers/gpu/drm/meson/meson_drv.h b/drivers/gpu/drm/meson/meson_drv.h
index be4b0e4df6e1..9ac58aedb02d 100644
--- a/drivers/gpu/drm/meson/meson_drv.h
+++ b/drivers/gpu/drm/meson/meson_drv.h
@@ -31,9 +31,44 @@ enum {
 	MESON_ENC_LAST,
 };
 
+enum meson_drm_clk {
+	MESON_CLK_VCLK_SEL,
+	MESON_CLK_VCLK_DIV,
+	MESON_CLK_VCLK_DIV1,
+	MESON_CLK_VCLK_DIV2,
+	MESON_CLK_VCLK_DIV4,
+	MESON_CLK_VCLK_DIV6,
+	MESON_CLK_VCLK_DIV12,
+	MESON_CLK_VCLK2_SEL,
+	MESON_CLK_VCLK2_DIV,
+	MESON_CLK_VCLK2_DIV1,
+	MESON_CLK_CTS_ENCI_SEL,
+	MESON_CLK_CTS_ENCP_SEL,
+	MESON_CLK_CTS_VDAC_SEL,
+	MESON_CLK_HDMI_TX_SEL,
+	MESON_CLK_CTS_ENCI,
+	MESON_CLK_CTS_ENCP,
+	MESON_CLK_CTS_VDAC,
+	MESON_CLK_HDMI_TX,
+	MESON_CLK_HDMI_PLL_DCO,
+	MESON_CLK_HDMI_PLL_OD,
+	MESON_CLK_HDMI_PLL_OD2,
+	MESON_CLK_HDMI_PLL,
+	MESON_CLK_VID_PLL,
+	MESON_CLK_VID_PLL_SEL,
+	MESON_CLK_VID_PLL_DIV,
+	MESON_CLK_COUNT,
+};
+
+struct meson_drm_clk_ids {
+	unsigned int ids[MESON_CLK_COUNT];
+};
+
 struct meson_drm_match_data {
 	enum vpu_compatible compat;
 	struct meson_afbcd_ops *afbcd_ops;
+	const char *clkc_compat;
+	const struct meson_drm_clk_ids *clk_ids;
 };
 
 struct meson_drm_soc_limits {
@@ -174,8 +209,16 @@ struct meson_drm {
 		u64 modifier;
 		u32 format;
 	} afbcd;
+
+	struct clk *clks[MESON_CLK_COUNT];
+
+	const char *clkc_compat;
+	const struct meson_drm_clk_ids *clk_ids;
 };
 
+extern const struct meson_drm_clk_ids gx_hdmi_clk_ids;
+extern const struct meson_drm_clk_ids g12a_hdmi_clk_ids;
+
 static inline int meson_vpu_is_compatible(struct meson_drm *priv,
 					  enum vpu_compatible family)
 {
diff --git a/drivers/gpu/drm/meson/meson_encoder_cvbs.c b/drivers/gpu/drm/meson/meson_encoder_cvbs.c
index cdb84d2283f8..a953f7997223 100644
--- a/drivers/gpu/drm/meson/meson_encoder_cvbs.c
+++ b/drivers/gpu/drm/meson/meson_encoder_cvbs.c
@@ -204,6 +204,8 @@ static void meson_encoder_cvbs_atomic_disable(struct drm_bridge *bridge,
 		regmap_write(priv->hhi, HHI_VDAC_CNTL0, 0);
 		regmap_write(priv->hhi, HHI_VDAC_CNTL1, 8);
 	}
+
+	meson_vclk_disable(priv, MESON_VCLK_TARGET_CVBS, true);
 }
 
 static const struct drm_bridge_funcs meson_encoder_cvbs_bridge_funcs = {
diff --git a/drivers/gpu/drm/meson/meson_encoder_hdmi.c b/drivers/gpu/drm/meson/meson_encoder_hdmi.c
index 1e4a4be2eb15..3912de2d1bd8 100644
--- a/drivers/gpu/drm/meson/meson_encoder_hdmi.c
+++ b/drivers/gpu/drm/meson/meson_encoder_hdmi.c
@@ -262,6 +262,8 @@ static void meson_encoder_hdmi_atomic_disable(struct drm_bridge *bridge,
 
 	writel_relaxed(0, priv->io_base + _REG(ENCI_VIDEO_EN));
 	writel_relaxed(0, priv->io_base + _REG(ENCP_VIDEO_EN));
+
+	meson_vclk_disable(priv, MESON_VCLK_TARGET_HDMI, priv->venc.hdmi_use_enci);
 }
 
 static const u32 meson_encoder_hdmi_out_bus_fmts[] = {
diff --git a/drivers/gpu/drm/meson/meson_vclk.c b/drivers/gpu/drm/meson/meson_vclk.c
index c0be0b7655bf..29e404fd6963 100644
--- a/drivers/gpu/drm/meson/meson_vclk.c
+++ b/drivers/gpu/drm/meson/meson_vclk.c
@@ -5,6 +5,7 @@
  * Copyright (C) 2015 Amlogic, Inc. All rights reserved.
  */
 
+#include <linux/clk.h>
 #include <linux/export.h>
 
 #include <drm/drm_print.h>
@@ -112,6 +113,15 @@
 
 #define FREQ_1000_1001(_freq)	DIV_ROUND_CLOSEST_ULL((_freq) * 1000ULL, 1001ULL)
 
+#define MESON_CLK(priv, name)	((priv)->clks[MESON_CLK_##name])
+
+struct meson_hdmi_pll_params {
+	unsigned long long freq;
+	unsigned int od1;
+	unsigned int od2;
+	unsigned int od3;
+};
+
 /* VID PLL Dividers */
 enum {
 	VID_PLL_DIV_1 = 0,
@@ -133,103 +143,111 @@ enum {
 
 static void meson_vid_pll_set(struct meson_drm *priv, unsigned int div)
 {
-	unsigned int shift_val = 0;
-	unsigned int shift_sel = 0;
-
-	/* Disable vid_pll output clock */
-	regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV, VID_PLL_EN, 0);
-	regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV, VID_PLL_PRESET, 0);
+	unsigned long parent;
+	unsigned int mult = 1, divider;
+	int ret;
 
 	switch (div) {
+	case VID_PLL_DIV_1:
+		clk_set_parent(MESON_CLK(priv, VID_PLL_SEL), MESON_CLK(priv, HDMI_PLL));
+		return;
 	case VID_PLL_DIV_2:
-		shift_val = 0x0aaa;
-		shift_sel = 0;
+		divider = 2;
 		break;
 	case VID_PLL_DIV_2p5:
-		shift_val = 0x5294;
-		shift_sel = 2;
+		divider = 5;
+		mult = 2;
 		break;
 	case VID_PLL_DIV_3:
-		shift_val = 0x0db6;
-		shift_sel = 0;
+		divider = 3;
 		break;
 	case VID_PLL_DIV_3p5:
-		shift_val = 0x36cc;
-		shift_sel = 1;
+		divider = 7;
+		mult = 2;
 		break;
 	case VID_PLL_DIV_3p75:
-		shift_val = 0x6666;
-		shift_sel = 2;
+		divider = 15;
+		mult = 2;
 		break;
 	case VID_PLL_DIV_4:
-		shift_val = 0x0ccc;
-		shift_sel = 0;
+		divider = 4;
 		break;
 	case VID_PLL_DIV_5:
-		shift_val = 0x739c;
-		shift_sel = 2;
+		divider = 5;
 		break;
 	case VID_PLL_DIV_6:
-		shift_val = 0x0e38;
-		shift_sel = 0;
+		divider = 6;
 		break;
 	case VID_PLL_DIV_6p25:
-		shift_val = 0x0000;
-		shift_sel = 3;
+		divider = 25;
+		mult = 4;
 		break;
 	case VID_PLL_DIV_7:
-		shift_val = 0x3c78;
-		shift_sel = 1;
+		divider = 7;
 		break;
 	case VID_PLL_DIV_7p5:
-		shift_val = 0x78f0;
-		shift_sel = 2;
+		divider = 15;
+		mult = 2;
 		break;
 	case VID_PLL_DIV_12:
-		shift_val = 0x0fc0;
-		shift_sel = 0;
+		divider = 12;
 		break;
 	case VID_PLL_DIV_14:
-		shift_val = 0x3f80;
-		shift_sel = 1;
+		divider = 14;
 		break;
 	case VID_PLL_DIV_15:
-		shift_val = 0x7f80;
-		shift_sel = 2;
+		divider = 15;
 		break;
+	default:
+		return;
 	}
 
-	if (div == VID_PLL_DIV_1)
-		/* Enable vid_pll bypass to HDMI pll */
-		regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				   VID_PLL_BYPASS, VID_PLL_BYPASS);
-	else {
-		/* Disable Bypass */
-		regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				   VID_PLL_BYPASS, 0);
-		/* Clear sel */
-		regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				   3 << 16, 0);
-		regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				   VID_PLL_PRESET, 0);
-		regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				   0x7fff, 0);
-
-		/* Setup sel and val */
-		regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				   3 << 16, shift_sel << 16);
-		regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				   VID_PLL_PRESET, VID_PLL_PRESET);
-		regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				   0x7fff, shift_val);
-
-		regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				   VID_PLL_PRESET, 0);
-	}
+	parent = clk_get_rate(MESON_CLK(priv, HDMI_PLL));
+	dev_warn(priv->dev, "clk_hdmi_pll rate: %lu\n", parent);
+	dev_warn(priv->dev, "mult: %d, divider: %d, final div: %llu\n", mult, divider,
+		 DIV_ROUND_CLOSEST_ULL((u64)parent * mult, divider));
+	ret = clk_set_parent(MESON_CLK(priv, VID_PLL_SEL),
+			     MESON_CLK(priv, VID_PLL_DIV));
+	if (ret)
+		dev_err(priv->dev, "Set rate vid_pll_sel error: %d\n", ret);
+	ret = clk_set_rate(MESON_CLK(priv, VID_PLL_DIV),
+			   DIV_ROUND_CLOSEST_ULL((u64)parent * mult, divider));
+	if (ret)
+		dev_err(priv->dev, "Set rate vid_pll_div error: %d\n", ret);
+}
 
-	/* Enable the vid_pll output clock */
-	regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				VID_PLL_EN, VID_PLL_EN);
+static void dump_viid(struct meson_drm *priv, const char *tag)
+{
+	unsigned int v0, v1, v2;
+
+	regmap_read(priv->hhi, HHI_VIID_CLK_CNTL, &v0);
+	regmap_read(priv->hhi, HHI_VIID_CLK_DIV, &v1);
+	regmap_read(priv->hhi, HHI_VID_PLL_CLK_DIV, &v2);
+	dev_warn(priv->dev,
+		 "%s VIID_CNTL=%08x VIID_DIV=%08x VID_PLL_DIV=%08x\n",
+		 tag, v0, v1, v2);
+}
+
+static void dump_pll(struct meson_drm *priv, const char *tag)
+{
+	unsigned int v[10];
+
+	regmap_read(priv->hhi, HHI_HDMI_PLL_CNTL, &v[0]);
+	regmap_read(priv->hhi, HHI_HDMI_PLL_CNTL2, &v[1]);
+	regmap_read(priv->hhi, HHI_HDMI_PLL_CNTL3, &v[2]);
+	regmap_read(priv->hhi, HHI_HDMI_PLL_CNTL4, &v[3]);
+	regmap_read(priv->hhi, HHI_HDMI_PLL_CNTL5, &v[4]);
+	regmap_read(priv->hhi, HHI_HDMI_PLL_CNTL6, &v[5]);
+	regmap_read(priv->hhi, HHI_VID_PLL_CLK_DIV, &v[6]);
+	regmap_read(priv->hhi, HHI_VID_CLK_DIV, &v[7]);
+	regmap_read(priv->hhi, HHI_VID_CLK_CNTL, &v[8]);
+	regmap_read(priv->hhi, HHI_HDMI_CLK_CNTL, &v[9]);
+	dev_warn(priv->dev,
+		 "%s CNTL=%08x CNTL2=%08x CNTL3=%08x CNTL4=%08x CNTL5=%08x CNTL6=%08X\n",
+		 tag, v[0], v[1], v[2], v[3], v[4], v[5]);
+	dev_warn(priv->dev,
+		 "%s VID_PLL_DIV=%08x VID_DIV=%08x VID_CNTL=%08x HDMI_CNTL=%08x\n",
+		 tag, v[6], v[7], v[8], v[9]);
 }
 
 /*
@@ -239,104 +257,47 @@ static void meson_vid_pll_set(struct meson_drm *priv, unsigned int div)
  */
 static void meson_venci_cvbs_clock_config(struct meson_drm *priv)
 {
-	unsigned int val;
+	unsigned long long rate;
+
+	dump_viid(priv, "before");
+	dump_pll(priv, "before");
 
 	/* Setup PLL to output 1.485GHz */
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXBB)) {
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL, 0x5800023d);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL2, 0x00404e00);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL3, 0x0d5c5091);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL4, 0x801da72c);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL5, 0x71486980);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL6, 0x00000e55);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL, 0x4800023d);
-
-		/* Poll for lock bit */
-		regmap_read_poll_timeout(priv->hhi, HHI_HDMI_PLL_CNTL, val,
-					 (val & HDMI_PLL_LOCK), 10, 0);
-	} else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM) ||
-		   meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXL)) {
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL, 0x4000027b);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL2, 0x800cb300);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL3, 0xa6212844);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL4, 0x0c4d000c);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL5, 0x001fa729);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL6, 0x01a31500);
-
-		/* Reset PLL */
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-					HDMI_PLL_RESET, HDMI_PLL_RESET);
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-					HDMI_PLL_RESET, 0);
-
-		/* Poll for lock bit */
-		regmap_read_poll_timeout(priv->hhi, HHI_HDMI_PLL_CNTL, val,
-					 (val & HDMI_PLL_LOCK), 10, 0);
-	} else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL, 0x1a0504f7);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL2, 0x00010000);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL3, 0x00000000);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL4, 0x6a28dc00);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL5, 0x65771290);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL6, 0x39272000);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL7, 0x56540000);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL, 0x3a0504f7);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL, 0x1a0504f7);
-
-		/* Poll for lock bit */
-		regmap_read_poll_timeout(priv->hhi, HHI_HDMI_PLL_CNTL, val,
-			((val & HDMI_PLL_LOCK_G12A) == HDMI_PLL_LOCK_G12A),
-			10, 0);
-	}
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL_DCO), 2970000000);
+
+	rate = clk_get_rate(MESON_CLK(priv, HDMI_PLL_DCO));
+
+	rate = DIV_ROUND_UP_ULL(rate, 2);
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL_OD), rate);
+	rate = clk_get_rate(MESON_CLK(priv, HDMI_PLL_OD));
 
-	/* Disable VCLK2 */
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL, VCLK2_EN, 0);
+	rate = DIV_ROUND_UP_ULL(rate, 1);
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL_OD2), rate);
+	rate = clk_get_rate(MESON_CLK(priv, HDMI_PLL_OD2));
+
+	rate = DIV_ROUND_UP_ULL(rate, 1);
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL), rate);
 
 	/* Setup vid_pll to /1 */
 	meson_vid_pll_set(priv, VID_PLL_DIV_1);
 
-	/* Setup the VCLK2 divider value to achieve 27MHz */
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_DIV,
-				VCLK2_DIV_MASK, (55 - 1));
-
 	/* select vid_pll for vclk2 */
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A))
-		regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL,
-					VCLK2_SEL_MASK, (0 << VCLK2_SEL_SHIFT));
-	else
-		regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL,
-					VCLK2_SEL_MASK, (4 << VCLK2_SEL_SHIFT));
+	clk_set_parent(MESON_CLK(priv, VCLK2_SEL), MESON_CLK(priv, VID_PLL));
 
-	/* enable vclk2 gate */
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL, VCLK2_EN, VCLK2_EN);
+	/* Setup the VCLK2 divider value to achieve 27MHz */
+	clk_set_rate(MESON_CLK(priv, VCLK2_DIV), 27000000);
 
 	/* select vclk_div1 for enci */
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-				CTS_ENCI_SEL_MASK, (8 << CTS_ENCI_SEL_SHIFT));
+	clk_set_parent(MESON_CLK(priv, CTS_ENCI_SEL), MESON_CLK(priv, VCLK2_DIV1));
 	/* select vclk_div1 for vdac */
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_DIV,
-				CTS_VDAC_SEL_MASK, (8 << CTS_VDAC_SEL_SHIFT));
-
-	/* release vclk2_div_reset and enable vclk2_div */
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_DIV,
-				VCLK2_DIV_EN | VCLK2_DIV_RESET, VCLK2_DIV_EN);
-
-	/* enable vclk2_div1 gate */
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL,
-				VCLK2_DIV1_EN, VCLK2_DIV1_EN);
-
-	/* reset vclk2 */
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL,
-				VCLK2_SOFT_RESET, VCLK2_SOFT_RESET);
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL,
-				VCLK2_SOFT_RESET, 0);
+	clk_set_parent(MESON_CLK(priv, CTS_VDAC_SEL), MESON_CLK(priv, VCLK2_DIV1));
 
 	/* enable enci_clk */
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL2,
-				CTS_ENCI_EN, CTS_ENCI_EN);
+	clk_prepare_enable(MESON_CLK(priv, CTS_ENCI));
 	/* enable vdac_clk */
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL2,
-				CTS_VDAC_EN, CTS_VDAC_EN);
+	clk_prepare_enable(MESON_CLK(priv, CTS_VDAC));
+	dump_viid(priv, "after");
+	dump_pll(priv, "after");
 }
 
 enum {
@@ -487,136 +448,6 @@ static inline unsigned int pll_od_to_reg(unsigned int od)
 	return 0;
 }
 
-static void meson_hdmi_pll_set_params(struct meson_drm *priv, unsigned int m,
-				      unsigned int frac, unsigned int od1,
-				      unsigned int od2, unsigned int od3)
-{
-	unsigned int val;
-
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXBB)) {
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL, 0x58000200 | m);
-		if (frac)
-			regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL2,
-				     0x00004000 | frac);
-		else
-			regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL2,
-				     0x00000000);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL3, 0x0d5c5091);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL4, 0x801da72c);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL5, 0x71486980);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL6, 0x00000e55);
-
-		/* Enable and unreset */
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-				   0x7 << 28, HHI_HDMI_PLL_CNTL_EN);
-
-		/* Poll for lock bit */
-		regmap_read_poll_timeout(priv->hhi, HHI_HDMI_PLL_CNTL,
-					 val, (val & HDMI_PLL_LOCK), 10, 0);
-	} else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM) ||
-		   meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXL)) {
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL, 0x40000200 | m);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL2, 0x800cb000 | frac);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL3, 0x860f30c4);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL4, 0x0c8e0000);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL5, 0x001fa729);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL6, 0x01a31500);
-
-		/* Reset PLL */
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-				HDMI_PLL_RESET, HDMI_PLL_RESET);
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-				HDMI_PLL_RESET, 0);
-
-		/* Poll for lock bit */
-		regmap_read_poll_timeout(priv->hhi, HHI_HDMI_PLL_CNTL, val,
-				(val & HDMI_PLL_LOCK), 10, 0);
-	} else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL, 0x0b3a0400 | m);
-
-		/* Enable and reset */
-		/* TODO: add specific macro for g12a here */
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-				   0x3 << 28, 0x3 << 28);
-
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL2, frac);
-		regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL3, 0x00000000);
-
-		/* G12A HDMI PLL Needs specific parameters for 5.4GHz */
-		if (m >= 0xf7) {
-			if (frac < 0x10000) {
-				regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL4,
-							0x6a685c00);
-				regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL5,
-							0x11551293);
-			} else {
-				regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL4,
-							0xea68dc00);
-				regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL5,
-							0x65771290);
-			}
-			regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL6, 0x39272000);
-			regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL7, 0x55540000);
-		} else {
-			regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL4, 0x0a691c00);
-			regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL5, 0x33771290);
-			regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL6, 0x39270000);
-			regmap_write(priv->hhi, HHI_HDMI_PLL_CNTL7, 0x50540000);
-		}
-
-		do {
-			/* Reset PLL */
-			regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-					HDMI_PLL_RESET_G12A, HDMI_PLL_RESET_G12A);
-
-			/* UN-Reset PLL */
-			regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-					HDMI_PLL_RESET_G12A, 0);
-
-			/* Poll for lock bits */
-			if (!regmap_read_poll_timeout(priv->hhi,
-						      HHI_HDMI_PLL_CNTL, val,
-						      ((val & HDMI_PLL_LOCK_G12A)
-						        == HDMI_PLL_LOCK_G12A),
-						      10, 100))
-				break;
-		} while(1);
-	}
-
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXBB))
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL2,
-				3 << 16, pll_od_to_reg(od1) << 16);
-	else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM) ||
-		 meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXL))
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL3,
-				3 << 21, pll_od_to_reg(od1) << 21);
-	else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A))
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-				3 << 16, pll_od_to_reg(od1) << 16);
-
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXBB))
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL2,
-				3 << 22, pll_od_to_reg(od2) << 22);
-	else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM) ||
-		 meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXL))
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL3,
-				3 << 23, pll_od_to_reg(od2) << 23);
-	else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A))
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-				3 << 18, pll_od_to_reg(od2) << 18);
-
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXBB))
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL2,
-				3 << 18, pll_od_to_reg(od3) << 18);
-	else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM) ||
-		 meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXL))
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL3,
-				3 << 19, pll_od_to_reg(od3) << 19);
-	else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A))
-		regmap_update_bits(priv->hhi, HHI_HDMI_PLL_CNTL,
-				3 << 20, pll_od_to_reg(od3) << 20);
-}
-
 #define XTAL_FREQ (24 * 1000 * 1000)
 
 static unsigned int meson_hdmi_pll_get_m(struct meson_drm *priv,
@@ -742,31 +573,31 @@ EXPORT_SYMBOL_GPL(meson_vclk_dmt_supported_freq);
 
 /* pll_freq is the frequency after the OD dividers */
 static void meson_hdmi_pll_generic_set(struct meson_drm *priv,
-				       unsigned long long pll_freq)
+				       struct meson_hdmi_pll_params *p)
 {
-	unsigned int od, m, frac, od1, od2, od3;
+	unsigned int od, m, frac;
 
-	if (meson_hdmi_pll_find_params(priv, pll_freq, &m, &frac, &od)) {
+	if (meson_hdmi_pll_find_params(priv, p->freq, &m, &frac, &od)) {
 		/* OD2 goes to the PHY, and needs to be *10, so keep OD3=1 */
-		od3 = 1;
+		p->od3 = 1;
 		if (od < 4) {
-			od1 = od;
-			od2 = 1;
+			p->od1 = od;
+			p->od2 = 1;
 		} else {
-			od2 = od / 4;
-			od1 = od / od2;
+			p->od2 = od / 4;
+			p->od1 = od / p->od2;
 		}
 
 		DRM_DEBUG_DRIVER("PLL params for %lluHz: m=%x frac=%x od=%d/%d/%d\n",
-				 pll_freq, m, frac, od1, od2, od3);
+				 p->freq, m, frac, p->od1, p->od2, p->od3);
 
-		meson_hdmi_pll_set_params(priv, m, frac, od1, od2, od3);
+		p->freq *= p->od3 * p->od2 * p->od1;
 
 		return;
 	}
 
 	DRM_ERROR("Fatal, unable to find parameters for PLL freq %lluHz\n",
-		  pll_freq);
+		  p->freq);
 }
 
 static bool meson_vclk_freqs_are_matching_param(unsigned int idx,
@@ -825,6 +656,18 @@ meson_vclk_vic_supported_freq(struct meson_drm *priv,
 }
 EXPORT_SYMBOL_GPL(meson_vclk_vic_supported_freq);
 
+static struct clk *meson_vclk_src(struct meson_drm *priv, unsigned int div)
+{
+	switch (div) {
+	case 1:  return MESON_CLK(priv, VCLK_DIV1);
+	case 2:  return MESON_CLK(priv, VCLK_DIV2);
+	case 4:  return MESON_CLK(priv, VCLK_DIV4);
+	case 6:  return MESON_CLK(priv, VCLK_DIV6);
+	case 12: return MESON_CLK(priv, VCLK_DIV12);
+	default: return NULL;
+	}
+}
+
 static void meson_vclk_set(struct meson_drm *priv,
 			   unsigned long long pll_base_freq, unsigned int od1,
 			   unsigned int od2, unsigned int od3,
@@ -832,217 +675,70 @@ static void meson_vclk_set(struct meson_drm *priv,
 			   unsigned int hdmi_tx_div, unsigned int venc_div,
 			   bool hdmi_use_enci, bool vic_alternate_clock)
 {
-	unsigned int m = 0, frac = 0;
+	struct clk *cts_enc, *cts_enc_sel, *hdmi_tx_src, *venc_src;
+	struct meson_hdmi_pll_params pll_params;
+	unsigned long long rate;
+	int ret;
 
-	/* Set HDMI-TX sys clock */
-	regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-			   CTS_HDMI_SYS_SEL_MASK, 0);
-	regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-			   CTS_HDMI_SYS_DIV_MASK, 0);
-	regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-			   CTS_HDMI_SYS_EN, CTS_HDMI_SYS_EN);
+	dump_pll(priv, "before");
 
 	/* Set HDMI PLL rate */
 	if (!od1 && !od2 && !od3) {
-		meson_hdmi_pll_generic_set(priv, pll_base_freq);
-	} else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXBB)) {
-		switch (pll_base_freq) {
-		case 2970000000:
-			m = 0x3d;
-			frac = vic_alternate_clock ? 0xd02 : 0xe00;
-			break;
-		case 4320000000:
-			m = vic_alternate_clock ? 0x59 : 0x5a;
-			frac = vic_alternate_clock ? 0xe8f : 0;
-			break;
-		case 5940000000:
-			m = 0x7b;
-			frac = vic_alternate_clock ? 0xa05 : 0xc00;
-			break;
-		}
+		pll_params.freq = pll_base_freq;
+		meson_hdmi_pll_generic_set(priv, &pll_params);
+		pll_base_freq = pll_params.freq;
+		od1 = pll_params.od1 ? pll_params.od1 : 1;
+		od2 = pll_params.od2 ? pll_params.od2 : 1;
+		od3 = pll_params.od3 ? pll_params.od3 : 1;
+	}
 
-		meson_hdmi_pll_set_params(priv, m, frac, od1, od2, od3);
-	} else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM) ||
-		   meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXL)) {
-		switch (pll_base_freq) {
-		case 2970000000:
-			m = 0x7b;
-			frac = vic_alternate_clock ? 0x281 : 0x300;
-			break;
-		case 4320000000:
-			m = vic_alternate_clock ? 0xb3 : 0xb4;
-			frac = vic_alternate_clock ? 0x347 : 0;
-			break;
-		case 5940000000:
-			m = 0xf7;
-			frac = vic_alternate_clock ? 0x102 : 0x200;
-			break;
-		}
+	if (vic_alternate_clock)
+		pll_base_freq = DIV_ROUND_CLOSEST_ULL(pll_base_freq * 1000, 1001);
 
-		meson_hdmi_pll_set_params(priv, m, frac, od1, od2, od3);
-	} else if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
-		switch (pll_base_freq) {
-		case 2970000000:
-			m = 0x7b;
-			frac = vic_alternate_clock ? 0x140b4 : 0x18000;
-			break;
-		case 4320000000:
-			m = vic_alternate_clock ? 0xb3 : 0xb4;
-			frac = vic_alternate_clock ? 0x1a3ee : 0;
-			break;
-		case 5940000000:
-			m = 0xf7;
-			frac = vic_alternate_clock ? 0x8148 : 0x10000;
-			break;
-		}
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL_DCO), pll_base_freq);
+	rate = clk_get_rate(MESON_CLK(priv, HDMI_PLL_DCO));
 
-		meson_hdmi_pll_set_params(priv, m, frac, od1, od2, od3);
-	}
+	rate = DIV_ROUND_UP_ULL(rate, od1);
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL_OD), rate);
+	rate = clk_get_rate(MESON_CLK(priv, HDMI_PLL_OD));
+
+	rate = DIV_ROUND_UP_ULL(rate, od2);
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL_OD2), rate);
+	rate = clk_get_rate(MESON_CLK(priv, HDMI_PLL_OD2));
+
+	rate = DIV_ROUND_UP_ULL(rate, od3);
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL), rate);
 
 	/* Setup vid_pll divider */
 	meson_vid_pll_set(priv, vid_pll_div);
 
 	/* Set VCLK div */
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-			   VCLK_SEL_MASK, 0);
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-			   VCLK_DIV_MASK, vclk_div - 1);
+	clk_set_parent(MESON_CLK(priv, VCLK_SEL), MESON_CLK(priv, VID_PLL));
+	rate = clk_get_rate(MESON_CLK(priv, VID_PLL));
+	ret = clk_set_rate(MESON_CLK(priv, VCLK_DIV), DIV_ROUND_CLOSEST_ULL(rate, vclk_div));
+	if (ret)
+		dev_err(priv->dev, "Set rate vclk_div error: %d\n", ret);
 
 	/* Set HDMI-TX source */
-	switch (hdmi_tx_div) {
-	case 1:
-		/* enable vclk_div1 gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-				   VCLK_DIV1_EN, VCLK_DIV1_EN);
-
-		/* select vclk_div1 for HDMI-TX */
-		regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-				   HDMI_TX_PIXEL_SEL_MASK, 0);
-		break;
-	case 2:
-		/* enable vclk_div2 gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-				   VCLK_DIV2_EN, VCLK_DIV2_EN);
-
-		/* select vclk_div2 for HDMI-TX */
-		regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-			HDMI_TX_PIXEL_SEL_MASK, 1 << HDMI_TX_PIXEL_SEL_SHIFT);
-		break;
-	case 4:
-		/* enable vclk_div4 gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-				   VCLK_DIV4_EN, VCLK_DIV4_EN);
-
-		/* select vclk_div4 for HDMI-TX */
-		regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-			HDMI_TX_PIXEL_SEL_MASK, 2 << HDMI_TX_PIXEL_SEL_SHIFT);
-		break;
-	case 6:
-		/* enable vclk_div6 gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-				   VCLK_DIV6_EN, VCLK_DIV6_EN);
-
-		/* select vclk_div6 for HDMI-TX */
-		regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-			HDMI_TX_PIXEL_SEL_MASK, 3 << HDMI_TX_PIXEL_SEL_SHIFT);
-		break;
-	case 12:
-		/* enable vclk_div12 gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-				   VCLK_DIV12_EN, VCLK_DIV12_EN);
-
-		/* select vclk_div12 for HDMI-TX */
-		regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-			HDMI_TX_PIXEL_SEL_MASK, 4 << HDMI_TX_PIXEL_SEL_SHIFT);
-		break;
+	hdmi_tx_src = meson_vclk_src(priv, hdmi_tx_div);
+	clk_set_parent(MESON_CLK(priv, HDMI_TX_SEL), hdmi_tx_src);
+	clk_prepare_enable(MESON_CLK(priv, HDMI_TX));
+
+	if (hdmi_use_enci) {
+		cts_enc_sel = MESON_CLK(priv, CTS_ENCI_SEL);
+		cts_enc = MESON_CLK(priv, CTS_ENCI);
+	} else {
+		cts_enc_sel = MESON_CLK(priv, CTS_ENCP_SEL);
+		cts_enc = MESON_CLK(priv, CTS_ENCP);
 	}
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL2,
-				   HDMI_TX_PIXEL_EN, HDMI_TX_PIXEL_EN);
 
 	/* Set ENCI/ENCP Source */
-	switch (venc_div) {
-	case 1:
-		/* enable vclk_div1 gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-				   VCLK_DIV1_EN, VCLK_DIV1_EN);
-
-		if (hdmi_use_enci)
-			/* select vclk_div1 for enci */
-			regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-					   CTS_ENCI_SEL_MASK, 0);
-		else
-			/* select vclk_div1 for encp */
-			regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-					   CTS_ENCP_SEL_MASK, 0);
-		break;
-	case 2:
-		/* enable vclk_div2 gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-				   VCLK_DIV2_EN, VCLK_DIV2_EN);
-
-		if (hdmi_use_enci)
-			/* select vclk_div2 for enci */
-			regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-				CTS_ENCI_SEL_MASK, 1 << CTS_ENCI_SEL_SHIFT);
-		else
-			/* select vclk_div2 for encp */
-			regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-				CTS_ENCP_SEL_MASK, 1 << CTS_ENCP_SEL_SHIFT);
-		break;
-	case 4:
-		/* enable vclk_div4 gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-				   VCLK_DIV4_EN, VCLK_DIV4_EN);
-
-		if (hdmi_use_enci)
-			/* select vclk_div4 for enci */
-			regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-				CTS_ENCI_SEL_MASK, 2 << CTS_ENCI_SEL_SHIFT);
-		else
-			/* select vclk_div4 for encp */
-			regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-				CTS_ENCP_SEL_MASK, 2 << CTS_ENCP_SEL_SHIFT);
-		break;
-	case 6:
-		/* enable vclk_div6 gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-				   VCLK_DIV6_EN, VCLK_DIV6_EN);
-
-		if (hdmi_use_enci)
-			/* select vclk_div6 for enci */
-			regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-				CTS_ENCI_SEL_MASK, 3 << CTS_ENCI_SEL_SHIFT);
-		else
-			/* select vclk_div6 for encp */
-			regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-				CTS_ENCP_SEL_MASK, 3 << CTS_ENCP_SEL_SHIFT);
-		break;
-	case 12:
-		/* enable vclk_div12 gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL,
-				   VCLK_DIV12_EN, VCLK_DIV12_EN);
-
-		if (hdmi_use_enci)
-			/* select vclk_div12 for enci */
-			regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-				CTS_ENCI_SEL_MASK, 4 << CTS_ENCI_SEL_SHIFT);
-		else
-			/* select vclk_div12 for encp */
-			regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-				CTS_ENCP_SEL_MASK, 4 << CTS_ENCP_SEL_SHIFT);
-		break;
-	}
+	venc_src = meson_vclk_src(priv, venc_div);
+	clk_set_parent(cts_enc_sel, venc_src);
 
-	if (hdmi_use_enci)
-		/* Enable ENCI clock gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL2,
-				   CTS_ENCI_EN, CTS_ENCI_EN);
-	else
-		/* Enable ENCP clock gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL2,
-				   CTS_ENCP_EN, CTS_ENCP_EN);
-
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL, VCLK_EN, VCLK_EN);
+	/* Enable ENCI/ENCP clock gate */
+	clk_prepare_enable(cts_enc);
+	dump_pll(priv, "after");
 }
 
 void meson_vclk_setup(struct meson_drm *priv, unsigned int target,
@@ -1129,3 +825,20 @@ void meson_vclk_setup(struct meson_drm *priv, unsigned int target,
 		       hdmi_use_enci, vic_alternate_clock);
 }
 EXPORT_SYMBOL_GPL(meson_vclk_setup);
+
+void meson_vclk_disable(struct meson_drm *priv, unsigned int target, bool hdmi_use_enci)
+{
+	if (target == MESON_VCLK_TARGET_CVBS) {
+		clk_disable_unprepare(MESON_CLK(priv, CTS_VDAC));
+		clk_disable_unprepare(MESON_CLK(priv, CTS_ENCI));
+		return;
+	}
+
+	if (hdmi_use_enci)
+		clk_disable_unprepare(MESON_CLK(priv, CTS_ENCI));
+	else
+		clk_disable_unprepare(MESON_CLK(priv, CTS_ENCP));
+
+	clk_disable_unprepare(MESON_CLK(priv, HDMI_TX));
+}
+EXPORT_SYMBOL_GPL(meson_vclk_disable);
diff --git a/drivers/gpu/drm/meson/meson_vclk.h b/drivers/gpu/drm/meson/meson_vclk.h
index 7ac55744e574..32214504869e 100644
--- a/drivers/gpu/drm/meson/meson_vclk.h
+++ b/drivers/gpu/drm/meson/meson_vclk.h
@@ -34,4 +34,6 @@ void meson_vclk_setup(struct meson_drm *priv, unsigned int target,
 		      unsigned long long venc_freq, unsigned long long dac_freq,
 		      bool hdmi_use_enci);
 
+void meson_vclk_disable(struct meson_drm *priv, unsigned int target, bool hdmi_use_enci);
+
 #endif /* __MESON_VCLK_H */

-- 
2.56.1

