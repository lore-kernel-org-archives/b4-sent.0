From: Igor Velkov <iav@iav.lv>
Date: Mon, 07 Dec 2026 04:26:45 +0000
Subject: [PATCH] arm64: dts: rockchip: Describe the Ethernet PHY on ROCK64
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-b4-rock64-gmac-phy-v1-1-cabf0c1852e1@iav.lv>
X-B4-Tracking: v=1; b=H4sIAIQ1FmsC/x3MQQqAIBBA0avErBsoC62uEi3MxhwiDYUoorsnL
 d/i/wcSRaYEQ/FApJMTB59RlwUYp/1KyEs2iErIWlQK5xZjMJtscd21wcPdqPulsbYTUnYKcnh
 Esnz903F63w8WYFh1ZAAAAA==
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1957; i=iav@iav.lv;
 h=from:subject:message-id; bh=ijE5GBzmPuh5zvKuhO7xF+yK8D2ze6awflx4jD1BG2c=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNlipq3bwo24NvQfjd7qP9P/5tlfLc1HFpzfbqTz6tgfC
 Yk5wlNvdZSyMIhxMciKKbJMOKRxK2PJ1b/+HuYPYOawMoEMYeDiFICJpK9i+O/ksO2ZlO7/6KNm
 h1LF46/K/AuOad/owvE+Q1o/Ni19636Gf0o5O1WlXZUyOtzZVn2tkzzqqtJRukr5StXHFxrdQYu
 UOQA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ROCK64 GMAC node has no mdio subnode and no phy-handle, so stmmac
scans the whole MDIO bus. The RTL8211F answers at address 1 and at the
Realtek broadcast address 0, so two phy_devices are created for one
chip, and the netdev attaches to the one at address 0.

On system suspend mdio_bus_phy_suspend() leaves the attached PHY to the
MAC (mac_managed_pm) but suspends the unattached one, which writes
BMCR_PDOWN into the same chip. With s2idle and a MAC Wake-on-LAN magic
packet, none of 6 cycles woke on the packet; after an RTC alarm woke
the board, the link came up but passed no traffic.

Describe the PHY at address 1 and point phy-handle at it, so only one
phy_device is created. With that, 20 of 20 s2idle cycles woke on a
magic packet sent 15 s into sleep.

Fixes: 955bebde057e ("arm64: dts: rockchip: add rk3328-rock64 board")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 arch/arm64/boot/dts/rockchip/rk3328-rock64.dts | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3328-rock64.dts b/arch/arm64/boot/dts/rockchip/rk3328-rock64.dts
index 592fd8ca21df..7742d53dc1b5 100644
--- a/arch/arm64/boot/dts/rockchip/rk3328-rock64.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3328-rock64.dts
@@ -142,6 +142,7 @@ &gmac2io {
 	clock_in_out = "input";
 	phy-supply = <&vcc_io>;
 	phy-mode = "rgmii";
+	phy-handle = <&rgmii_phy>;
 	pinctrl-names = "default";
 	pinctrl-0 = <&rgmiim1_pins>;
 	snps,reset-gpio = <&gpio1 RK_PC2 GPIO_ACTIVE_LOW>;
@@ -150,6 +151,16 @@ &gmac2io {
 	tx_delay = <0x24>;
 	rx_delay = <0x18>;
 	status = "okay";
+
+	mdio {
+		compatible = "snps,dwmac-mdio";
+		#address-cells = <1>;
+		#size-cells = <0>;
+
+		rgmii_phy: ethernet-phy@1 {
+			reg = <1>;
+		};
+	};
 };
 
 &gpu {

---
base-commit: ef6427a0fcc86af4f434bc92b9d01fdc5c094e5c
change-id: 20261207-b4-rock64-gmac-phy-a9d3ff826687

Best regards,
-- 
Igor Velkov <iav@iav.lv>

