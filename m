From: Igor Velkov <iav@iav.lv>
Date: Sun, 13 Dec 2026 22:25:26 +0000
Subject: [PATCH net] net: phy: realtek: restore the RTL8211F interrupt
 enable on resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-rtl8211f-iner-v1-1-43b0b9e619ac@iav.lv>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqDQAxG4atI1g2YqEW8inTh6K8NlKlkRATx7
 g4uv8V7JyW4IVFXnOTYLdk/ZsiroPE7xAVsUzZpqW9RqTjU7NuvVZGZLcK5DhoaBRRtSTlbHbM
 dz7KniI0+13UDXamgTGcAAAA=
X-Change-ID: 20261213-b4-rtl8211f-iner-4b2b52ee2e80
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>
Cc: Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Shenwei Wang <shenwei.wang@nxp.com>, 
 Florian Fainelli <f.fainelli@gmail.com>, 
 Karl Mehltretter <kmehltretter@gmail.com>, 
 Clark Wang <xiaoning.wang@nxp.com>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2737; i=iav@iav.lv;
 h=from:subject:message-id; bh=okDQhpouCbzQkpwNNZ5nMlSh6bBriHBjBQOGixpQIzQ=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNny0uGTX4qfUMtMfZQtliKSIKARWvppg9jUaZzCF8LTD
 2lNe+HcUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACaSnMHwhyPh8+7fmb/Z/b56
 R0yvSU1cyPugwDv0WmjaRPW48kzpEEaGfQ8iozzDfM7PSPSaqRvC9unPW/6tUmH8fTf9dklFJYZ
 zAgA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rtl8211f_resume() writes the saved interrupt enable back only when the
PHY may wake the system, to undo the PME-only setting of
rtl8211f_suspend(). A reset of the PHY during sleep clears the register
as well. With MAC-managed PM phylib does not program it again:
mdio_bus_phy_resume() returns before phy_init_hw(), and phy_start()
does not call config_intr(). stmmac does not call phy_init_hw() on
resume either. The link interrupt stays off, and phylib, which does not
poll a PHY with an interrupt, never sees the link come up.

On ODROID-HC4 (stmmac, RTL8211F with an interrupt line) this happens on
every resume from hibernation: INER read with SIOCGMIIREG is 0 after the
restore, and the interface stays without carrier.

Write the saved interrupt enable on every resume. As with the RGMII
delays in rtl821x_resume(), only this setting is restored here.

Kernels before 6.18 do not save the interrupt enable: priv->iner came
with commit b826bf795564 ("net: phy: realtek: fix RTL8211F wake-on-lan
support").

Tested on ODROID-HC4: the link comes back after 3 of 3 hibernation
cycles, 0 of 4 before. s2idle and deep pass, 2 of 2 each.

Fixes: f151c147b3af ("net: stmmac: Enable mac_managed_pm phylink config")
Cc: stable@vger.kernel.org # 6.18.x
Signed-off-by: Igor Velkov <iav@iav.lv>
---
RTL8211F-VD resumes through rtl821x_resume() with the same config_intr(),
so it likely loses INER the same way. I have no VD board to test; Karl,
Clark, if you want the same for VD, the write can move into
rtl821x_resume() like the RGMII delays.
---
 drivers/net/phy/realtek/realtek_main.c | 9 +++------
 1 file changed, 3 insertions(+), 6 deletions(-)

diff --git a/drivers/net/phy/realtek/realtek_main.c b/drivers/net/phy/realtek/realtek_main.c
index a39ad18382f2..b7863b682fcb 100644
--- a/drivers/net/phy/realtek/realtek_main.c
+++ b/drivers/net/phy/realtek/realtek_main.c
@@ -1411,13 +1411,10 @@ static int rtl8211f_resume(struct phy_device *phydev)
 	if (ret < 0)
 		return ret;
 
-	/* If the device was programmed for a PME event, restore the interrupt
-	 * enable so phylib can receive link state interrupts.
+	/* rtl8211f_suspend() may have left only the PME event enabled, and a
+	 * reset of the PHY during sleep clears the register.
 	 */
-	if (device_may_wakeup(&phydev->mdio.dev))
-		ret = phy_write_paged(phydev, 0xa42, RTL821x_INER, priv->iner);
-
-	return ret;
+	return phy_write_paged(phydev, 0xa42, RTL821x_INER, priv->iner);
 }
 
 static int rtl8211x_led_hw_is_supported(struct phy_device *phydev, u8 index,

---
base-commit: 3caa9b7e43fc622e8edefb207a69941472b46570
change-id: 20261213-b4-rtl8211f-iner-4b2b52ee2e80

Best regards,
-- 
Igor Velkov <iav@iav.lv>

