From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:30:44 +0400
Subject: [PATCH] usb: dwc3: meson-g12a: disable the OTG ID interrupt at
 unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d88-v1-1-8cdfa0ca7bf8@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBCF4VeRWWvSS1LlVcSCGowF0kEkjXdXL
 L/kPycCYyBkqLIIAU9iWpcElWfgp3YZUVCfDFpqq5QuBetN9M6JVhlbDEZKlA5SvQUc6Pqe6uY
 3H92Mfn/ncN8PsTpyFGsAAAA=
X-Change-ID: 20261129-s2p-d88-a1367f300e08
To: Thinh Nguyen <Thinh.Nguyen@synopsys.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Felipe Balbi <felipe.balbi@linux.intel.com>
Cc: linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937445; l=2009;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=dZQTfd0ENmE8zZuYo6NS8naSA85CDEX7IkTIpQamUZI=;
 b=iVjNK0Fc9wSyJSSyqo+HwybXquACvCP3hjYWI73e1x+L3FXXgqh2AYWhC3aLS2RARMI+oodZ9
 v5pI8xA5by5DDPk4ykitx+Mjlczh7J0ecPeEz09a3iHykqQtIcJn/Ii
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OTG ID interrupt is requested with devm and is only freed after
dwc3_meson_g12a_remove() returns, but remove() already powers off and
exits the PHYs and disables the glue clocks. An ID pin change in that
window runs dwc3_meson_g12a_irq_thread(), which switches the PHY mode
on PHYs that were exited and writes the glue registers with the clocks
off.

Keep the interrupt number and disable the interrupt at the start of
remove().

Fixes: f90db10779ad ("usb: dwc3: meson-g12a: Add support for IRQ based OTG switching")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/usb/dwc3/dwc3-meson-g12a.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/usb/dwc3/dwc3-meson-g12a.c b/drivers/usb/dwc3/dwc3-meson-g12a.c
index ca07e813fd64..e05923cb94d9 100644
--- a/drivers/usb/dwc3/dwc3-meson-g12a.c
+++ b/drivers/usb/dwc3/dwc3-meson-g12a.c
@@ -255,6 +255,7 @@ struct dwc3_meson_g12a {
 	struct phy		*phys[PHY_COUNT];
 	enum usb_dr_mode	otg_mode;
 	enum phy_mode		otg_phy_mode;
+	int			otg_irq;
 	unsigned int		usb2_ports;
 	unsigned int		usb3_ports;
 	struct regulator	*vbus;
@@ -596,6 +597,7 @@ static int dwc3_meson_g12a_otg_init(struct platform_device *pdev,
 						IRQF_ONESHOT, pdev->name, priv);
 		if (ret)
 			return ret;
+		priv->otg_irq = irq;
 	}
 
 	/* Setup OTG mode corresponding to the ID pin */
@@ -835,6 +837,9 @@ static void dwc3_meson_g12a_remove(struct platform_device *pdev)
 	struct device *dev = &pdev->dev;
 	int i;
 
+	if (priv->otg_irq)
+		disable_irq(priv->otg_irq);
+
 	usb_role_switch_unregister(priv->role_switch);
 
 	put_device(priv->switch_desc.udc);

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d88-a1367f300e08

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

