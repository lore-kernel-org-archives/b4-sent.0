From: Ruiqi Liu <Pnut@vip.qq.com>
Date: Fri, 25 Dec 2026 00:19:40 +0800
Subject: [PATCH v2 3/5] arm64: dts: rockchip: Add speaker amp and HP detect
 on Cool Pi CM5 GenBook
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-b4-coolpi-genbook-dts-v2-3-ecb1fac4b5aa@vip.qq.com>
References: <20261225-b4-coolpi-genbook-dts-v2-0-ecb1fac4b5aa@vip.qq.com>
In-Reply-To: <20261225-b4-coolpi-genbook-dts-v2-0-ecb1fac4b5aa@vip.qq.com>
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Andy Yan <andyshrk@163.com>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798129179; l=3392;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=eTrJhCdK4MLIrreSQGuYgnpC5PuOseXl9aFqLw8JTNo=;
 b=F027NrWObT3IC4H+KnY7xcb5oTmDMDd51mF7CyMNt/n1itjnMxJT5QlxktIiwZtxAbE2vSjFM
 9LeW0hxjR06DTpzRYgFd2sVIOByUqPKtEmSZDa8Hg9TuiiIJDMZJan2
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace the inherited generic audio-graph-card node ("rk3588-es8316")
on Cool Pi CM5 GenBook with a dedicated simple-audio-card node named
"coolpi-genbook" to describe its GPIO-controlled stereo speaker
amplifier (GPIO1_PA6, active-high), 3.5 mm headphone jack detection
(GPIO1_PB5, active-high with pull-up), and separate internal (MIC1)
and headset (MIC2) microphone inputs without breaking the shared
rk3588-es8316 ALSA UCM2 profile used by other RK3588 boards.

VCC-supply is intentionally omitted on speaker-amplifier because no
carrier-board schematic is available to verify the exact physical power
rail feeding the amplifier.

Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
 .../dts/rockchip/rk3588-coolpi-cm5-genbook.dts     | 54 ++++++++++++++++++++++
 1 file changed, 54 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3588-coolpi-cm5-genbook.dts b/arch/arm64/boot/dts/rockchip/rk3588-coolpi-cm5-genbook.dts
index 66e641d99..dfb53b360 100644
--- a/arch/arm64/boot/dts/rockchip/rk3588-coolpi-cm5-genbook.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3588-coolpi-cm5-genbook.dts
@@ -16,6 +16,8 @@ / {
 	model = "CoolPi CM5 GenBook";
 	compatible = "coolpi,pi-cm5-genbook", "coolpi,pi-cm5", "rockchip,rk3588";
 
+	/delete-node/ analog-sound;
+
 	backlight: backlight {
 		compatible = "pwm-backlight";
 		enable-gpios = <&gpio4 RK_PA3 GPIO_ACTIVE_HIGH>;
@@ -38,6 +40,40 @@ charger: dc-charger {
 		gpios = <&gpio1 RK_PC0 GPIO_ACTIVE_LOW>;
 	};
 
+	es8316-sound {
+		compatible = "simple-audio-card";
+		pinctrl-names = "default";
+		pinctrl-0 = <&hp_det>;
+		simple-audio-card,name = "coolpi-genbook";
+		simple-audio-card,aux-devs = <&speaker_amp>;
+		simple-audio-card,format = "i2s";
+		simple-audio-card,hp-det-gpios = <&gpio1 RK_PB5 GPIO_ACTIVE_HIGH>;
+		simple-audio-card,mclk-fs = <256>;
+		simple-audio-card,pin-switches = "Speaker";
+		simple-audio-card,widgets =
+			"Microphone", "Mic Jack",
+			"Microphone", "Internal Mic",
+			"Headphone", "Headphones",
+			"Speaker", "Speaker";
+		simple-audio-card,routing =
+			"MIC1", "Internal Mic",
+			"MIC2", "Mic Jack",
+			"Headphones", "HPOL",
+			"Headphones", "HPOR",
+			"Speaker Amplifier INL", "HPOL",
+			"Speaker Amplifier INR", "HPOR",
+			"Speaker", "Speaker Amplifier OUTL",
+			"Speaker", "Speaker Amplifier OUTR";
+
+		simple-audio-card,cpu {
+			sound-dai = <&i2s0_8ch>;
+		};
+
+		simple-audio-card,codec {
+			sound-dai = <&es8316>;
+		};
+	};
+
 	gpio-keys {
 		compatible = "gpio-keys";
 		pinctrl-names = "default";
@@ -164,6 +200,14 @@ vcc5v0_usb_host0: vcc5v0_usb30_host: regulator-vcc5v0-usb-host {
 		pinctrl-0 = <&usb_host_pwren>;
 		vin-supply = <&vcc5v0_usb>;
 	};
+
+	speaker_amp: speaker-amplifier {
+		compatible = "simple-audio-amplifier";
+		enable-gpios = <&gpio1 RK_PA6 GPIO_ACTIVE_HIGH>;
+		pinctrl-names = "default";
+		pinctrl-0 = <&spk_amp_en>;
+		sound-name-prefix = "Speaker Amplifier";
+	};
 };
 
 &edp1 {
@@ -298,6 +342,16 @@ &pcie3x4 {
 };
 
 &pinctrl {
+	es8316 {
+		hp_det: hp-det {
+			rockchip,pins = <1 RK_PB5 RK_FUNC_GPIO &pcfg_pull_up>;
+		};
+
+		spk_amp_en: spk-amp-en {
+			rockchip,pins = <1 RK_PA6 RK_FUNC_GPIO &pcfg_pull_none>;
+		};
+	};
+
 	hdmi {
 		hdmi0_tx_on_h: hdmi0-tx-on-h {
 			rockchip,pins = <4 RK_PB0 RK_FUNC_GPIO &pcfg_pull_none>;

-- 
Git-157)

