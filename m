From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Sat, 12 Dec 2026 21:45:15 +0100
Subject: [PATCH NOT FOR MERGE RFC/RFT v2 18/18] drm/meson: vclk: debug
 register dumps
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-aml_pll_clock-v2-18-e23b60e8a3d8@aliel.fr>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4636;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=BeX822S8eTR1kvoiN0xX64/KaFza1aVuAeRVBEQAgvQ=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bsptrz3U97+eulUpfbRmxaMrf6km6E5W2lQ+e6en7/T
 dzC+PFQRykLgxgXg6yYIkv/XMsT7y4fPfN1j3oKzBxWJpAhDFycAjCReUwM/zOYvlrort21sSU2
 hfPAqq6PZ8UOBk2JPdYrOik97ci90EuMDOuWnsxLPT4xLnaxS3aT4gFbgw3fN0x+/aDS4Z9N1Gm
 16zwA
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This commit is for quick debugging only.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/gpu/drm/meson/meson_vclk.c | 62 ++++++++++++++++++++++++++++++++++++++
 1 file changed, 62 insertions(+)

diff --git a/drivers/gpu/drm/meson/meson_vclk.c b/drivers/gpu/drm/meson/meson_vclk.c
index 9eebe06dbf3d..0faecf211c3a 100644
--- a/drivers/gpu/drm/meson/meson_vclk.c
+++ b/drivers/gpu/drm/meson/meson_vclk.c
@@ -47,6 +47,23 @@
  * 1.5, 3.5, 3.75... to generate special 2K and 4K 10bit clocks.
  */
 
+/* HHI Registers */
+#define HHI_VID_PLL_CLK_DIV	0x1a0 /* 0x68 offset in data sheet */
+#define HHI_VIID_CLK_DIV	0x128 /* 0x4a offset in data sheet */
+#define HHI_VIID_CLK_CNTL	0x12c /* 0x4b offset in data sheet */
+#define HHI_VID_CLK_DIV		0x164 /* 0x59 offset in data sheet */
+#define HHI_VID_CLK_CNTL	0x17c /* 0x5f offset in data sheet */
+
+#define HHI_HDMI_CLK_CNTL	0x1cc /* 0x73 offset in data sheet */
+
+#define HHI_HDMI_PLL_CNTL	0x320 /* 0xc8 offset in data sheet */
+#define HHI_HDMI_PLL_CNTL2	0x324 /* 0xc9 offset in data sheet */
+#define HHI_HDMI_PLL_CNTL3	0x328 /* 0xca offset in data sheet */
+#define HHI_HDMI_PLL_CNTL4	0x32C /* 0xcb offset in data sheet */
+#define HHI_HDMI_PLL_CNTL5	0x330 /* 0xcc offset in data sheet */
+#define HHI_HDMI_PLL_CNTL6	0x334 /* 0xcd offset in data sheet */
+#define HHI_HDMI_PLL_CNTL7	0x338 /* 0xce offset in data sheet */
+
 #define FREQ_1000_1001(_freq)	DIV_ROUND_CLOSEST_ULL((_freq) * 1000ULL, 1001ULL)
 
 #define MESON_CLK(priv, name)	((priv)->clks[MESON_CLK_##name].clk)
@@ -139,6 +156,9 @@ static void meson_vid_pll_set(struct meson_drm *priv, unsigned int div)
 	}
 
 	parent = clk_get_rate(MESON_CLK(priv, HDMI_PLL));
+	dev_warn(priv->dev, "clk_hdmi_pll rate: %lu\n", parent);
+	dev_warn(priv->dev, "mult: %d, divider: %d, final div: %llu\n", mult, divider,
+		 DIV_ROUND_CLOSEST_ULL((u64)parent * mult, divider));
 	ret = clk_set_parent(MESON_CLK(priv, VID_PLL_SEL),
 			     MESON_CLK(priv, VID_PLL_DIV));
 	if (ret)
@@ -149,6 +169,40 @@ static void meson_vid_pll_set(struct meson_drm *priv, unsigned int div)
 		dev_err(priv->dev, "Set rate vid_pll_div error: %d\n", ret);
 }
 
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
+}
+
 /*
  * Setup VCLK2 for 27MHz, and enable clocks for ENCI and VDAC
  *
@@ -158,6 +212,9 @@ static void meson_venci_cvbs_clock_config(struct meson_drm *priv)
 {
 	unsigned long long rate;
 
+	dump_viid(priv, "before");
+	dump_pll(priv, "before");
+
 	/* Setup PLL to output 1.485GHz */
 	clk_set_rate(MESON_CLK(priv, HDMI_PLL_DCO), 2970000000);
 
@@ -190,6 +247,8 @@ static void meson_venci_cvbs_clock_config(struct meson_drm *priv)
 	clk_prepare_enable(MESON_CLK(priv, CTS_ENCI));
 	/* enable vdac_clk */
 	clk_prepare_enable(MESON_CLK(priv, CTS_VDAC));
+	dump_viid(priv, "after");
+	dump_pll(priv, "after");
 }
 
 enum {
@@ -555,6 +614,8 @@ static void meson_vclk_set(struct meson_drm *priv,
 	unsigned long long rate;
 	int ret;
 
+	dump_pll(priv, "before");
+
 	/* Set HDMI PLL rate */
 	if (!od1 && !od2 && !od3) {
 		pll_params.freq = pll_base_freq;
@@ -611,6 +672,7 @@ static void meson_vclk_set(struct meson_drm *priv,
 
 	/* Enable ENCI/ENCP clock gate */
 	clk_prepare_enable(cts_enc);
+	dump_pll(priv, "after");
 }
 
 void meson_vclk_setup(struct meson_drm *priv, unsigned int target,

-- 
2.56.1

