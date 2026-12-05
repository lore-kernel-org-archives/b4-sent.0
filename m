From: Alexandre Marquet <tb@a-marquet.fr>
Date: Sun, 06 Dec 2026 00:44:25 +0100
Subject: [PATCH v2 1/4] drm/bridge: analogix_dp: deassert DP_PHY_PD on
 power-on for exynos
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-drm-misc-next-manta-auxbus-v2-1-390b739ce0db@a-marquet.fr>
References: <20261206-drm-misc-next-manta-auxbus-v2-0-390b739ce0db@a-marquet.fr>
In-Reply-To: <20261206-drm-misc-next-manta-auxbus-v2-0-390b739ce0db@a-marquet.fr>
To: Andrzej Hajda <andrzej.hajda@intel.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Robert Foss <rfoss@kernel.org>, 
 Laurent Pinchart <Laurent.pinchart@ideasonboard.com>, 
 Jonas Karlman <jonas@kwiboo.se>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Luca Ceresoli <luca.ceresoli@bootlin.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jingoo Han <jingoohan1@gmail.com>, Inki Dae <inki.dae@samsung.com>, 
 Inki Dae <daeinki@gmail.com>, Seung-Woo Kim <sw0312.kim@samsung.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Krzysztof Kozlowski <krzk@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>, 
 Douglas Anderson <dianders@chromium.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 Lukas Timmermann <linux@timmermann.space>, 
 Henrik Grimler <henrik@grimler.se>, Hendrik Noack <hendrik-noack@gmx.de>, 
 Nikita Zhandarovich <n.zhandarovich@fintech.ru>, 
 Alexandre Marquet <tb@a-marquet.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796514285; l=4232;
 i=tb@a-marquet.fr; s=20261023; h=from:subject:message-id;
 bh=bD7m+8/88W0ylJMwSYgBfk9AUDi1B73KFNs1iIkHE/M=;
 b=poE+k34f9vAPaUhJtP/DacYymZo2j/lS3of223Wfr8t5cLERzLP+ftp/xmixYcYpxAFVNsOsv
 5g7uPQAkBBrAulKBPPTFwCzoMOeT1VrrrKhklTF0uylLjtry5dWb9a8
X-Developer-Key: i=tb@a-marquet.fr; a=ed25519;
 pk=zVRSO6FDK46rqmeA2GuzAhM24eFlUq1QpmXi9/KCFyk=
X-Endpoint-Received: by B4 Relay for tb@a-marquet.fr/20261023 with auth_id=1334
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On exynos platforms at least, calling
analogix_dp_set_analog_power_down() to power on (with enable=false)
AUX_BLOCK or CH[0-3] currently produces no effect, unless the function
is first called to power on everything (by setting block to POWER_ALL or
ANALOG_TOTAL). The reason for this is that DP_PHY_PD being asserted
(which is its default state) renders every other register bit
ineffective.

This is particularly an issue for DP AUX channel initialization, that
tends to happen before anything else (e.g., to request EDID), and thus,
before anything has any chance to request a power on of the whole analog
section of the chip.

This commit allows analogix_dp_set_analog_power_down() to power on any
block, by deasserting DP_PHY_PD if needed. Care is also taken to release
the bandgap power-down bit DP_INC_BG, as appropriate, on power-on.

Signed-off-by: Alexandre Marquet <tb@a-marquet.fr>
---
 drivers/gpu/drm/bridge/analogix/analogix_dp_reg.c | 84 +++++++++++++----------
 1 file changed, 46 insertions(+), 38 deletions(-)

diff --git a/drivers/gpu/drm/bridge/analogix/analogix_dp_reg.c b/drivers/gpu/drm/bridge/analogix/analogix_dp_reg.c
index c1344a3f013ab..894be581a3902 100644
--- a/drivers/gpu/drm/bridge/analogix/analogix_dp_reg.c
+++ b/drivers/gpu/drm/bridge/analogix/analogix_dp_reg.c
@@ -245,6 +245,47 @@ void analogix_dp_set_pll_power_down(struct analogix_dp_device *dp, bool enable)
 	writel(reg, dp->reg_base + pd_addr);
 }
 
