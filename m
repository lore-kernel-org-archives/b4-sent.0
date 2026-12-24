From: Dawid Czaja <czaja52@gmail.com>
Date: Thu, 24 Dec 2026 02:58:18 +0100
Subject: [PATCH net v3 2/2] net: phy: air_en8811h: keep CKO state per PHY
 across MCU restart
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-en8811h-cko-v3-2-59f82241dd1b@gmail.com>
References: <20261224-en8811h-cko-v3-0-59f82241dd1b@gmail.com>
In-Reply-To: <20261224-en8811h-cko-v3-0-59f82241dd1b@gmail.com>
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Lucien Jheng <lucienzx159@gmail.com>, 
 =?utf-8?q?Bj=C3=B8rn_Mork?= <bjorn@mork.no>, 
 Lucien Jheng <lucienx123@gmail.com>, Dawid Czaja <czaja52@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798077508; l=11789;
 i=czaja52@gmail.com; s=20261206; h=from:subject:message-id;
 bh=jSJ8uqwg8Ea8SwMhqMMmWkx/aTsz3FpyN4hHxO0RXzI=;
 b=yQ00eTWt6js2hjbc9EegNlaRRwt8OkonmI6rAfhI60V2MxfOFZJYDun7VJqHa91BgxVLioYeW
 DDgkqizTmUzC5proJr4viFpGIXKUk/HyiQKp+xMlFqrE2UtJGhxBywK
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
gated it. Handle that inside the driver instead: record the state the
clock framework asked for in the .prepare and .unprepare ops, start
from the state the hardware reports after the firmware load when the
clock is registered, and gate CKO again in .config_init() if it should
be off. A per-PHY mutex serialises the ops with that check, so a
clk_prepare() that runs while the port is brought up is not lost.
Errors from reading or gating CKO on these paths are returned. Drop
the save_context and restore_context ops and the custom suspend and
resume callbacks.

The root cause analysis, the change and this changelog were prepared
with the help of an AI assistant (Claude, Anthropic).

Fixes: 6b9c9def95cb ("net: phy: air_en8811h: Introduce resume/suspend and clk_restore_context to ensure correct CKO settings after network interface reinitialization.")
Fixes: 0a55766b7711 ("net: phy: air_en8811h: Add clk provider for an8811hb")
Signed-off-by: Dawid Czaja <czaja52@gmail.com>
---
 drivers/net/phy/air_en8811h.c | 166 ++++++++++++++++++++++++------------------
 1 file changed, 94 insertions(+), 72 deletions(-)

diff --git a/drivers/net/phy/air_en8811h.c b/drivers/net/phy/air_en8811h.c
index 8e856bed88d..28a368fdef4 100644
--- a/drivers/net/phy/air_en8811h.c
+++ b/drivers/net/phy/air_en8811h.c
@@ -12,11 +12,11 @@
  * Copyright (C) 2023, 2026 Airoha Technology Corp.
  */
 
-#include <linux/clk.h>
 #include <linux/clk-provider.h>
 #include <linux/phy.h>
 #include <linux/phy/phy-common-props.h>
 #include <linux/firmware.h>
+#include <linux/mutex.h>
 #include <linux/bitfield.h>
 #include <linux/property.h>
 #include <linux/wordpart.h>
@@ -212,7 +212,9 @@ struct en8811h_priv {
 	struct led		led[EN8811H_LED_COUNT];
 	struct clk_hw		hw;
 	struct phy_device	*phydev;
-	unsigned int		cko_is_enabled;
+	/* Serialises CKO gating with cko_is_enabled */
+	struct mutex		cko_lock;
+	bool			cko_is_enabled;
 	struct mdio_device	*pbusdev;
 	bool			is_an8811hbcn;
 };
@@ -890,23 +892,35 @@ static unsigned long an8811hb_clk_recalc_rate(struct clk_hw *hw,
 	return (pbus_value & AN8811HB_HWTRAP2_CKO) ? 50000000 : 25000000;
 }
 
