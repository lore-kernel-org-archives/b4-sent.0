From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Tue, 22 Dec 2026 23:29:51 +0100
Subject: [PATCH RFT 2/7] drm/meson: add clock enum and name table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-aml-drm-to-ccf-v1-2-da0a6effd5ab@aliel.fr>
References: <20261222-aml-drm-to-ccf-v1-0-da0a6effd5ab@aliel.fr>
In-Reply-To: <20261222-aml-drm-to-ccf-v1-0-da0a6effd5ab@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: Lucas Tanure <tanure@linux.com>, dri-devel@lists.freedesktop.org, 
 linux-amlogic@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4125;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=/T+JSuTC3uRbVnqXpGfX4lhFvOiwfECYLDu7PVcx1N4=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bWr7KbDOffyE7qeVVptpfb58KyCi/ben43nZeLSvTC9
 ganGu7oKGVhEONikBVTZOmfa3ni3eWjZ77uUU+BmcPKBDKEgYtTACaS2snwP8bBRn1RlUr06epH
 JxeKOT8I9LGw3MT0Np89KSFh5v8zfYwM8w85MgWJnNRnqvW/za3873zbjzOspo8+ONekb9s7XZi
 bHwA=
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an enum describing the clocks of the video clock tree (HDMI PLL,
vid_pll, VCLK/VCLK2 dividers, ENCI/ENCP/VDAC/HDMI-TX muxes and gates)
together with a table of their names as used in the "clock-names"
property of the VPU node.

Store them in a clk_bulk_data array in struct meson_drm and fetch them
at bind time with devm_clk_bulk_get(). The enum value is used as index
into the array, so users can select a given clock without looking it up
by name.

No functional change yet: the clocks are only acquired here, they are
consumed by the conversion to the common clock framework in a following
patch.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/gpu/drm/meson/meson_drv.c | 36 ++++++++++++++++++++++++++++++++++++
 drivers/gpu/drm/meson/meson_drv.h | 23 +++++++++++++++++++++++
 2 files changed, 59 insertions(+)

diff --git a/drivers/gpu/drm/meson/meson_drv.c b/drivers/gpu/drm/meson/meson_drv.c
index 49ff9f1f16d3..392f4f4ca08f 100644
--- a/drivers/gpu/drm/meson/meson_drv.c
+++ b/drivers/gpu/drm/meson/meson_drv.c
@@ -58,6 +58,25 @@
  * - Powering Up HDMI controller and PHY
  */
 
+static const char * const meson_drm_clk_names[MESON_CLK_COUNT] = {
+	[MESON_CLK_VCLK_DIV]		= "vclk_div",
+	[MESON_CLK_VCLK_DIV1]		= "vclk_div1",
+	[MESON_CLK_VCLK2_DIV]		= "vclk2_div",
+	[MESON_CLK_VCLK2_DIV1]		= "vclk2_div1",
+	[MESON_CLK_CTS_ENCI_SEL]	= "cts_enci_sel",
+	[MESON_CLK_CTS_ENCI]		= "cts_enci",
+	[MESON_CLK_CTS_ENCP]		= "cts_encp",
+	[MESON_CLK_CTS_VDAC]		= "cts_vdac",
+	[MESON_CLK_HDMI_TX]		= "hdmi_tx",
+	[MESON_CLK_HDMI_PLL_DCO]	= "hdmi_pll_dco",
+	[MESON_CLK_HDMI_PLL_OD]		= "hdmi_pll_od",
+	[MESON_CLK_HDMI_PLL_OD2]	= "hdmi_pll_od2",
+	[MESON_CLK_HDMI_PLL]		= "hdmi_pll",
+	[MESON_CLK_VID_PLL]		= "vid_pll",
+	[MESON_CLK_VID_PLL_DIV]		= "vid_pll_div",
+	[MESON_CLK_VPU_INTR]		= "vsync",
+};
+
 static const struct drm_mode_config_funcs meson_mode_config_funcs = {
 	.atomic_check        = drm_atomic_helper_check,
 	.atomic_commit       = drm_atomic_helper_commit,
@@ -178,6 +197,19 @@ static const struct meson_drm_soc_attr meson_drm_soc_attrs[] = {
 	},
 };
 
+static int meson_drm_get_clks(struct device *dev, struct meson_drm *priv)
+{
+	int i;
+
+	for (i = 0; i < MESON_CLK_COUNT; i++)
+		priv->clks[i].id = meson_drm_clk_names[i];
+
+	if (of_property_present(dev->of_node, "clock-names"))
+		return devm_clk_bulk_get(dev, MESON_CLK_COUNT, priv->clks);
+
+	return 0;
+}
+
 static int meson_drv_bind_master(struct device *dev, bool has_components)
 {
 	struct platform_device *pdev = to_platform_device(dev);
@@ -241,6 +273,10 @@ static int meson_drv_bind_master(struct device *dev, bool has_components)
 		goto free_drm;
 	}
 
+	ret = meson_drm_get_clks(dev, priv);
+	if (ret)
+		goto free_drm;
+
 	priv->canvas = meson_canvas_get(dev);
 	if (IS_ERR(priv->canvas)) {
 		ret = PTR_ERR(priv->canvas);
diff --git a/drivers/gpu/drm/meson/meson_drv.h b/drivers/gpu/drm/meson/meson_drv.h
index be4b0e4df6e1..5b34c159cace 100644
--- a/drivers/gpu/drm/meson/meson_drv.h
+++ b/drivers/gpu/drm/meson/meson_drv.h
@@ -7,6 +7,7 @@
 #ifndef __MESON_DRV_H
 #define __MESON_DRV_H
 
+#include <linux/clk.h>
 #include <linux/device.h>
 #include <linux/of.h>
 #include <linux/regmap.h>
@@ -31,6 +32,26 @@ enum {
 	MESON_ENC_LAST,
 };
 
+enum meson_drm_clk {
+	MESON_CLK_VCLK_DIV,
+	MESON_CLK_VCLK_DIV1,
+	MESON_CLK_VCLK2_DIV,
+	MESON_CLK_VCLK2_DIV1,
+	MESON_CLK_CTS_ENCI_SEL,
+	MESON_CLK_CTS_ENCI,
+	MESON_CLK_CTS_ENCP,
+	MESON_CLK_CTS_VDAC,
+	MESON_CLK_HDMI_TX,
+	MESON_CLK_HDMI_PLL_DCO,
+	MESON_CLK_HDMI_PLL_OD,
+	MESON_CLK_HDMI_PLL_OD2,
+	MESON_CLK_HDMI_PLL,
+	MESON_CLK_VID_PLL,
+	MESON_CLK_VID_PLL_DIV,
+	MESON_CLK_VPU_INTR,
+	MESON_CLK_COUNT,
+};
+
 struct meson_drm_match_data {
 	enum vpu_compatible compat;
 	struct meson_afbcd_ops *afbcd_ops;
@@ -174,6 +195,8 @@ struct meson_drm {
 		u64 modifier;
 		u32 format;
 	} afbcd;
+
+	struct clk_bulk_data clks[MESON_CLK_COUNT];
 };
 
 static inline int meson_vpu_is_compatible(struct meson_drm *priv,

-- 
2.56.1

