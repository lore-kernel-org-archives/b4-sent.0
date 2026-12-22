From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Tue, 22 Dec 2026 23:29:53 +0100
Subject: [PATCH RFT 4/7] drm/meson: vclk: convert to CCF
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-aml-drm-to-ccf-v1-4-da0a6effd5ab@aliel.fr>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=34489;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=kZ29opPopX8ZtK4eN6ahpDoMfsAmjZpqvGcKAAYWzww=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bWrwqfK9sfbA/Kux2TEn1+Y1esZ++O2Xlblu35vWf+m
 rvN8f+fdpSyMIhxMciKKbL0z7U88e7y0TNf96inwMxhZQIZwsDFKQAT6VnF8JNRvX3X86Jybhmd
 zyVTe1Ovih40Uw0//P7HlFvT/2S96+hn+J89acJyeV0270CP2d1VAhEmktY5EuwvTDbExWxsOBf
 EyAIA
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace the raw HHI register programming of the video clock tree with
calls to the common clock framework, using the clocks obtained from the
VPU node.

This covers the HDMI PLL (DCO, OD, OD2), the vid_pll divider, the
VCLK/VCLK2 dividers, and the ENCI/ENCP/VDAC/HDMI-TX muxes and gates,
for both the HDMI and CVBS paths. The per-SoC PLL setup sequences and
the associated lock polling are now the responsibility of the clock
controller drivers, so the open-coded versions are dropped.

meson_hdmi_pll_generic_set() no longer programs the PLL: it only
computes the OD factors and the resulting rate, which meson_vclk_set()
then applies through clk_set_rate() along the DCO -> OD -> OD2 -> PLL
chain.

Add meson_vclk_disable() to release the gates enabled by
meson_vclk_setup().

While at it enable and disable VPU_INTR in meson_venc.c

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/gpu/drm/meson/meson_crtc.c         |   8 +-
 drivers/gpu/drm/meson/meson_drv.h          |   1 +
 drivers/gpu/drm/meson/meson_encoder_cvbs.c |   2 +
 drivers/gpu/drm/meson/meson_encoder_hdmi.c |   2 +
 drivers/gpu/drm/meson/meson_vclk.c         | 702 ++++++-----------------------
 drivers/gpu/drm/meson/meson_vclk.h         |   2 +
 drivers/gpu/drm/meson/meson_venc.c         |  25 +-
 drivers/gpu/drm/meson/meson_venc.h         |   2 +-
 8 files changed, 175 insertions(+), 569 deletions(-)

diff --git a/drivers/gpu/drm/meson/meson_crtc.c b/drivers/gpu/drm/meson/meson_crtc.c
index 056dbea8deec..476ad88a3a3e 100644
--- a/drivers/gpu/drm/meson/meson_crtc.c
+++ b/drivers/gpu/drm/meson/meson_crtc.c
@@ -51,9 +51,15 @@ static int meson_crtc_enable_vblank(struct drm_crtc *crtc)
 {
 	struct meson_crtc *meson_crtc = to_meson_crtc(crtc);
 	struct meson_drm *priv = meson_crtc->priv;
+	int ret;
 
 	meson_crtc->vsync_disabled = false;
-	meson_venc_enable_vsync(priv);
+
+	ret = meson_venc_enable_vsync(priv);
+	if (ret) {
+		meson_crtc->vsync_disabled = true;
+		return ret;
+	}
 
 	return 0;
 }
