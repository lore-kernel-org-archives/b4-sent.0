From: Dawid Czaja <czaja52@gmail.com>
Date: Sat, 19 Dec 2026 02:49:03 +0100
Subject: [PATCH net v2] net: phy: air_en8811h: keep CKO state per PHY
 across MCU restart
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-en8811h-cko-v2-1-0f43d974d4d8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/22NwQ6CMBBEf4Xs2RraKqAn/8NwoMsCq9KaFomG9
 N8teDVzmsnMmwUCeaYA52wBTzMHdjYZtcsAh8b2JLhNHlSuCqnyQpCtKikHgXcnEMvuqFppOq0
 hLZ6eOn5vtCtYmqD+heFlboTTyllrA4fJ+c/2Ocut/Bc/S5FkNJZtdcD8ZC792PBjj26EOsb4B
 exF/669AAAA
X-Change-ID: 20261206-en8811h-cko-cc7f52d1bf33
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Lucien Jheng <lucienzx159@gmail.com>, 
 =?utf-8?q?Bj=C3=B8rn_Mork?= <bjorn@mork.no>, 
 Dawid Czaja <czaja52@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797645031; l=10146;
 i=czaja52@gmail.com; s=20261206; h=from:subject:message-id;
 bh=cg7WV8Zm5uxB7Rbx2DKyNT5+YeJBf1MLlhJ/KUzc+ns=;
 b=e8hMpIs2vsGz0DgLkWc67tsRIguFe0MLSgaVchPAX0wU9kaD7hg6c5kxnBNvrfmkAHagbmOb3
 qGyNnCf4UbgD+0X/HgnZtpuSlnxonVBS20v/VwNdK8kq3jujuhsTXIo
X-Developer-Key: i=czaja52@gmail.com; a=ed25519;
 pk=qSPf+kCeNzGA4u2826SQnm52MisXwixIIYOVeW2J54w=
X-Endpoint-Received: by B4 Relay for czaja52@gmail.com/20261206 with auth_id=1763
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

en8811h_suspend() and en8811h_resume() call clk_save_context() and
clk_restore_context(). These walk every clock registered in the system,
not only the CKO of this PHY, and are meant for the late stages of
system suspend, not for every PHY suspend and resume.

phy_attach_direct() resumes the PHY unconditionally, so on the first
attach clk_restore_context() runs before any clk_save_context().
priv->cko_is_enabled is still 0 at that point and the restore_context
op gates CKO, on every EN8811H and AN8811HB in the system. On boards
where CKO of one PHY clocks another chip, that clock disappears as soon
as the first port is brought up. One example is the Zyxel EE3301-00,
where the bootloader keeps CKO of the PHY at address 0xd enabled.

The save and restore are there because the MCU restart in
.config_init() turns CKO back on, even when the clock framework has
disabled it. Handle that inside the driver instead: record the state
the clock framework asked for in the .enable and .disable ops, start
from the hardware state when the clock is registered, and gate CKO
again in .config_init() if it should be off. Drop the save_context and
restore_context ops and the custom suspend and resume callbacks.

The root cause analysis, the change and this changelog were prepared
with the help of an AI assistant (Claude, Anthropic).

Fixes: 6b9c9def95cb ("net: phy: air_en8811h: Introduce resume/suspend and clk_restore_context to ensure correct CKO settings after network interface reinitialization.")
Fixes: 0a55766b7711 ("net: phy: air_en8811h: Add clk provider for an8811hb")
Signed-off-by: Dawid Czaja <czaja52@gmail.com>
---
I reviewed the AI-assisted analysis and change and ran the tests
below on my unit.

Tested with this change backported to an
OpenWrt 6.18 kernel on a Zyxel EE3301-00 (Airoha AN7581, two EN8811H):
CKO of both PHYs stays enabled after the ports are attached and after
two link down/up cycles of each port. On this tree the change is
compile-tested (arm64, W=1). AN8811HB is compile-tested only.
---
Changes in v2:
- Drop the system-wide clk_save_context()/clk_restore_context() calls
  and the save_context/restore_context ops. Track the CKO state in the
  .enable/.disable ops and gate CKO again in .config_init() after the
  MCU restart, so the state cannot go stale (Sashiko review).
- New subject, since the patch now changes more than the first attach.
- Link to v1: https://patch.msgid.link/20261206-en8811h-cko-v1-1-1b3c7d84c09b@gmail.com
---
 drivers/net/phy/air_en8811h.c | 111 ++++++++++++++++++------------------------
 1 file changed, 48 insertions(+), 63 deletions(-)