+static int an8811hb_cko_set(struct phy_device *phydev, bool on)
+{
+	return air_phy_buckpbus_reg_modify(phydev, AN8811HB_CLK_DRV,
+					   AN8811HB_CLK_DRV_CKO_MASK,
+					   on ? AN8811HB_CLK_DRV_CKO_MASK : 0);
+}
+
 static int an8811hb_clk_prepare(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-	struct phy_device *phydev = priv->phydev;
+	int ret;
 
-	return air_phy_buckpbus_reg_modify(phydev, AN8811HB_CLK_DRV,
-					   AN8811HB_CLK_DRV_CKO_MASK,
-					   AN8811HB_CLK_DRV_CKO_MASK);
+	mutex_lock(&priv->cko_lock);
+	ret = an8811hb_cko_set(priv->phydev, true);
+	if (!ret)
+		priv->cko_is_enabled = true;
+	mutex_unlock(&priv->cko_lock);
+
+	return ret;
 }
 
 static void an8811hb_clk_unprepare(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-	struct phy_device *phydev = priv->phydev;
 
-	air_phy_buckpbus_reg_modify(phydev, AN8811HB_CLK_DRV,
-				    AN8811HB_CLK_DRV_CKO_MASK, 0);
+	mutex_lock(&priv->cko_lock);
+	priv->cko_is_enabled = false;
+	an8811hb_cko_set(priv->phydev, false);
+	mutex_unlock(&priv->cko_lock);
 }
 
 static int an8811hb_clk_is_prepared(struct clk_hw *hw)
@@ -923,34 +937,16 @@ static int an8811hb_clk_is_prepared(struct clk_hw *hw)
 	return (pbus_value & AN8811HB_CLK_DRV_CKO_MASK);
 }
 
-static int an8811hb_clk_save_context(struct clk_hw *hw)
-{
-	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-
-	priv->cko_is_enabled = an8811hb_clk_is_prepared(hw);
-
-	return 0;
-}
-
-static void an8811hb_clk_restore_context(struct clk_hw *hw)
-{
-	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-
-	if (!priv->cko_is_enabled)
-		an8811hb_clk_unprepare(hw);
-}
-
 static const struct clk_ops an8811hb_clk_ops = {
 	.recalc_rate		= an8811hb_clk_recalc_rate,
 	.prepare		= an8811hb_clk_prepare,
 	.unprepare		= an8811hb_clk_unprepare,
 	.is_prepared		= an8811hb_clk_is_prepared,
-	.save_context		= an8811hb_clk_save_context,
-	.restore_context	= an8811hb_clk_restore_context,
 };
 
 static int an8811hb_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 {
+	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct clk_init_data init = {};
 	int ret;
 
@@ -967,6 +963,14 @@ static int an8811hb_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 	init.num_parents = 0;
 	hw->init = &init;
 
+	/* The firmware load in .probe() has started the MCU, which turns
+	 * CKO on. Start from the state the hardware reports after that.
+	 */
+	ret = an8811hb_clk_is_prepared(hw);
+	if (ret < 0)
+		return ret;
+	priv->cko_is_enabled = ret != 0;
+
 	ret = devm_clk_hw_register(dev, hw);
 	if (ret)
 		return ret;
@@ -989,23 +993,35 @@ static unsigned long en8811h_clk_recalc_rate(struct clk_hw *hw,
 	return (pbus_value & EN8811H_HWTRAP1_CKO) ? 50000000 : 25000000;
 }
 
+static int en8811h_cko_set(struct phy_device *phydev, bool on)
+{
+	return air_phy_buckpbus_reg_modify(phydev, EN8811H_CLK_CGM,
+					   EN8811H_CLK_CGM_CKO,
+					   on ? EN8811H_CLK_CGM_CKO : 0);
+}
+
 static int en8811h_clk_prepare(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-	struct phy_device *phydev = priv->phydev;
+	int ret;
 
-	return air_phy_buckpbus_reg_modify(phydev, EN8811H_CLK_CGM,
-					   EN8811H_CLK_CGM_CKO,
-					   EN8811H_CLK_CGM_CKO);
+	mutex_lock(&priv->cko_lock);
+	ret = en8811h_cko_set(priv->phydev, true);
+	if (!ret)
+		priv->cko_is_enabled = true;
+	mutex_unlock(&priv->cko_lock);
+
+	return ret;
 }
 
 static void en8811h_clk_unprepare(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-	struct phy_device *phydev = priv->phydev;
 
-	air_phy_buckpbus_reg_modify(phydev, EN8811H_CLK_CGM,
-				    EN8811H_CLK_CGM_CKO, 0);
+	mutex_lock(&priv->cko_lock);
+	priv->cko_is_enabled = false;
+	en8811h_cko_set(priv->phydev, false);
+	mutex_unlock(&priv->cko_lock);
 }
 
 static int en8811h_clk_is_prepared(struct clk_hw *hw)
@@ -1022,34 +1038,16 @@ static int en8811h_clk_is_prepared(struct clk_hw *hw)
 	return (pbus_value & EN8811H_CLK_CGM_CKO);
 }
 
