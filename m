From: Bobek Brzeczyszczykiewicz <admin@roadbobek.com>
Date: Sat, 26 Dec 2026 00:55:28 +1100
Subject: [PATCH] phy: sun4i-usb: Check regulator_is_enabled() before
 skipping VBUS enable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-usb-sunxi-vbus-fix-pr-v1-1-7367da0c100b@roadbobek.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqAIBCF4avErBsog4KuEi3UxpoWFk5GIN09q
 +XH4/0JhAKTQF8kCHSy8OYz6rIAu2g/E/KUDapSba1Ui1EMSvQX42mioOML94Cm051rtHWTdZC
 /e6C8fN1h/C3RrGSPNwb3/QAj6D/XeQAAAA==
X-Change-ID: 20261226-usb-sunxi-vbus-fix-pr-b7a7f3acfdcf
To: Vinod Koul <vkoul@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, Hans de Goede <hansg@kernel.org>, 
 Kishon Vijay Abraham I <kishon@kernel.org>
Cc: linux-phy@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Bobek Brzeczyszczykiewicz <admin@roadbobek.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798206927; l=2354;
 i=admin@roadbobek.com; s=20261117; h=from:subject:message-id;
 bh=7eEXPGnmp7M4YWY5XViPxA/SsBEYj4tPL1yKcGKddcM=;
 b=tum5Y+ge9X3MkjT5HZTyBW28CBx78QfdLDttOCmSTW7JFDxt6PU805Gp+rDN1Zyz9kYNjKi96
 Vvv7HnJbyagBoKBdcc0k5C9I9Mc996pZ3wF34poGHeD1HSEAdNm2ZJU
X-Developer-Key: i=admin@roadbobek.com; a=ed25519;
 pk=TcWSTwITMylwCZLYbw80sv2LQx1zButqiT90TFVvhas=
X-Endpoint-Received: by B4 Relay for admin@roadbobek.com/20261117 with auth_id=1548
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a bootloader such as U-Boot (for example with
CONFIG_USB_MUSB_HOST=y and CONFIG_REGULATOR_AXP_DRIVEVBUS=y) enables
the PHY0 VBUS regulator and boots Linux without disabling it first,
the regulator is already active in hardware while its kernel use count
is still 0.

Because our own VBUS output is driving 5V onto the shared Micro-USB
VBUS pin, data->vbus_det reports VBUS as present. In
sun4i_usb_phy_power_on(), checking only data->vbus_det mistakes this
bootloader-enabled regulator for an external VBUS supply and skips
regulator_enable(phy->vbus), leaving the regulator's kernel use count
at 0 until regulator_late_cleanup() disables it and cuts VBUS power.

When data->vbus_det is set, check regulator_is_enabled(phy->vbus)
first: propagate any error, only skip enabling for external VBUS when
our own regulator is disabled, and otherwise fall through to
regulator_enable(phy->vbus) to adopt the bootloader-enabled regulator.

Tested on an Allwinner A33 Q8 tablet (Laser MID-786).

Fixes: d2332303efc0 ("phy-sun4i-usb: Add id and vbus detection support for the otg phy (phy0)")
Signed-off-by: Bobek Brzeczyszczykiewicz <admin@roadbobek.com>
---
 drivers/phy/allwinner/phy-sun4i-usb.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/drivers/phy/allwinner/phy-sun4i-usb.c b/drivers/phy/allwinner/phy-sun4i-usb.c
index f26eed0db17e..c974a45d7db1 100644
--- a/drivers/phy/allwinner/phy-sun4i-usb.c
+++ b/drivers/phy/allwinner/phy-sun4i-usb.c
@@ -470,8 +470,15 @@ static int sun4i_usb_phy_power_on(struct phy *_phy)
 	/* For phy0 only turn on Vbus if we don't have an ext. Vbus */
 	if (phy->index == 0 && sun4i_usb_phy0_have_vbus_det(data) &&
 				data->vbus_det) {
-		dev_warn(&_phy->dev, "External vbus detected, not enabling our own vbus\n");
-		return 0;
+		ret = regulator_is_enabled(phy->vbus);
+		if (ret < 0) {
+			dev_err(&_phy->dev, "Error checking VBUS regulator state: %d\n", ret);
+			return ret;
+		}
+		if (ret == 0) {
+			dev_warn(&_phy->dev, "External vbus detected, not enabling our own vbus\n");
+			return 0;
+		}
 	}
 
 	ret = regulator_enable(phy->vbus);

---
base-commit: 666539eecdf4db623f5e3c3e55cf9f2dfad24aa4
change-id: 20261226-usb-sunxi-vbus-fix-pr-b7a7f3acfdcf

Best regards,
--  
Bobek Brzeczyszczykiewicz <admin@roadbobek.com>