diff --git a/drivers/net/phy/air_en8811h.c b/drivers/net/phy/air_en8811h.c
index 81aa9df08de..84d56124909 100644
--- a/drivers/net/phy/air_en8811h.c
+++ b/drivers/net/phy/air_en8811h.c
@@ -12,7 +12,6 @@
  * Copyright (C) 2023, 2026 Airoha Technology Corp.
  */
 
-#include <linux/clk.h>
 #include <linux/clk-provider.h>
 #include <linux/phy.h>
 #include <linux/phy/phy-common-props.h>
@@ -894,10 +893,17 @@ static int an8811hb_clk_enable(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct phy_device *phydev = priv->phydev;
+	int ret;
+
+	ret = air_phy_buckpbus_reg_modify(phydev, AN8811HB_CLK_DRV,
+					  AN8811HB_CLK_DRV_CKO_MASK,
+					  AN8811HB_CLK_DRV_CKO_MASK);
+	if (ret < 0)
+		return ret;
 
-	return air_phy_buckpbus_reg_modify(phydev, AN8811HB_CLK_DRV,
-					   AN8811HB_CLK_DRV_CKO_MASK,
-					   AN8811HB_CLK_DRV_CKO_MASK);
+	WRITE_ONCE(priv->cko_is_enabled, 1);
+
+	return 0;
 }
 
 static void an8811hb_clk_disable(struct clk_hw *hw)
@@ -905,6 +911,8 @@ static void an8811hb_clk_disable(struct clk_hw *hw)
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct phy_device *phydev = priv->phydev;
 
+	WRITE_ONCE(priv->cko_is_enabled, 0);
+
 	air_phy_buckpbus_reg_modify(phydev, AN8811HB_CLK_DRV,
 				    AN8811HB_CLK_DRV_CKO_MASK, 0);
 }
@@ -923,34 +931,16 @@ static int an8811hb_clk_is_enabled(struct clk_hw *hw)
 	return (pbus_value & AN8811HB_CLK_DRV_CKO_MASK);
 }
 
-static int an8811hb_clk_save_context(struct clk_hw *hw)
-{
-	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-
-	priv->cko_is_enabled = an8811hb_clk_is_enabled(hw);
-
-	return 0;
-}
-
-static void an8811hb_clk_restore_context(struct clk_hw *hw)
-{
-	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-
-	if (!priv->cko_is_enabled)
-		an8811hb_clk_disable(hw);
-}
-
 static const struct clk_ops an8811hb_clk_ops = {
 	.recalc_rate		= an8811hb_clk_recalc_rate,
 	.enable			= an8811hb_clk_enable,
 	.disable		= an8811hb_clk_disable,
 	.is_enabled		= an8811hb_clk_is_enabled,
-	.save_context		= an8811hb_clk_save_context,
-	.restore_context	= an8811hb_clk_restore_context,
 };
 
 static int an8811hb_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 {
+	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct clk_init_data init = {};
 	int ret;
 
@@ -967,6 +957,9 @@ static int an8811hb_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 	init.num_parents = 0;
 	hw->init = &init;
 
+	/* Start from the state the bootloader left CKO in. */
+	priv->cko_is_enabled = an8811hb_clk_is_enabled(hw) != 0;
+
 	ret = devm_clk_hw_register(dev, hw);
 	if (ret)
 		return ret;
@@ -993,10 +986,17 @@ static int en8811h_clk_enable(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct phy_device *phydev = priv->phydev;
+	int ret;
+
+	ret = air_phy_buckpbus_reg_modify(phydev, EN8811H_CLK_CGM,
+					  EN8811H_CLK_CGM_CKO,
+					  EN8811H_CLK_CGM_CKO);
+	if (ret < 0)
+		return ret;
+
+	WRITE_ONCE(priv->cko_is_enabled, 1);
 
-	return air_phy_buckpbus_reg_modify(phydev, EN8811H_CLK_CGM,
-					   EN8811H_CLK_CGM_CKO,
-					   EN8811H_CLK_CGM_CKO);
+	return 0;
 }
 
 static void en8811h_clk_disable(struct clk_hw *hw)
@@ -1004,6 +1004,8 @@ static void en8811h_clk_disable(struct clk_hw *hw)
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct phy_device *phydev = priv->phydev;
 
+	WRITE_ONCE(priv->cko_is_enabled, 0);
+
 	air_phy_buckpbus_reg_modify(phydev, EN8811H_CLK_CGM,
 				    EN8811H_CLK_CGM_CKO, 0);
 }
@@ -1022,34 +1024,16 @@ static int en8811h_clk_is_enabled(struct clk_hw *hw)
 	return (pbus_value & EN8811H_CLK_CGM_CKO);
 }
 
