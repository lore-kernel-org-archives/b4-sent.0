From: Petr Hodina <petr.hodina@protonmail.com>
Date: Thu, 31 Dec 2026 19:20:35 +0100
Subject: [PATCH] arm64: dts: rockchip: Enable USB peripheral mode on
 PinePhone Pro
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-pinephonepro-uboot-v1-1-7cee52710e32@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqEMAyF4atI1ga0tIpzlcFFq1HjoimtiiDe3
 TqzefAt3n9BosiU4FNcEOngxOIz6rKAYbF+JuQxG1Slmlopg05jYE9hkTxRcHciG9pm6rTWnTW
 tgfwNkSY+f91v/3fa3UrD9sbgvh+5zuKweQAAAA==
X-Change-ID: 20261225-b4-pinephonepro-uboot-a6f94449a575
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, Rudraksha Gupta <guptarud@gmail.com>, 
 Quentin Schulz <quentin.schulz@cherry.de>, Ondrej Jirman <megi@xff.cz>, 
 David Heidelberg <david@ixit.cz>, Petr Hodina <petr.hodina@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798741243; l=2124;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=+X80ODpdqd5XlVfb3ZZccWzcL9dwRLUkvh60WNDWpa0=;
 b=JaJctyMEYHZMsKm3y+cs9DCXl9s8W+oc7p51YTCD7Pv+90E/irJAf8A7ev8Sjswo4pxgk2iQj
 DYxaIoXI1gPD0j+A8vKdcKBzP3R0OQu3N6hyd91XzXyjZ63ymw/DVt/
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Ondrej Jirman <megi@xff.cz>

Enable the USB 2.0 PHY and the dwc3 controller behind the USB-C port.
Set the controller to peripheral mode so that the port can be used
as a USB gadget (e.g. DFU or mass storage from the u-boot bootloader).

Signed-off-by: Ondrej Jirman <megi@xff.cz>
Tested-by: Petr Hodina <petr.hodina@protonmail.com>
Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
Quentin Schulz asked for this change to go Linux first based on the U-Boot
patch series:
https://lore.kernel.org/u-boot/20261011-b4-pinephone-pro-defconfig-v2-0-6b7be35fbee7@protonmail.com/

The PinePhone Pro device tree leaves the USB 2.0 PHY and the dwc3
controller behind the USB-C port disabled. Therefore the port cannot be used as
a USB gadget for example for DFU or mass storage from U-Boot.

Enable both and set the controller to peripheral mode. The controller is
given only the USB 2.0 PHY and is limited to high-speed, so SuperSpeed is
not enabled.
---
 .../arm64/boot/dts/rockchip/rk3399-pinephone-pro.dts | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3399-pinephone-pro.dts b/arch/arm64/boot/dts/rockchip/rk3399-pinephone-pro.dts
index 1a36d54ddfa2..071515d0c505 100644
--- a/arch/arm64/boot/dts/rockchip/rk3399-pinephone-pro.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3399-pinephone-pro.dts
@@ -810,6 +810,14 @@ &tsadc {
 	status = "okay";
 };
 
+&u2phy0 {
+	status = "okay";
+};
+
+&u2phy0_otg {
+	status = "okay";
+};
+
 &uart0 {
 	pinctrl-names = "default";
 	pinctrl-0 = <&uart0_xfer &uart0_cts &uart0_rts>;
@@ -835,6 +843,18 @@ &uart2 {
 	status = "okay";
 };
 
+&usbdrd3_0 {
+	status = "okay";
+};
+
+&usbdrd_dwc3_0 {
+	dr_mode = "peripheral";
+	maximum-speed = "high-speed";
+	phys = <&u2phy0_otg>;
+	phy-names = "usb2-phy";
+	status = "okay";
+};
+
 &vopb {
 	status = "okay";
 	assigned-clocks = <&cru DCLK_VOP0_DIV>, <&cru DCLK_VOP0>,

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20261225-b4-pinephonepro-uboot-a6f94449a575

Best regards,
--  
Petr Hodina <petr.hodina@protonmail.com>