-static int en8811h_clk_save_context(struct clk_hw *hw)
-{
-	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-
-	priv->cko_is_enabled = en8811h_clk_is_prepared(hw);
-
-	return 0;
-}
-
-static void en8811h_clk_restore_context(struct clk_hw *hw)
-{
-	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
-
-	if (!priv->cko_is_enabled)
-		en8811h_clk_unprepare(hw);
-}
-
 static const struct clk_ops en8811h_clk_ops = {
 	.recalc_rate		= en8811h_clk_recalc_rate,
 	.prepare		= en8811h_clk_prepare,
 	.unprepare		= en8811h_clk_unprepare,
 	.is_prepared		= en8811h_clk_is_prepared,
-	.save_context		= en8811h_clk_save_context,
-	.restore_context	= en8811h_clk_restore_context,
 };
 
 static int en8811h_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 {
+	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct clk_init_data init = {};
 	int ret;
 
@@ -1066,6 +1064,14 @@ static int en8811h_clk_provider_setup(struct device *dev, struct clk_hw *hw)
 	init.num_parents = 0;
 	hw->init = &init;
 
+	/* The firmware load in .probe() has started the MCU, which turns
+	 * CKO on. Start from the state the hardware reports after that.
+	 */
+	ret = en8811h_clk_is_prepared(hw);
+	if (ret < 0)
+		return ret;
+	priv->cko_is_enabled = ret != 0;
+
 	ret = devm_clk_hw_register(dev, hw);
 	if (ret)
 		return ret;
@@ -1140,6 +1146,10 @@ static int an8811hb_probe(struct phy_device *phydev)
 		return -ENOMEM;
 	phydev->priv = priv;
 
+	ret = devm_mutex_init(&phydev->mdio.dev, &priv->cko_lock);
+	if (ret)
+		return ret;
+
 	/*
 	 * The AN8811HB PHY address is restricted to 8-15 (decimal),
 	 * depending on the board hardware strapping.
@@ -1208,6 +1218,10 @@ static int en8811h_probe(struct phy_device *phydev)
 		return -ENOMEM;
 	phydev->priv = priv;
 
+	ret = devm_mutex_init(&phydev->mdio.dev, &priv->cko_lock);
+	if (ret)
+		return ret;
+
 	ret = en8811h_load_firmware(phydev);
 	if (ret < 0)
 		return ret;
@@ -1314,6 +1328,17 @@ static int an8811hb_config_init(struct phy_device *phydev)
 		priv->mcu_needs_restart = true;
 	}
 
+	/* Restarting the MCU turns CKO back on. Gate it again if the clock
+	 * framework has unprepared it.
+	 */
+	if (IS_ENABLED(CONFIG_COMMON_CLK)) {
+		mutex_lock(&priv->cko_lock);
+		ret = priv->cko_is_enabled ? 0 : an8811hb_cko_set(phydev, false);
+		mutex_unlock(&priv->cko_lock);
+		if (ret < 0)
+			return ret;
+	}
+
 	ret = an8811hb_config_serdes_polarity(phydev);
 	if (ret < 0)
 		return ret;
@@ -1348,6 +1373,17 @@ static int en8811h_config_init(struct phy_device *phydev)
 		priv->mcu_needs_restart = true;
 	}
 
+	/* Restarting the MCU turns CKO back on. Gate it again if the clock
+	 * framework has unprepared it.
+	 */
+	if (IS_ENABLED(CONFIG_COMMON_CLK)) {
+		mutex_lock(&priv->cko_lock);
+		ret = priv->cko_is_enabled ? 0 : en8811h_cko_set(phydev, false);
+		mutex_unlock(&priv->cko_lock);
+		if (ret < 0)
+			return ret;
+	}
+
 	/* Select mode 1, the only mode supported.
 	 * Configures the SerDes for 2500Base-X with rate adaptation
 	 */
@@ -1547,20 +1583,6 @@ static irqreturn_t en8811h_handle_interrupt(struct phy_device *phydev)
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
@@ -1581,8 +1603,8 @@ static struct phy_driver en8811h_driver[] = {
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
@@ -1603,8 +1625,8 @@ static struct phy_driver en8811h_driver[] = {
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

-- 
Git-157)

