From: John-Michael Mulesa <jmulesa@gmail.com>
Date: Sun, 06 Dec 2026 15:14:52 -0500
Subject: [PATCH net-next v2 1/2] net: phy: realtek: rename the 0x001cc862
 PHY to RTL8251BE
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-rtl8251b-v2-1-754bb4264ad0@gmail.com>
References: <20261206-rtl8251b-v2-0-754bb4264ad0@gmail.com>
In-Reply-To: <20261206-rtl8251b-v2-0-754bb4264ad0@gmail.com>
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Daniel Golle <daniel@makrotopia.org>, 
 Markus Stockhausen <markus.stockhausen@gmx.de>, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, John-Michael Mulesa <jmulesa@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588135; l=2855;
 i=jmulesa@gmail.com; s=20261206; h=from:subject:message-id;
 bh=Gf1juX95l6AHzKg8YWW8+mJYJYRqGGzk59OC/GOBesU=;
 b=3Q5g0+hc6o+Ya6J6pKg/h4kJpGsxTXzse/UH/wwKxAsXwE0QHvYWITreUNqYI+mFi62H3xCiX
 3GREy4lBsiXBb012ZasBeQVwI9MxWnkVfAB4kmrug89EUA1rIbJw1BX
X-Developer-Key: i=jmulesa@gmail.com; a=ed25519;
 pk=hDIT5BRaH6tSc8yLh0uxKDfmJnrTP69RaxfO3tW+YME=
X-Endpoint-Received: by B4 Relay for jmulesa@gmail.com/20261206 with auth_id=1769
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 5befa3728b85 ("net: phy: realtek: add support for
RTL8126A-integrated 5Gbps PHY") added the stand-alone PHY with ID
0x001cc862 as the RTL8251B. Realtek's own PHY driver, as shipped in
their SDK, names this ID RTL8251BE and marks it as an engineering
sample. The mass production RTL8251B reports 0x001cc86a instead.

Rename the define, the Clause 45 match function and the driver to
RTL8251BE, so that the RTL8251B name is free for the production part.
The RTL8126A-integrated PHY reports the same ID and is still matched by
the internal NBASE-T driver.

Apart from the driver name, there is no functional change.

The code and this changelog were drafted with the help of an AI coding
assistant (Claude, claude-opus-5-5).

Suggested-by: Markus Stockhausen <markus.stockhausen@gmx.de>
Signed-off-by: John-Michael Mulesa <jmulesa@gmail.com>
---
 drivers/net/phy/realtek/realtek_main.c | 14 +++++++-------
 1 file changed, 7 insertions(+), 7 deletions(-)

diff --git a/drivers/net/phy/realtek/realtek_main.c b/drivers/net/phy/realtek/realtek_main.c
index a39ad1838..ece327d3c 100644
--- a/drivers/net/phy/realtek/realtek_main.c
+++ b/drivers/net/phy/realtek/realtek_main.c
@@ -264,7 +264,7 @@
 #define RTL_8221B				0x001cc840
 #define RTL_8221B_VB_CG				0x001cc849
 #define RTL_8221B_VM_CG				0x001cc84a
-#define RTL_8251B				0x001cc862
+#define RTL_8251BE				0x001cc862
 #define RTL_8261C				0x001cc890
 #define RTL_8261C_CG				0x001cc898
 #define RTL_8261CE_CG				0x001cc899
@@ -2907,7 +2907,7 @@ static int rtl_internal_nbaset_match_phy_device(struct phy_device *phydev,
 	switch (phydev->phy_id) {
 	case RTL_GENERIC_PHYID:
 	case RTL_8221B:
-	case RTL_8251B:
+	case RTL_8251BE:
 	case RTL_8261C:
 	case 0x001cc841:
 		break;
@@ -2918,10 +2918,10 @@ static int rtl_internal_nbaset_match_phy_device(struct phy_device *phydev,
 	return rtlgen_supports_2_5gbps(phydev) && !rtlgen_supports_mmd(phydev);
 }
 
-static int rtl8251b_c45_match_phy_device(struct phy_device *phydev,
-					 const struct phy_driver *phydrv)
+static int rtl8251be_c45_match_phy_device(struct phy_device *phydev,
+					  const struct phy_driver *phydrv)
 {
-	return rtlgen_is_c45_match(phydev, RTL_8251B, true);
+	return rtlgen_is_c45_match(phydev, RTL_8251BE, true);
 }
 
 static int rtlgen_resume(struct phy_device *phydev)
@@ -3399,8 +3399,8 @@ static struct phy_driver realtek_drvs[] = {
 		.led_hw_control_get = rtl822xb_led_hw_control_get,
 		.led_hw_control_set = rtl822xb_led_hw_control_set,
 	}, {
-		.match_phy_device = rtl8251b_c45_match_phy_device,
-		.name		= "RTL8251B 5Gbps PHY",
+		.match_phy_device = rtl8251be_c45_match_phy_device,
+		.name		= "RTL8251BE 5Gbps PHY",
 		.probe		= rtl822x_probe,
 		.get_features	= rtl822x_get_features,
 		.config_aneg	= rtl822x_config_aneg,

-- 
2.56.1

