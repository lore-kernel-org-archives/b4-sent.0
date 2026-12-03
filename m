From: Dang Huynh <dang.huynh@mainlining.org>
Date: Thu, 03 Dec 2026 08:54:04 +0000
Subject: [PATCH v2] arm64: dts: rockchip: Add CD GPIO to Orange Pi
 5/5B/5Pro
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-orange-pi-5-sdcard-v2-1-f72b4310cbc5@mainlining.org>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NwQ6CQAxEf8X0bA1dENST/2E4LEuBGt0lXSQaw
 r8LePf4JjPzJoiswhEuuwmUR4kS/AJmvwPXWd8ySr0wmMTkRIYw6Jb2gkeMtbNa4/nkqsamjgw
 XsAx75Ube2+mt/HF8VXd2w/q0NjqJQ9DPZh1p7f0VjISEnKXEhcvyyibXpxX/EC++PQRtoZzn+
 QuiGbXuywAAAA==
X-Change-ID: 20261121-orange-pi-5-sdcard-98cbfa3c12e7
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, Dang Huynh <dang.huynh@mainlining.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796288044; l=1890;
 i=dang.huynh@mainlining.org; s=20250917; h=from:subject:message-id;
 bh=+/no/WyG5ReNw2vXr7t7fL1dgShbFIKsDspSXk05jfE=;
 b=la0KNp4ZHMN1MBIcofsQ9V0tcrGuvLXCoyzSShuxpORT7FWuZo0nORve9cSIkDoLX0SXJn6BE
 8TiGb3gOIxdDm/w7ON+6sgq9cLx9454Z9evmvGwKtZORI5NMp1zRBh6
X-Developer-Key: i=dang.huynh@mainlining.org; a=ed25519;
 pk=RyzH4CL4YU/ItXYUurA51EVBidfx4lIy8/E4EKRJCUk=
X-Endpoint-Received: by B4 Relay for dang.huynh@mainlining.org/20250917 with auth_id=526
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CD GPIO is currently not defined in Orange Pi 5, this breaks
SD card hotplugging.

The SDMMC_DET_L pin is connected to GPIO0_A4 on both OPi 5[0],
OPi 5B[1] and OPi 5 Pro[2].

[0]: https://drive.google.com/file/d/1Wsp-Q7IyG0Ky_W-z1n5oXcFG4oqIbtOb/view?usp=sharing
[1]: https://drive.google.com/file/d/19iPdpAXhA1vFkVOgG5Sz7L6cV8BB6004/view?usp=sharing
[2]: https://drive.google.com/file/d/1qs1DratHuh7C6J6MEtQIwUsiSrg8qgTi/view?usp=sharing

Signed-off-by: Dang Huynh <dang.huynh@mainlining.org>
---
Changes in v2:
- Configure pinmux for CD GPIO
- Link to v1: https://patch.msgid.link/20261121-orange-pi-5-sdcard-v1-1-e431e7c46ba0@mainlining.org
---
 arch/arm64/boot/dts/rockchip/rk3588s-orangepi-5.dtsi | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3588s-orangepi-5.dtsi b/arch/arm64/boot/dts/rockchip/rk3588s-orangepi-5.dtsi
index 2db6ee95e504..73e41ec63c54 100644
--- a/arch/arm64/boot/dts/rockchip/rk3588s-orangepi-5.dtsi
+++ b/arch/arm64/boot/dts/rockchip/rk3588s-orangepi-5.dtsi
@@ -226,6 +226,12 @@ hym8563_int: hym8563-int {
 		};
 	};
 
+	sdmmc {
+		sdmmc_det_gpio: sdmmc-det-gpio {
+			rockchip,pins = <0 RK_PA4 RK_FUNC_GPIO &pcfg_pull_up>;
+		};
+	};
+
 	sound {
 		hp_detect: hp-detect {
 			rockchip,pins = <1 RK_PD5 RK_FUNC_GPIO &pcfg_pull_none>;
@@ -282,10 +288,13 @@ &sdhci {
 &sdmmc {
 	bus-width = <4>;
 	cap-sd-highspeed;
+	cd-gpios = <&gpio0 RK_PA4 GPIO_ACTIVE_LOW>;
 	disable-wp;
 	max-frequency = <150000000>;
 	no-mmc;
 	no-sdio;
+	pinctrl-names = "default";
+	pinctrl-0 = <&sdmmc_bus4 &sdmmc_clk &sdmmc_cmd &sdmmc_det_gpio>;
 	sd-uhs-sdr104;
 	vqmmc-supply = <&vccio_sd_s0>;
 	status = "okay";

---
base-commit: 909ef7a9a30fa139e69e555e3606680f5cca7726
change-id: 20261121-orange-pi-5-sdcard-98cbfa3c12e7

Best regards,
--  
Dang Huynh <dang.huynh@mainlining.org>