+static void analogix_dp_set_aux_ch_power_down(struct analogix_dp_device *dp,
+					      u32 mask,
+					      bool enable)
+{
+	u32 reg;
+	u32 phy_pd_addr = ANALOGIX_DP_PHY_PD;
+
+	if (dp->plat_data && analogix_dp_is_rockchip(dp->plat_data->dev_type))
+		phy_pd_addr = ANALOGIX_DP_PD;
+
+	reg = readl(dp->reg_base + phy_pd_addr);
+	if (enable) {
+		reg |= mask;
+	} else {
+		if (dp->plat_data && (dp->plat_data->dev_type == EXYNOS_DP)) {
+			/* Make sure to release the bandgap power-down bit */
+			if (reg & DP_INC_BG) {
+				reg |= AUX_PD | CH0_PD | CH1_PD | CH2_PD | CH3_PD;
+				writel(reg, dp->reg_base + phy_pd_addr);
+				usleep_range(10, 15);
+				reg &= ~DP_INC_BG;
+				writel(reg, dp->reg_base + phy_pd_addr);
+				usleep_range(10, 15);
+			}
+
+			/* On exynos, register AUX_PD and CH[0-3]_PD have no
+			 * effect if DP_PHY_PD is asserted. So, when powering
+			 * any of them up, we need to deassert DP_PHY_PD first.
+			 */
+			if (reg & DP_PHY_PD) {
+				reg |= AUX_PD | CH0_PD | CH1_PD | CH2_PD | CH3_PD;
+				reg &= ~DP_PHY_PD;
+			}
+		}
+
+		reg &= ~mask;
+	}
+
+	writel(reg, dp->reg_base + phy_pd_addr);
+}
+
 void analogix_dp_set_analog_power_down(struct analogix_dp_device *dp,
 				       enum analog_power_block block,
 				       bool enable)
@@ -263,52 +304,19 @@ void analogix_dp_set_analog_power_down(struct analogix_dp_device *dp,
 		else
 			mask = AUX_PD;
 
-		reg = readl(dp->reg_base + phy_pd_addr);
-		if (enable)
-			reg |= mask;
-		else
-			reg &= ~mask;
-		writel(reg, dp->reg_base + phy_pd_addr);
+		analogix_dp_set_aux_ch_power_down(dp, mask, enable);
 		break;
 	case CH0_BLOCK:
-		mask = CH0_PD;
-		reg = readl(dp->reg_base + phy_pd_addr);
-
-		if (enable)
-			reg |= mask;
-		else
-			reg &= ~mask;
-		writel(reg, dp->reg_base + phy_pd_addr);
+		analogix_dp_set_aux_ch_power_down(dp, CH0_PD, enable);
 		break;
 	case CH1_BLOCK:
-		mask = CH1_PD;
-		reg = readl(dp->reg_base + phy_pd_addr);
-
-		if (enable)
-			reg |= mask;
-		else
-			reg &= ~mask;
-		writel(reg, dp->reg_base + phy_pd_addr);
+		analogix_dp_set_aux_ch_power_down(dp, CH1_PD, enable);
 		break;
 	case CH2_BLOCK:
-		mask = CH2_PD;
-		reg = readl(dp->reg_base + phy_pd_addr);
-
-		if (enable)
-			reg |= mask;
-		else
-			reg &= ~mask;
-		writel(reg, dp->reg_base + phy_pd_addr);
+		analogix_dp_set_aux_ch_power_down(dp, CH2_PD, enable);
 		break;
 	case CH3_BLOCK:
-		mask = CH3_PD;
-		reg = readl(dp->reg_base + phy_pd_addr);
-
-		if (enable)
-			reg |= mask;
-		else
-			reg &= ~mask;
-		writel(reg, dp->reg_base + phy_pd_addr);
+		analogix_dp_set_aux_ch_power_down(dp, CH3_PD, enable);
 		break;
 	case ANALOG_TOTAL:
 		/*

-- 
2.43.0

