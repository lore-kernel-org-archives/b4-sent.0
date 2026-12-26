From: Igor Velkov <iav@iav.lv>
Date: Sat, 26 Dec 2026 23:07:04 +0000
Subject: [PATCH net v2] net: phy: realtek: restore the RTL8211F interrupt
 enable on resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-b4-rtl8211f-iner-v2-1-5b033956fadd@iav.lv>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNwQqDMBBEf0X23C3Z1Yr25H8UD8audUFiSUJok
 fx7g/ce3wzz5oAgXiXAvTrAS9KguyvAlwrmdXIvQX0WBjbcElONtkEft46JFlQnHhvL9sYiLJ2
 BMnt7WfRzKh/gJMJYwlVD3P33vEl0Vv+NiZCwqa2xvbTUT/OgU7puCcac8w8ML5WUsgAAAA==
X-Change-ID: 20261213-b4-rtl8211f-iner-4b2b52ee2e80
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>
Cc: Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, 
 Biju Das <biju.das.jz@bp.renesas.com>, Shenwei Wang <shenwei.wang@nxp.com>, 
 Florian Fainelli <f.fainelli@gmail.com>, 
 Karl Mehltretter <kmehltretter@gmail.com>, 
 Clark Wang <xiaoning.wang@nxp.com>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3499; i=iav@iav.lv;
 h=from:subject:message-id; bh=Z7DmjJHUDMjM5C3K5864ftj+4W9s6XPEdoN+bWvgKsg=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNkGHnMT+U+v1s10uuXrzirc2hWZuPBq1L5lC15Nq1Y7x
 Tf348k7HaUsDGJcDLJiiiwTDmncylhy9a+/h/kDmDmsTCBDGLg4BWAiScwMfyWslXm7n6lduWZl
 e/zvsaKvGfv+1df0rExJMty1T+vjTleGf0aXos9x3L3N1vhUsMe5TIY5I767q2aNzaSKvVo3jW6
 /YQQA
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

Hibernation on the HC4 needs a second fix as well: its GPIO interrupt
controller loses the setup of the PHY interrupt line [1]. With [1]
applied the link comes back after 3 of 3 hibernation cycles with this
patch and after 0 of 4 without it. With this patch but without [1] the
link was up 30 seconds after the resume in 1 of 3 cycles. s2idle and
deep pass, 2 of 2 each.

Link: https://lore.kernel.org/r/20261120-meson-gpio-hibernate-v1-1-462fdd55810a@iav.lv [1]
Fixes: f151c147b3af ("net: stmmac: Enable mac_managed_pm phylink config")
Cc: stable@vger.kernel.org # 6.18.x
Signed-off-by: Igor Velkov <iav@iav.lv>
---
Reposted as Jakub asked: the general fix, phy_init_hw() in
__phy_resume(), is still under discussion.

[1] is not merged yet.

RTL8211F-VD resumes through rtl821x_resume() with the same config_intr(),
so it likely loses INER the same way. I have no VD board to test; Karl,
Clark, if you want the same for VD, the write can move into
rtl821x_resume() like the RGMII delays.
---
Changes in v2:
- Correct the test results in the commit message: the runs also had the
  irqchip/meson-gpio patch [1] applied. Add the result without it.
- Rebase on net. No code change.
- Link to v1: https://lore.kernel.org/r/20261213-b4-rtl8211f-iner-v1-1-43b0b9e619ac@iav.lv
---
 drivers/net/phy/realtek/realtek_main.c | 9 +++------
 1 file changed, 3 insertions(+), 6 deletions(-)

diff --git a/drivers/net/phy/realtek/realtek_main.c b/drivers/net/phy/realtek/realtek_main.c
index 460184e1e6d5..37ca7714370f 100644
--- a/drivers/net/phy/realtek/realtek_main.c
+++ b/drivers/net/phy/realtek/realtek_main.c
@@ -1412,13 +1412,10 @@ static int rtl8211f_resume(struct phy_device *phydev)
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
base-commit: 5a448d46a7ccedc553b3fc549eca75f12437d0a7
change-id: 20261213-b4-rtl8211f-iner-4b2b52ee2e80

Best regards,
-- 
Igor Velkov <iav@iav.lv>