-static int en8811h_clk_save_context(struct clk_hw *hw)
-{
-	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-
-	priv->cko_is_enabled = en8811h_clk_is_enabled(hw);
-
-	return 0;
-}
-
-static void en8811h_clk_restore_context(struct clk_hw *hw)
-{
-	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-
-	if (!priv->cko_is_enabled)
-		en8811h_clk_disable(hw);
-}
-
 static const struct clk_ops en8811h_clk_ops = {
 	.recalc_rate		= en8811h_clk_recalc_rate,
 	.enable			= en8811h_clk_enable,
 	.disable		= en8811h_clk_disable,
 	.is_enabled		= en8811h_clk_is_enabled,
-	.save_context		= en8811h_clk_save_context,
-	.restore_context	= en8811h_clk_restore_context,
 };
 
 static int en8811h_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 {
+	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct clk_init_data init = {};
 	int ret;
 
@@ -1066,6 +1050,9 @@ static int en8811h_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 	init.num_parents = 0;
 	hw->init = &init;
 
+	/* Start from the state the bootloader left CKO in. */
+	priv->cko_is_enabled = en8811h_clk_is_enabled(hw) != 0;
+
 	ret = devm_clk_hw_register(dev, hw);
 	if (ret)
 		return ret;
@@ -1314,6 +1301,12 @@ static int an8811hb_config_init(struct phy_device *phydev)
 		priv->mcu_needs_restart = true;
 	}
 
+	/* Restarting the MCU turns CKO back on. Keep it off if the clock
+	 * framework has disabled it.
+	 */
+	if (IS_ENABLED(CONFIG_COMMON_CLK) && !READ_ONCE(priv->cko_is_enabled))
+		an8811hb_clk_disable(&priv->hw);
+
 	ret = an8811hb_config_serdes_polarity(phydev);
 	if (ret < 0)
 		return ret;
@@ -1348,6 +1341,12 @@ static int en8811h_config_init(struct phy_device *phydev)
 		priv->mcu_needs_restart = true;
 	}
 
+	/* Restarting the MCU turns CKO back on. Keep it off if the clock
+	 * framework has disabled it.
+	 */
+	if (IS_ENABLED(CONFIG_COMMON_CLK) && !READ_ONCE(priv->cko_is_enabled))
+		en8811h_clk_disable(&priv->hw);
+
 	/* Select mode 1, the only mode supported.
 	 * Configures the SerDes for 2500Base-X with rate adaptation
 	 */
@@ -1547,20 +1546,6 @@ static irqreturn_t en8811h_handle_interrupt(struct phy_device *phydev)
 	return IRQ_HANDLED;
 }
 
-static int en8811h_resume(struct phy_device *phydev)
-{
-	clk_restore_context();
-
-	return genphy_resume(phydev);
-}
-
-static int en8811h_suspend(struct phy_device *phydev)
-{
-	clk_save_context();
-
-	return genphy_suspend(phydev);
-}
-
 static void an8811hb_remove(struct phy_device *phydev)
 {
 	struct en8811h_priv *priv = phydev->priv;
@@ -1581,8 +1566,8 @@ static struct phy_driver en8811h_driver[] = {
 	.get_rate_matching	= en8811h_get_rate_matching,
 	.config_aneg		= en8811h_config_aneg,
 	.read_status		= en8811h_read_status,
-	.resume			= en8811h_resume,
-	.suspend		= en8811h_suspend,
+	.resume			= genphy_resume,
+	.suspend		= genphy_suspend,
 	.config_intr		= en8811h_clear_intr,
 	.handle_interrupt	= en8811h_handle_interrupt,
 	.led_hw_is_supported	= en8811h_led_hw_is_supported,
@@ -1603,8 +1588,8 @@ static struct phy_driver en8811h_driver[] = {
 	.get_rate_matching	= en8811h_get_rate_matching,
 	.config_aneg		= en8811h_config_aneg,
 	.read_status		= en8811h_read_status,
-	.resume			= en8811h_resume,
-	.suspend		= en8811h_suspend,
+	.resume			= genphy_resume,
+	.suspend		= genphy_suspend,
 	.config_intr		= en8811h_clear_intr,
 	.handle_interrupt	= en8811h_handle_interrupt,
 	.led_hw_is_supported	= en8811h_led_hw_is_supported,

---
base-commit: eb71efcafb3c9422025a4c79fcb55afabd859e15
change-id: 20261206-en8811h-cko-cc7f52d1bf33

Best regards,
--  
Dawid Czaja <czaja52@gmail.com>

