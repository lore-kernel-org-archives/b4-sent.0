From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Fri, 04 Dec 2026 07:20:47 +0000
Subject: [PATCH v3] phy: rockchip: samsung-hdptx: Power down the lanes on
 phy_power_off()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-hdptx-lanes-pwroff-v3-1-541ddf143bb3@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NTQ6CMBgFr0K6toa2UIwr72Fc9Ocr1CAlLVYM4
 e62uGFhXE7y3syCAngLAZ2LBXmINlg3JGCHAqlODC1gqxMjWlJOCClxp8dpxr0YIODx5Z0xuNZ
 acWBGSElROo4ejJ036fX25fCUd1BTNuVFZ8Pk/HurRpJ3fwORYIIVNadaNlByUV3ah7D9UbkHy
 oFIdwr2W0GTwgCwpmFlBYbvFeu6fgAIqCKdCQEAAA==
X-Change-ID: 20261110-hdptx-lanes-pwroff-5ddc6e3fabb2
To: Vinod Koul <vkoul@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Cristian Ciocaltea <cristian.ciocaltea@collabora.com>
Cc: Damon Ding <damon.ding@rock-chips.com>, 
 Sebastian Reichel <sebastian.reichel@collabora.com>, 
 linux-phy@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796368847; l=3065;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=aITniBwEgcW5PcGEfehFK8+qmJwp9S8x2P1tWe+Tkcc=;
 b=YL6a00WgfrOoybqpYKuAQfmnZhTdli/B6dUdjcY6+8knT6dZYnnswZ4lWWneR9TLi4BEM20kX
 5YiZFAxtH3BBru92SO7bYIsA5GPKa3TJOgQLwVeK0LGXm6Zb5jUYBlq
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since the PHY became a clock provider, rk_hdptx_phy_power_off() only
drops the usage count, which the consumers of the PHY PLL clock hold
too. On RK3588 the VOP holds it while runtime active, so with another
output in use the HDMI lanes keep driving the link after HDMI is
switched off.

Disable the lanes directly in rk_hdptx_phy_power_off() and keep the PLL
running for the clock consumers.

Fixes: c4b09c562086 ("phy: phy-rockchip-samsung-hdptx: Add clock provider support")
Reviewed-by: Damon Ding <damon.ding@rock-chips.com>
Reviewed-by: Heiko Stuebner <heiko@sntech.de>
Reviewed-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Tested on an Orange Pi 5 (RK3588S), HDMI only, with KASAN: 20 HDMI
off/on transitions and 6 mode sets from 1600x900 to 3840x2160@120,
picture back every time; two s2idle and two deep suspend cycles resumed
with a mode set after each.

DP mode (eDP on RK3588) is not tested: the Orange Pi 5 has no eDP
output and I have no eDP panel. For DP mode the change is reasoned from
the code: the next link training re-enables the lanes (set_lanes) and
deasserts the lane reset (set_voltages) through phy_configure().

Developed with Claude (Anthropic) as a coding assistant; I reviewed and
tested it.
---
Changes in v3:
- Always disable the lanes in power_off, drop the DP check (Sebastian)
- Kept the Reviewed-by tags, this is the only code change
- Link to v2: https://patch.msgid.link/20261130-hdptx-lanes-pwroff-v2-1-fee377304ef6@gmail.com

Changes in v2:
- Shorter commit message (Damon); no code change
- Collected Reviewed-by tags
- Link to v1: https://patch.msgid.link/20261110-hdptx-lanes-pwroff-v1-1-c2f85b7e06a4@gmail.com
---
 drivers/phy/rockchip/phy-rockchip-samsung-hdptx.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/drivers/phy/rockchip/phy-rockchip-samsung-hdptx.c b/drivers/phy/rockchip/phy-rockchip-samsung-hdptx.c
index 6879eecc5a9f..14bef86635d8 100644
--- a/drivers/phy/rockchip/phy-rockchip-samsung-hdptx.c
+++ b/drivers/phy/rockchip/phy-rockchip-samsung-hdptx.c
@@ -1768,10 +1768,24 @@ static int rk_hdptx_phy_power_on(struct phy *phy)
 	return ret;
 }
 
+static void rk_hdptx_lane_disable(struct rk_hdptx_phy *hdptx)
+{
+	regmap_update_bits(hdptx->regmap, LNTOP_REG(0207), LANE_EN_MASK,
+			   FIELD_PREP(LANE_EN_MASK, 0));
+	reset_control_assert(hdptx->rsts[RST_LANE].rstc);
+}
+
 static int rk_hdptx_phy_power_off(struct phy *phy)
 {
 	struct rk_hdptx_phy *hdptx = phy_get_drvdata(phy);
 
+	/*
+	 * The lanes are owned by the PHY consumer alone, hence shut them
+	 * down right away.  The PLL is shared with the clock consumers, so
+	 * leave its fate to the usage count.
+	 */
+	rk_hdptx_lane_disable(hdptx);
+
 	return rk_hdptx_phy_consumer_put(hdptx, false);
 }
 

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261110-hdptx-lanes-pwroff-5ddc6e3fabb2

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

