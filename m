From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Sat, 12 Dec 2026 21:45:09 +0100
Subject: [PATCH RFC/RFT v2 12/18] drm/meson: add clock enum and name table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-aml_pll_clock-v2-12-e23b60e8a3d8@aliel.fr>
References: <20261212-aml_pll_clock-v2-0-e23b60e8a3d8@aliel.fr>
In-Reply-To: <20261212-aml_pll_clock-v2-0-e23b60e8a3d8@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-amlogic@lists.infradead.org, linux-clk@vger.kernel.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4752;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=wi1akXpa8Eqp5088QxyBZpV2OfQk2uK9jNiuRvqi6zY=;
 b=kA0DAAoWKo0VA3vnMSIByyZiAGsdsnagQVIPTwkrryQYC8gmSSbx4/7IaQJZXrvxn535DaRIr
 4h1BAAWCgAdFiEEj505yO7Txcz1vCdkKo0VA3vnMSIFAmsdsnYACgkQKo0VA3vnMSJB+wD5ATun
 Jf6ogWT42dBgupgFZfUpgr3hiNsHh7HMIdgTEJgBAPcggpdtJp+ZtZRBuvnT0KtKZTejUpfqSFO
 FcNrf2BgK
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
 drivers/gpu/drm/meson/meson_drv.c | 45 +++++++++++++++++++++++++++++++++++++++
 drivers/gpu/drm/meson/meson_drv.h | 32 ++++++++++++++++++++++++++++
 2 files changed, 77 insertions(+)

diff --git a/drivers/gpu/drm/meson/meson_drv.c b/drivers/gpu/drm/meson/meson_drv.c
index 49ff9f1f16d3..909b6f18a1a8 100644
--- a/drivers/gpu/drm/meson/meson_drv.c
+++ b/drivers/gpu/drm/meson/meson_drv.c
@@ -58,6 +58,34 @@
  * - Powering Up HDMI controller and PHY
  */
 
+static const char * const meson_drm_clk_names[MESON_CLK_COUNT] = {
+	[MESON_CLK_VCLK_SEL]		= "vclk_sel",
+	[MESON_CLK_VCLK_DIV]		= "vclk_div",
+	[MESON_CLK_VCLK_DIV1]		= "vclk_div1",
+	[MESON_CLK_VCLK_DIV2]		= "vclk_div2",
+	[MESON_CLK_VCLK_DIV4]		= "vclk_div4",
+	[MESON_CLK_VCLK_DIV6]		= "vclk_div6",
+	[MESON_CLK_VCLK_DIV12]		= "vclk_div12",
+	[MESON_CLK_VCLK2_SEL]		= "vclk2_sel",
+	[MESON_CLK_VCLK2_DIV]		= "vclk2_div",
+	[MESON_CLK_VCLK2_DIV1]		= "vclk2_div1",
+	[MESON_CLK_CTS_ENCI_SEL]	= "cts_enci_sel",
+	[MESON_CLK_CTS_ENCP_SEL]	= "cts_encp_sel",
+	[MESON_CLK_CTS_VDAC_SEL]	= "cts_vdac_sel",
+	[MESON_CLK_HDMI_TX_SEL]		= "hdmi_tx_sel",
+	[MESON_CLK_CTS_ENCI]		= "cts_enci",
+	[MESON_CLK_CTS_ENCP]		= "cts_encp",
+	[MESON_CLK_CTS_VDAC]		= "cts_vdac",
+	[MESON_CLK_HDMI_TX]		= "hdmi_tx",
+	[MESON_CLK_HDMI_PLL_DCO]	= "hdmi_pll_dco",
+	[MESON_CLK_HDMI_PLL_OD]		= "hdmi_pll_od",
+	[MESON_CLK_HDMI_PLL_OD2]	= "hdmi_pll_od2",
+	[MESON_CLK_HDMI_PLL]		= "hdmi_pll",
+	[MESON_CLK_VID_PLL]		= "vid_pll",
+	[MESON_CLK_VID_PLL_SEL]		= "vid_pll_sel",
+	[MESON_CLK_VID_PLL_DIV]		= "vid_pll_div",
+};
+
 static const struct drm_mode_config_funcs meson_mode_config_funcs = {
 	.atomic_check        = drm_atomic_helper_check,
 	.atomic_commit       = drm_atomic_helper_commit,
@@ -178,6 +206,19 @@ static const struct meson_drm_soc_attr meson_drm_soc_attrs[] = {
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
@@ -241,6 +282,10 @@ static int meson_drv_bind_master(struct device *dev, bool has_components)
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
index be4b0e4df6e1..5ca4d3562db4 100644
--- a/drivers/gpu/drm/meson/meson_drv.h
+++ b/drivers/gpu/drm/meson/meson_drv.h
@@ -7,6 +7,7 @@
 #ifndef __MESON_DRV_H
 #define __MESON_DRV_H
 
+#include <linux/clk.h>
 #include <linux/device.h>
 #include <linux/of.h>
 #include <linux/regmap.h>
@@ -31,6 +32,35 @@ enum {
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
 struct meson_drm_match_data {
 	enum vpu_compatible compat;
 	struct meson_afbcd_ops *afbcd_ops;
@@ -174,6 +204,8 @@ struct meson_drm {
 		u64 modifier;
 		u32 format;
 	} afbcd;
+
+	struct clk_bulk_data clks[MESON_CLK_COUNT];
 };
 
 static inline int meson_vpu_is_compatible(struct meson_drm *priv,

-- 
2.56.1

