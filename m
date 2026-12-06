From: John-Michael Mulesa <jmulesa@gmail.com>
Date: Sun, 06 Dec 2026 15:14:53 -0500
Subject: [PATCH net-next v2 2/2] net: phy: realtek: add support for the
 RTL8251B 5Gbps PHY
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-rtl8251b-v2-2-754bb4264ad0@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588135; l=3457;
 i=jmulesa@gmail.com; s=20261206; h=from:subject:message-id;
 bh=4cOZns5y+QBAurM2/H/kgulGX4MrSQixMVGXOiatVa0=;
 b=br7hqS3qhSrtbYXJLk5LtWkxcARltbwGDeDX6Ix76/C2g4D0ly4W5sLosqQaMMuVuk1Kq8q/I
 gOfBH0k1Kt/AC4goiiNAHpVmp39pHQj3QEqRwmWibMrmAj0x3Z6yi1K
X-Developer-Key: i=jmulesa@gmail.com; a=ed25519;
 pk=hDIT5BRaH6tSc8yLh0uxKDfmJnrTP69RaxfO3tW+YME=
X-Endpoint-Received: by B4 Relay for jmulesa@gmail.com/20261206 with auth_id=1769
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The mass production RTL8251B reports the PHY ID 0x001cc86a, unlike the
RTL8251BE engineering sample (0x001cc862) the driver already supports.

On the Sirivision SR-S5G3008, an RTL9303 switch with eight RTL8251B,
the switch's MDIO buses run Clause 45 only and Clause 22 accesses fail.
Without a matching driver the PHYs bind to the generic Clause 45 driver.
As devices-in-package bit 0 is set, phylib then falls back to Clause 22
autonegotiation, which fails and leaves the PHY in the error state.

Add a Clause 45 driver built from the helpers the RTL8224 driver already
uses: standard MMD 7 advertisement and link status, with the 1000BASE-T
registers and the resolved speed read through the vendor register
mirror in MMD 31. Clear devices-in-package bit 0 in probe, because
phy_restart_aneg() also falls back to Clause 22 when it is set, which
breaks "ethtool -r" and EEE changes.

The driver doesn't configure the host SerDes. On this board it comes up
in USXGMII mode, which doesn't change with the link speed.

Tested on the SR-S5G3008 with OpenWrt's 6.18 kernel. All eight PHYs bind
to the driver. On the connected port the link comes up and passes ping
traffic at 5, 2.5 and 1 Gbit/s, and "ethtool -r" and EEE changes work.

The code and this changelog were drafted with the help of an AI coding
assistant (Claude, claude-opus-5-5).

Signed-off-by: John-Michael Mulesa <jmulesa@gmail.com>
---
 drivers/net/phy/realtek/realtek_main.c | 27 +++++++++++++++++++++++++++
 1 file changed, 27 insertions(+)

diff --git a/drivers/net/phy/realtek/realtek_main.c b/drivers/net/phy/realtek/realtek_main.c
index ece327d3c..460184e1e 100644
--- a/drivers/net/phy/realtek/realtek_main.c
+++ b/drivers/net/phy/realtek/realtek_main.c
@@ -265,6 +265,7 @@
 #define RTL_8221B_VB_CG				0x001cc849
 #define RTL_8221B_VM_CG				0x001cc84a
 #define RTL_8251BE				0x001cc862
+#define RTL_8251B				0x001cc86a
 #define RTL_8261C				0x001cc890
 #define RTL_8261C_CG				0x001cc898
 #define RTL_8261CE_CG				0x001cc899
@@ -2924,6 +2925,23 @@ static int rtl8251be_c45_match_phy_device(struct phy_device *phydev,
 	return rtlgen_is_c45_match(phydev, RTL_8251BE, true);
 }
 
+static int rtl8251b_c45_match_phy_device(struct phy_device *phydev,
+					 const struct phy_driver *phydrv)
+{
+	return rtlgen_is_c45_match(phydev, RTL_8251B, true);
+}
+
+static int rtl8251b_c45_probe(struct phy_device *phydev)
+{
+	/* The PHY reports Clause 22 registers in devices-in-package, but the
+	 * MDIO bus may only support Clause 45. Clear the bit so that phylib
+	 * restarts autonegotiation through MMD 7.
+	 */
+	phydev->c45_ids.devices_in_package &= ~MDIO_DEVS_C22PRESENT;
+
+	return 0;
+}
+
 static int rtlgen_resume(struct phy_device *phydev)
 {
 	int ret = genphy_resume(phydev);
@@ -3409,6 +3427,15 @@ static struct phy_driver realtek_drvs[] = {
 		.resume		= rtlgen_resume,
 		.read_page	= rtl821x_read_page,
 		.write_page	= rtl821x_write_page,
+	}, {
+		.match_phy_device = rtl8251b_c45_match_phy_device,
+		.name		= "RTL8251B 5Gbps PHY",
+		.probe		= rtl8251b_c45_probe,
+		.get_features	= rtl822x_c45_get_features,
+		.config_aneg	= rtl822x_c45_config_aneg,
+		.read_status	= rtl822x_c45_read_status,
+		.suspend	= genphy_c45_pma_suspend,
+		.resume		= rtlgen_c45_resume,
 	}, {
 		.match_phy_device = rtl_internal_nbaset_match_phy_device,
 		.name		= "Realtek Internal NBASE-T PHY",

-- 
2.56.1