diff --git a/drivers/gpu/drm/meson/meson_drv.h b/drivers/gpu/drm/meson/meson_drv.h
index 1545eb5a3982..fae12f7151e6 100644
--- a/drivers/gpu/drm/meson/meson_drv.h
+++ b/drivers/gpu/drm/meson/meson_drv.h
@@ -196,6 +196,7 @@ struct meson_drm {
 		bool hdmi_repeat;
 		bool venc_repeat;
 		bool hdmi_use_enci;
+		bool vsync_clk_enabled;
 	} venc;
 
 	struct {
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
index c4355c5cc340..9649c967f77b 100644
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
index c0be0b7655bf..a9a9a51d6063 100644
--- a/drivers/gpu/drm/meson/meson_vclk.c
+++ b/drivers/gpu/drm/meson/meson_vclk.c
@@ -5,6 +5,7 @@
  * Copyright (C) 2015 Amlogic, Inc. All rights reserved.
  */
 
+#include <linux/clk.h>
 #include <linux/export.h>
 
 #include <drm/drm_print.h>
@@ -46,72 +47,17 @@
  * 1.5, 3.5, 3.75... to generate special 2K and 4K 10bit clocks.
  */
 
-/* HHI Registers */
-#define HHI_VID_PLL_CLK_DIV	0x1a0 /* 0x68 offset in data sheet */
-#define VID_PLL_EN		BIT(19)
-#define VID_PLL_BYPASS		BIT(18)
-#define VID_PLL_PRESET		BIT(15)
-#define HHI_VIID_CLK_DIV	0x128 /* 0x4a offset in data sheet */
-#define VCLK2_DIV_MASK		0xff
-#define VCLK2_DIV_EN		BIT(16)
-#define VCLK2_DIV_RESET		BIT(17)
-#define CTS_VDAC_SEL_MASK	(0xf << 28)
-#define CTS_VDAC_SEL_SHIFT	28
-#define HHI_VIID_CLK_CNTL	0x12c /* 0x4b offset in data sheet */
-#define VCLK2_EN		BIT(19)
-#define VCLK2_SEL_MASK		(0x7 << 16)
-#define VCLK2_SEL_SHIFT		16
-#define VCLK2_SOFT_RESET	BIT(15)
-#define VCLK2_DIV1_EN		BIT(0)
-#define HHI_VID_CLK_DIV		0x164 /* 0x59 offset in data sheet */
-#define VCLK_DIV_MASK		0xff
-#define VCLK_DIV_EN		BIT(16)
-#define VCLK_DIV_RESET		BIT(17)
-#define CTS_ENCP_SEL_MASK	(0xf << 24)
-#define CTS_ENCP_SEL_SHIFT	24
-#define CTS_ENCI_SEL_MASK	(0xf << 28)
-#define CTS_ENCI_SEL_SHIFT	28
-#define HHI_VID_CLK_CNTL	0x17c /* 0x5f offset in data sheet */
-#define VCLK_EN			BIT(19)
-#define VCLK_SEL_MASK		(0x7 << 16)
-#define VCLK_SEL_SHIFT		16
-#define VCLK_SOFT_RESET		BIT(15)
-#define VCLK_DIV1_EN		BIT(0)
-#define VCLK_DIV2_EN		BIT(1)
-#define VCLK_DIV4_EN		BIT(2)
-#define VCLK_DIV6_EN		BIT(3)
-#define VCLK_DIV12_EN		BIT(4)
-#define HHI_VID_CLK_CNTL2	0x194 /* 0x65 offset in data sheet */
-#define CTS_ENCI_EN		BIT(0)
-#define CTS_ENCP_EN		BIT(2)
-#define CTS_VDAC_EN		BIT(4)
-#define HDMI_TX_PIXEL_EN	BIT(5)
-#define HHI_HDMI_CLK_CNTL	0x1cc /* 0x73 offset in data sheet */
-#define HDMI_TX_PIXEL_SEL_MASK	(0xf << 16)
-#define HDMI_TX_PIXEL_SEL_SHIFT	16
-#define CTS_HDMI_SYS_SEL_MASK	(0x7 << 9)
-#define CTS_HDMI_SYS_DIV_MASK	(0x7f)
-#define CTS_HDMI_SYS_EN		BIT(8)
-
-#define HHI_VDAC_CNTL0		0x2F4 /* 0xbd offset in data sheet */
-#define HHI_VDAC_CNTL1		0x2F8 /* 0xbe offset in data sheet */
-
-#define HHI_HDMI_PLL_CNTL	0x320 /* 0xc8 offset in data sheet */
-#define HHI_HDMI_PLL_CNTL_EN	BIT(30)
-#define HHI_HDMI_PLL_CNTL2	0x324 /* 0xc9 offset in data sheet */
-#define HHI_HDMI_PLL_CNTL3	0x328 /* 0xca offset in data sheet */
-#define HHI_HDMI_PLL_CNTL4	0x32C /* 0xcb offset in data sheet */
-#define HHI_HDMI_PLL_CNTL5	0x330 /* 0xcc offset in data sheet */
-#define HHI_HDMI_PLL_CNTL6	0x334 /* 0xcd offset in data sheet */
-#define HHI_HDMI_PLL_CNTL7	0x338 /* 0xce offset in data sheet */
-
-#define HDMI_PLL_RESET		BIT(28)
-#define HDMI_PLL_RESET_G12A	BIT(29)
-#define HDMI_PLL_LOCK		BIT(31)
-#define HDMI_PLL_LOCK_G12A	(3 << 30)
-
 #define FREQ_1000_1001(_freq)	DIV_ROUND_CLOSEST_ULL((_freq) * 1000ULL, 1001ULL)
 
+#define MESON_CLK(priv, name)	((priv)->clks[MESON_CLK_##name].clk)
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
@@ -133,103 +79,79 @@ enum {
 
 static void meson_vid_pll_set(struct meson_drm *priv, unsigned int div)
 {
-	unsigned int shift_val = 0;
-	unsigned int shift_sel = 0;
+	unsigned long parent, rate;
+	unsigned int mult = 1, divider;
+	int ret;
 
-	/* Disable vid_pll output clock */
-	regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV, VID_PLL_EN, 0);
-	regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV, VID_PLL_PRESET, 0);
+	parent = clk_get_rate(MESON_CLK(priv, HDMI_PLL));
+	if (!parent)
+		dev_err(priv->dev, "Error get clk HDMI_PLL\n");
 
 	switch (div) {
+	case VID_PLL_DIV_1:
+		ret = clk_set_rate(MESON_CLK(priv, VID_PLL), parent);
+		if (ret)
+			dev_err(priv->dev, "Set rate vid_pll error: %d\n", ret);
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
+		mult = 4;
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
+	rate = DIV_ROUND_UP_ULL((u64)parent * mult, divider);
 
-	/* Enable the vid_pll output clock */
-	regmap_update_bits(priv->hhi, HHI_VID_PLL_CLK_DIV,
-				VID_PLL_EN, VID_PLL_EN);
+	ret = clk_set_rate(MESON_CLK(priv, VID_PLL_DIV), rate);
+	if (ret)
+		dev_err(priv->dev, "Set rate vid_pll_div error: %d\n", ret);
+	ret = clk_set_rate(MESON_CLK(priv, VID_PLL), rate);
+	if (ret)
+		dev_err(priv->dev, "Set rate vid_pll error: %d\n", ret);
 }
 
 /*
@@ -239,104 +161,35 @@ static void meson_vid_pll_set(struct meson_drm *priv, unsigned int div)
  */
 static void meson_venci_cvbs_clock_config(struct meson_drm *priv)
 {
-	unsigned int val;
+	unsigned long long rate;
 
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
+	rate = DIV_ROUND_UP_ULL(rate, 2);	/* OD = 2 -> 1.485 GHz */
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL_OD), rate);
+	rate = clk_get_rate(MESON_CLK(priv, HDMI_PLL_OD));
 
