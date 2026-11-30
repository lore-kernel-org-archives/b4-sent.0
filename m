From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Mon, 30 Nov 2026 22:10:06 +0000
Subject: [PATCH v2] phy: rockchip: samsung-hdptx: Power down the lanes on
 phy_power_off()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-hdptx-lanes-pwroff-v2-1-fee377304ef6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Nyw6CMBBFf4XM2jG0ChpX/odh0ccUxgBtWkQM4
 d8F3Ls8ybnnzpAoMiW4ZTNEGjmx71eQhwxMo/qakO3KIHNZCiFybGwYJmxVTwnDO3rnsLDWlHR
 ySmsJ6zBEcjzt0Uf14/TSTzLDVtqMhtPg42d/HcXm/T0YBQo00l0LfaG8VOd73Sluj8Z3UC3L8
 gVn4a9ixgAAAA==
X-Change-ID: 20261110-hdptx-lanes-pwroff-5ddc6e3fabb2
To: Vinod Koul <vkoul@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Cristian Ciocaltea <cristian.ciocaltea@collabora.com>
Cc: Damon Ding <damon.ding@rock-chips.com>, linux-phy@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796076607; l=2576;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=Xhg05OARGgha7fJKcNt8qWPIaLG/FBx85kBz8bSMms4=;
 b=BPOlIsey2zcApXWyh1naldKOgkctA5taEXdOT3sGrNEC29t+ms3WTMeeNslrur8JYay1zkTaD
 Ao7T2daoTr8DXrsFDKzRXpRDAZ9wlIZljrX/3FnfE2K3eWJdKeEHiMG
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
running for the clock consumers. DP mode is unchanged.

Fixes: c4b09c562086 ("phy: phy-rockchip-samsung-hdptx: Add clock provider support")
Reviewed-by: Damon Ding <damon.ding@rock-chips.com>
Reviewed-by: Heiko Stuebner <heiko@sntech.de>
Reviewed-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Tested on an Orange Pi 5 (RK3588S): 102 HDMI off/on transitions over a
range of TMDS modes, picture back every time, lanes off (LNTOP_REG0207
= 0) while off; three suspend-to-idle cycles resumed normally.

Developed with Claude (Anthropic) as a coding assistant; I reviewed and
tested it.
---
Changes in v2:
- Shorter commit message (Damon); no code change
- Collected Reviewed-by tags
- Link to v1: https://patch.msgid.link/20261110-hdptx-lanes-pwroff-v1-1-c2f85b7e06a4@gmail.com
---
 drivers/phy/rockchip/phy-rockchip-samsung-hdptx.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/drivers/phy/rockchip/phy-rockchip-samsung-hdptx.c b/drivers/phy/rockchip/phy-rockchip-samsung-hdptx.c
index 6879eecc5a9f..751bb503dcfe 100644
--- a/drivers/phy/rockchip/phy-rockchip-samsung-hdptx.c
+++ b/drivers/phy/rockchip/phy-rockchip-samsung-hdptx.c
@@ -1768,10 +1768,25 @@ static int rk_hdptx_phy_power_on(struct phy *phy)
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
+	if (phy_get_mode(phy) != PHY_MODE_DP)
+		rk_hdptx_lane_disable(hdptx);
+
 	return rk_hdptx_phy_consumer_put(hdptx, false);
 }
 

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261110-hdptx-lanes-pwroff-5ddc6e3fabb2

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

