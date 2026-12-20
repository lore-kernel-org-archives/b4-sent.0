From: Mayank Raut <msingh2127@gmail.com>
Date: Sun, 20 Dec 2026 13:26:10 +0000
Subject: [PATCH 2/2] phy: amlogic: phy-meson-g12a-usb2: Add SC2 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261220-sc2-phy-v1-2-302c33ba949c@gmail.com>
References: <20261220-sc2-phy-v1-0-302c33ba949c@gmail.com>
In-Reply-To: <20261220-sc2-phy-v1-0-302c33ba949c@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Vinod Koul <vkoul@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 linux-phy@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797773170; l=3187;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=BdVKYCmbGkadElxvZk1yTAvd3SjpAus/SI4hoYo80Mo=;
 b=9jg/2u6LMjnW4Fwn+k82itqeqP7fxovi2DfeZN9pKXIKNH0lG9Bw8UdzfFeknCNW/Wl6CEEPG
 tRg+hQwDhl1APnsERRQAmzOMwT+KqVSXOQGgu6BBtlnR3sv5O6W4kVK
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) USB2 PHY needs the PLL DCO clock select bit
set in R18, as on A1 and S4. Amlogic's SC2 device tree specifies
0xac5f69e5 for R18, edge-drive trim 3 in R20 and 0x78000 in R13.
Use the G12A tuning path with the additional DCO bit rather than the
S4 edge-drive trim and disconnect threshold.

Keep the G12A R4 calibration setting (0x080f0f0f) used during USB
peripheral testing. The vendor DT lists 0x08000fff for pll-setting-5;
the two values are not identical.

Extend the S4 support added by Christian Stefan Kövér-Draxl.

Link: https://nest-open-source.googlesource.com/manifest_repos/kernel/+/3826944a9160b6e9b8cc883d9696bc516f4cf019/arch/arm64/boot/dts/amlogic/meson-sc2.dtsi#704
Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 drivers/phy/amlogic/phy-meson-g12a-usb2.c | 15 +++++++++++----
 1 file changed, 11 insertions(+), 4 deletions(-)

diff --git a/drivers/phy/amlogic/phy-meson-g12a-usb2.c b/drivers/phy/amlogic/phy-meson-g12a-usb2.c
index 5fe9d484d349..349859c2cbce 100644
--- a/drivers/phy/amlogic/phy-meson-g12a-usb2.c
+++ b/drivers/phy/amlogic/phy-meson-g12a-usb2.c
@@ -151,6 +151,7 @@ enum meson_soc_id {
 	MESON_SOC_G12A  = 0,
 	MESON_SOC_A1,
 	MESON_SOC_S4,
+	MESON_SOC_SC2,
 };
 
 struct phy_meson_g12a_usb2_priv {
@@ -222,9 +223,11 @@ static int phy_meson_g12a_usb2_init(struct phy *phy)
 	/*
 	 * The S4 shares the A1's MPLL programming: its stock "pll-setting-3"
 	 * (0xac5f69e5) is the G12A R18 value with MPLL_DCO_CLK_SEL (bit 13)
-	 * set, which is exactly what the A1 path adds here.
+	 * set, which is exactly what the A1 path adds here. The SC2 uses the
+	 * same value.
 	 */
-	if (priv->soc_id == MESON_SOC_A1 || priv->soc_id == MESON_SOC_S4)
+	if (priv->soc_id == MESON_SOC_A1 || priv->soc_id == MESON_SOC_S4 ||
+	    priv->soc_id == MESON_SOC_SC2)
 		value |= PHY_CTRL_R18_MPLL_DCO_CLK_SEL;
 
 	regmap_write(priv->regmap, PHY_CTRL_R18, value);
@@ -255,7 +258,7 @@ static int phy_meson_g12a_usb2_init(struct phy *phy)
 		value |= FIELD_PREP(PHY_CTRL_R20_USB2_EDGE_DRV_TRIM_1_0, 3);
 	regmap_write(priv->regmap, PHY_CTRL_R20, value);
 
-	if (priv->soc_id == MESON_SOC_G12A)
+	if (priv->soc_id == MESON_SOC_G12A || priv->soc_id == MESON_SOC_SC2)
 		regmap_write(priv->regmap, PHY_CTRL_R4,
 			     FIELD_PREP(PHY_CTRL_R4_CALIB_CODE_7_0, 0xf) |
 			     FIELD_PREP(PHY_CTRL_R4_CALIB_CODE_15_8, 0xf) |
@@ -296,7 +299,7 @@ static int phy_meson_g12a_usb2_init(struct phy *phy)
 		value |= FIELD_PREP(PHY_CTRL_R3_HSDIC_REF, 1);
 	regmap_write(priv->regmap, PHY_CTRL_R3, value);
 
-	if (priv->soc_id == MESON_SOC_G12A) {
+	if (priv->soc_id == MESON_SOC_G12A || priv->soc_id == MESON_SOC_SC2) {
 		/* Analog Settings */
 		regmap_write(priv->regmap, PHY_CTRL_R14, 0);
 		regmap_write(priv->regmap, PHY_CTRL_R13,
@@ -391,6 +394,10 @@ static const struct of_device_id phy_meson_g12a_usb2_of_match[] = {
 		.compatible = "amlogic,s4-usb2-phy",
 		.data = (void *)MESON_SOC_S4,
 	},
+	{
+		.compatible = "amlogic,sc2-usb2-phy",
+		.data = (void *)MESON_SOC_SC2,
+	},
 	{ /* Sentinel */ }
 };
 MODULE_DEVICE_TABLE(of, phy_meson_g12a_usb2_of_match);

-- 
2.43.0