-	/* Disable VCLK2 */
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL, VCLK2_EN, 0);
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL_OD2), rate);	/* OD2 = 1 */
+	rate = clk_get_rate(MESON_CLK(priv, HDMI_PLL_OD2));
+
+	clk_set_rate(MESON_CLK(priv, HDMI_PLL), rate);		/* OD3 = 1 */
 
 	/* Setup vid_pll to /1 */
 	meson_vid_pll_set(priv, VID_PLL_DIV_1);
 
 	/* Setup the VCLK2 divider value to achieve 27MHz */
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_DIV,
-				VCLK2_DIV_MASK, (55 - 1));
-
-	/* select vid_pll for vclk2 */
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A))
-		regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL,
-					VCLK2_SEL_MASK, (0 << VCLK2_SEL_SHIFT));
-	else
-		regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL,
-					VCLK2_SEL_MASK, (4 << VCLK2_SEL_SHIFT));
-
-	/* enable vclk2 gate */
-	regmap_update_bits(priv->hhi, HHI_VIID_CLK_CNTL, VCLK2_EN, VCLK2_EN);
+	clk_set_rate(MESON_CLK(priv, VCLK2_DIV), 27000000);
 
 	/* select vclk_div1 for enci */
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_DIV,
-				CTS_ENCI_SEL_MASK, (8 << CTS_ENCI_SEL_SHIFT));
-	/* select vclk_div1 for vdac */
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
+	clk_set_parent(MESON_CLK(priv, CTS_ENCI_SEL), MESON_CLK(priv, VCLK2_DIV1));
 
 	/* enable enci_clk */
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL2,
-				CTS_ENCI_EN, CTS_ENCI_EN);
+	clk_prepare_enable(MESON_CLK(priv, CTS_ENCI));
 	/* enable vdac_clk */
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL2,
-				CTS_VDAC_EN, CTS_VDAC_EN);
+	clk_prepare_enable(MESON_CLK(priv, CTS_VDAC));
 }
 
 enum {
@@ -470,153 +323,6 @@ struct meson_vclk_params {
 	{ /* sentinel */ },
 };
 
-static inline unsigned int pll_od_to_reg(unsigned int od)
-{
-	switch (od) {
-	case 1:
-		return 0;
-	case 2:
-		return 1;
-	case 4:
-		return 2;
-	case 8:
-		return 3;
-	}
-
-	/* Invalid */
-	return 0;
-}
-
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
@@ -742,31 +448,31 @@ EXPORT_SYMBOL_GPL(meson_vclk_dmt_supported_freq);
 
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
@@ -832,217 +538,68 @@ static void meson_vclk_set(struct meson_drm *priv,
 			   unsigned int hdmi_tx_div, unsigned int venc_div,
 			   bool hdmi_use_enci, bool vic_alternate_clock)
 {
-	unsigned int m = 0, frac = 0;
-
-	/* Set HDMI-TX sys clock */
-	regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-			   CTS_HDMI_SYS_SEL_MASK, 0);
-	regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-			   CTS_HDMI_SYS_DIV_MASK, 0);
-	regmap_update_bits(priv->hhi, HHI_HDMI_CLK_CNTL,
-			   CTS_HDMI_SYS_EN, CTS_HDMI_SYS_EN);
+	struct clk *cts_enc;
+	struct meson_hdmi_pll_params pll_params;
+	unsigned long long rate;
+	int ret;
 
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
-	}
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL2,
-				   HDMI_TX_PIXEL_EN, HDMI_TX_PIXEL_EN);
+	rate = clk_get_rate(MESON_CLK(priv, VCLK_DIV));
+	ret = clk_set_rate(MESON_CLK(priv, HDMI_TX), DIV_ROUND_CLOSEST_ULL(rate, hdmi_tx_div));
+	if (ret)
+		dev_err(priv->dev, "Set rate hdmi_tx error: %d\n", ret);
+	clk_prepare_enable(MESON_CLK(priv, HDMI_TX));
 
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
 
