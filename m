From: Dawid Czaja <czaja52@gmail.com>
Date: Thu, 24 Dec 2026 02:58:17 +0100
Subject: [PATCH net v3 1/2] net: phy: air_en8811h: gate CKO in .prepare and
 .unprepare
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-en8811h-cko-v3-1-59f82241dd1b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798077508; l=5343;
 i=czaja52@gmail.com; s=20261206; h=from:subject:message-id;
 bh=5sJ43xXZj516WlLyzyOrBT3Boy3+1WJuHHWOZOqh86A=;
 b=kXzFJgWgNnF5vCAN+++w+OEYmB9AvKD0upABynzwCP4kkOj/OBEk+MNpT1fxFDbES4XBCUgVG
 1Ub4zA/HURpArOPJvKlccernxAQ27EkfdNIBZE917KII+X3tDgcMik1
X-Developer-Key: i=czaja52@gmail.com; a=ed25519;
 pk=qSPf+kCeNzGA4u2826SQnm52MisXwixIIYOVeW2J54w=
X-Endpoint-Received: by B4 Relay for czaja52@gmail.com/20261206 with auth_id=1763
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CKO gate of the EN8811H and the AN8811HB is reached over MDIO:
air_phy_buckpbus_reg_modify() and air_phy_buckpbus_reg_read() select a
page and take the MDIO bus mutex. The clock framework calls .enable,
.disable and .is_enabled with enable_lock held, a spinlock taken with
interrupts disabled, and clk-provider.h documents that these callbacks
must not sleep. clk_disable_unused() calls .is_enabled and .disable
under the same lock.

Implement the gate as .prepare, .unprepare and .is_prepared instead.
These run under prepare_lock, a mutex, and are allowed to sleep.
Consumers have to prepare a clock before they enable it, so
clk_prepare_enable() keeps turning CKO on and clk_disable_unprepare()
keeps turning it off.

The change was prepared with the help of an AI assistant (Claude,
Anthropic).

Fixes: ba5560e53dac ("net: phy: air_en8811h: Add clk provider for CKO pin")
Fixes: 0a55766b7711 ("net: phy: air_en8811h: Add clk provider for an8811hb")
Signed-off-by: Dawid Czaja <czaja52@gmail.com>
---
 drivers/net/phy/air_en8811h.c | 32 ++++++++++++++++----------------
 1 file changed, 16 insertions(+), 16 deletions(-)

diff --git a/drivers/net/phy/air_en8811h.c b/drivers/net/phy/air_en8811h.c
index 81aa9df08de..8e856bed88d 100644
--- a/drivers/net/phy/air_en8811h.c
+++ b/drivers/net/phy/air_en8811h.c
@@ -890,7 +890,7 @@ static unsigned long an8811hb_clk_recalc_rate(struct clk_hw *hw,
 	return (pbus_value & AN8811HB_HWTRAP2_CKO) ? 50000000 : 25000000;
 }
 
-static int an8811hb_clk_enable(struct clk_hw *hw)
+static int an8811hb_clk_prepare(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct phy_device *phydev = priv->phydev;
@@ -900,7 +900,7 @@ static int an8811hb_clk_enable(struct clk_hw *hw)
 					   AN8811HB_CLK_DRV_CKO_MASK);
 }
 
-static void an8811hb_clk_disable(struct clk_hw *hw)
+static void an8811hb_clk_unprepare(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct phy_device *phydev = priv->phydev;
@@ -909,7 +909,7 @@ static void an8811hb_clk_disable(struct clk_hw *hw)
 				    AN8811HB_CLK_DRV_CKO_MASK, 0);
 }
 
-static int an8811hb_clk_is_enabled(struct clk_hw *hw)
+static int an8811hb_clk_is_prepared(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct phy_device *phydev = priv->phydev;
@@ -927,7 +927,7 @@ static int an8811hb_clk_save_context(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 
-	priv->cko_is_enabled = an8811hb_clk_is_enabled(hw);
+	priv->cko_is_enabled = an8811hb_clk_is_prepared(hw);
 
 	return 0;
 }
@@ -937,14 +937,14 @@ static void an8811hb_clk_restore_context(struct clk_hw *hw)
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 
 	if (!priv->cko_is_enabled)
-		an8811hb_clk_disable(hw);
+		an8811hb_clk_unprepare(hw);
 }
 
 static const struct clk_ops an8811hb_clk_ops = {
 	.recalc_rate		= an8811hb_clk_recalc_rate,
-	.enable			= an8811hb_clk_enable,
-	.disable		= an8811hb_clk_disable,
-	.is_enabled		= an8811hb_clk_is_enabled,
+	.prepare		= an8811hb_clk_prepare,
+	.unprepare		= an8811hb_clk_unprepare,
+	.is_prepared		= an8811hb_clk_is_prepared,
 	.save_context		= an8811hb_clk_save_context,
 	.restore_context	= an8811hb_clk_restore_context,
 };
@@ -989,7 +989,7 @@ static unsigned long en8811h_clk_recalc_rate(struct clk_hw *hw,
 	return (pbus_value & EN8811H_HWTRAP1_CKO) ? 50000000 : 25000000;
 }
 
-static int en8811h_clk_enable(struct clk_hw *hw)
+static int en8811h_clk_prepare(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct phy_device *phydev = priv->phydev;
@@ -999,7 +999,7 @@ static int en8811h_clk_enable(struct clk_hw *hw)
 					   EN8811H_CLK_CGM_CKO);
 }
 
-static void en8811h_clk_disable(struct clk_hw *hw)
+static void en8811h_clk_unprepare(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct phy_device *phydev = priv->phydev;
@@ -1008,7 +1008,7 @@ static void en8811h_clk_disable(struct clk_hw *hw)
 				    EN8811H_CLK_CGM_CKO, 0);
 }
 
-static int en8811h_clk_is_enabled(struct clk_hw *hw)
+static int en8811h_clk_is_prepared(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 	struct phy_device *phydev = priv->phydev;
@@ -1026,7 +1026,7 @@ static int en8811h_clk_save_context(struct clk_hw *hw)
 {
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 
-	priv->cko_is_enabled = en8811h_clk_is_enabled(hw);
+	priv->cko_is_enabled = en8811h_clk_is_prepared(hw);
 
 	return 0;
 }
@@ -1036,14 +1036,14 @@ static void en8811h_clk_restore_context(struct clk_hw *hw)
 	struct en8811h_priv *priv = clk_hw_to_en8811h_priv(hw);
 
 	if (!priv->cko_is_enabled)
-		en8811h_clk_disable(hw);
+		en8811h_clk_unprepare(hw);
 }
 
 static const struct clk_ops en8811h_clk_ops = {
 	.recalc_rate		= en8811h_clk_recalc_rate,
-	.enable			= en8811h_clk_enable,
-	.disable		= en8811h_clk_disable,
-	.is_enabled		= en8811h_clk_is_enabled,
+	.prepare		= en8811h_clk_prepare,
+	.unprepare		= en8811h_clk_unprepare,
+	.is_prepared		= en8811h_clk_is_prepared,
 	.save_context		= en8811h_clk_save_context,
 	.restore_context	= en8811h_clk_restore_context,
 };

-- 
Git-157)