-	if (hdmi_use_enci)
-		/* Enable ENCI clock gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL2,
-				   CTS_ENCI_EN, CTS_ENCI_EN);
-	else
-		/* Enable ENCP clock gate */
-		regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL2,
-				   CTS_ENCP_EN, CTS_ENCP_EN);
+	if (hdmi_use_enci) {
+		clk_set_parent(MESON_CLK(priv, CTS_ENCI_SEL), MESON_CLK(priv, VCLK_DIV1));
+		cts_enc = MESON_CLK(priv, CTS_ENCI);
+	} else {
+		cts_enc = MESON_CLK(priv, CTS_ENCP);
+		ret = clk_set_rate(cts_enc, DIV_ROUND_CLOSEST_ULL(rate, venc_div));
+		if (ret)
+			dev_err(priv->dev, "Set rate cts_encp error: %d\n", ret);
+	}
 
-	regmap_update_bits(priv->hhi, HHI_VID_CLK_CNTL, VCLK_EN, VCLK_EN);
+	/* Enable ENCI/ENCP clock gate */
+	clk_prepare_enable(cts_enc);
 }
 
 void meson_vclk_setup(struct meson_drm *priv, unsigned int target,
@@ -1129,3 +686,20 @@ void meson_vclk_setup(struct meson_drm *priv, unsigned int target,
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
diff --git a/drivers/gpu/drm/meson/meson_venc.c b/drivers/gpu/drm/meson/meson_venc.c
index 4abd0c09b442..d090ad30fe0e 100644
--- a/drivers/gpu/drm/meson/meson_venc.c
+++ b/drivers/gpu/drm/meson/meson_venc.c
@@ -1946,8 +1946,10 @@ unsigned int meson_venci_get_field(struct meson_drm *priv)
 	return readl_relaxed(priv->io_base + _REG(ENCI_INFO_READ)) & BIT(29);
 }
 
-void meson_venc_enable_vsync(struct meson_drm *priv)
+int meson_venc_enable_vsync(struct meson_drm *priv)
 {
+	int ret;
+
 	switch (priv->venc.current_mode) {
 	case MESON_VENC_MODE_MIPI_DSI:
 		writel_relaxed(VENC_INTCTRL_ENCP_LNRST_INT_EN,
@@ -1957,12 +1959,29 @@ void meson_venc_enable_vsync(struct meson_drm *priv)
 		writel_relaxed(VENC_INTCTRL_ENCI_LNRST_INT_EN,
 			       priv->io_base + _REG(VENC_INTCTRL));
 	}
-	regmap_update_bits(priv->hhi, HHI_GCLK_MPEG2, BIT(25), BIT(25));
+
+	if (priv->venc.vsync_clk_enabled)
+		return 0;
+
+	ret = clk_prepare_enable(priv->clks[MESON_CLK_VPU_INTR].clk);
+	if (ret) {
+		writel_relaxed(0, priv->io_base + _REG(VENC_INTCTRL));
+		dev_err(priv->dev, "failed to enable VPU interrupt clock: %pe\n",
+			ERR_PTR(ret));
+		return ret;
+	}
+
+	priv->venc.vsync_clk_enabled = true;
+
+	return 0;
 }
 
 void meson_venc_disable_vsync(struct meson_drm *priv)
 {
-	regmap_update_bits(priv->hhi, HHI_GCLK_MPEG2, BIT(25), 0);
+	if (priv->venc.vsync_clk_enabled) {
+		clk_disable_unprepare(priv->clks[MESON_CLK_VPU_INTR].clk);
+		priv->venc.vsync_clk_enabled = false;
+	}
 	writel_relaxed(0, priv->io_base + _REG(VENC_INTCTRL));
 }
 
diff --git a/drivers/gpu/drm/meson/meson_venc.h b/drivers/gpu/drm/meson/meson_venc.h
index 0f59adb1c6db..3dd925d0ed59 100644
--- a/drivers/gpu/drm/meson/meson_venc.h
+++ b/drivers/gpu/drm/meson/meson_venc.h
@@ -71,7 +71,7 @@ void meson_venc_mipi_dsi_mode_set(struct meson_drm *priv,
 				  const struct drm_display_mode *mode);
 unsigned int meson_venci_get_field(struct meson_drm *priv);
 
-void meson_venc_enable_vsync(struct meson_drm *priv);
+int meson_venc_enable_vsync(struct meson_drm *priv);
 void meson_venc_disable_vsync(struct meson_drm *priv);
 
 void meson_venc_init(struct meson_drm *priv);

-- 
2.56.1

