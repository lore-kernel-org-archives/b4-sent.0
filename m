From: Phani Sahasra Akkinepally <phani.akkinepally@oss.qualcomm.com>
Date: Fri, 11 Dec 2026 16:22:15 +0530
Subject: [PATCH] arm64: dts: qcom: add TSC2004 touchscreen support to DLC
 panel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-rtp_touch_enablement-v1-1-4359f3e4dace@oss.qualcomm.com>
X-B4-Tracking: v=1; b=H4sIAN7VG2sC/z2PXW7DIBCEr2LxXEuwGDC5ShRFy7KuqeqfAq4qR
 bl7SVL1bUaab0ZzE4Vz4iJO3U1k/k4lbWsz6q0TNOP6zn2KzQuQYBVI3ee6X+t20HzlFcMnL7z
 WXtthiNHwqCKKhu6Zp/TzrD1fXr4c4YOpPrr+Epm/jrZXXzGxY6W5rZ06NMzambZmkKQ0Q1Ngn
 Q4e4kRkPRqtOQ7Pnn9qNACWg57AQGBnxxHRklNkvAfpnXXtgvT2QQUs3NO2LKm2r6hglHECJi8
 u9/svZS8miBQBAAA=
X-Change-ID: 20261203-rtp_touch_enablement-3644dd5e81da
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Phani Sahasra Akkinepally <phani.akkinepally@oss.qualcomm.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796986339; l=3349;
 i=phani.akkinepally@oss.qualcomm.com; s=20261202; h=from:subject:message-id;
 bh=UkXcTPXqpqeGAiLI8tMmVeoYlTvAO0psRkMNFVU1TL0=;
 b=rydmDjTvrEj49x2M/ycLoZsMJ6FvUjddsXB0oHuT7QNpwxPrn44HUjGsu+mJhXMV1TNeomGlH
 zJ6gUrYG6mFDItc27XK7nBWaQNc0N9gvqXW2eDtF2ReE4UF4y6vwrFc
X-Developer-Key: i=phani.akkinepally@oss.qualcomm.com; a=ed25519;
 pk=ZNfsDUHyB35yu5HJTup3icAw/w6E35mX/pzvYLE/47I=
X-Endpoint-Received: by B4 Relay for phani.akkinepally@oss.qualcomm.com/20261202 with auth_id=1719
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the TI TSC2004 resistive touch controller support on the DLC
panel overlay so touch comes up together with the display.
It sits on i2c4 at 0x48, with its interrupt and reset on the
TLMM and a fixed 3.3V regulator for its I/O supply.

The touchscreen min/size limits and the Y inversion are taken from
calibration of the DLC panel's resistive touch surface.

Signed-off-by: Phani Sahasra Akkinepally <phani.akkinepally@oss.qualcomm.com>
---
Add the TI TSC2004 resistive touch controller to the DLC panel overlay,
so the panel's touch surface is brought up together with its display.
The controller is on i2c4 at 0x48, with its interrupt and reset on the
TLMM and a dedicated fixed 3.3V regulator for its I/O supply.

The touchscreen min/size limits and the Y inversion come from
calibration of the DLC panel's resistive touch surface; they are parsed
by the tsc200x driver at runtime via touchscreen_parse_properties().

This overlay applies on top of the DLC0697 panel overlay, which is
listed as a prerequisite below.

Validated on sc7280.
---
 .../boot/dts/qcom/shikra-iqs-evk-dlc-panel.dtso    | 40 ++++++++++++++++++++++
 1 file changed, 40 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/shikra-iqs-evk-dlc-panel.dtso b/arch/arm64/boot/dts/qcom/shikra-iqs-evk-dlc-panel.dtso
index 2542abe59d34..c254af0f4e7e 100644
--- a/arch/arm64/boot/dts/qcom/shikra-iqs-evk-dlc-panel.dtso
+++ b/arch/arm64/boot/dts/qcom/shikra-iqs-evk-dlc-panel.dtso
@@ -7,6 +7,7 @@
 /plugin/;
 
 #include <dt-bindings/gpio/gpio.h>
+#include <dt-bindings/interrupt-controller/irq.h>
 
 &{/} {
 	model = "Qualcomm Technologies, Inc. Shikra IQS EVK DLC Panel";
@@ -16,6 +17,19 @@ backlight: backlight {
 		gpios = <&pm8150_gpios 1 GPIO_ACTIVE_HIGH>;
 		default-on;
 	};
+
+	touch_panel_extavdd: regulator-touch-panel-extavdd {
+		compatible = "regulator-fixed";
+		regulator-name = "touch_panel_extavdd";
+		regulator-min-microvolt = <3300000>;
+		regulator-max-microvolt = <3300000>;
+		regulator-enable-ramp-delay = <233>;
+		gpio = <&tlmm 63 GPIO_ACTIVE_HIGH>;
+		enable-active-high;
+		regulator-boot-on;
+		pinctrl-names = "default";
+		pinctrl-0 = <&touch_panel_extavdd_default>;
+	};
 };
 
 &hdmi_bridge {
@@ -75,4 +89,30 @@ panel_te_pin: panel-te-pin-state {
 		drive-strength = <2>;
 		bias-pull-down;
 	};
+
+	touch_panel_extavdd_default: touch-panel-extavdd-default-state {
+		pins = "gpio63";
+		function = "gpio";
+		drive-strength = <8>;
+		bias-disable;
+		output-high;
+	};
+};
+
+&i2c4 {
+	status = "okay";
+
+	touch: touchscreen@48 {
+		compatible = "ti,tsc2004";
+		reg = <0x48>;
+		interrupts-extended = <&tlmm 85 IRQ_TYPE_EDGE_FALLING>;
+		reset-gpios = <&tlmm 76 GPIO_ACTIVE_LOW>;
+		vio-supply = <&touch_panel_extavdd>;
+		ti,esd-recovery-timeout-ms = <1000>;
+		touchscreen-min-x = <263>;
+		touchscreen-size-x = <3724>;
+		touchscreen-min-y = <124>;
+		touchscreen-size-y = <3917>;
+		touchscreen-inverted-y;
+	};
 };

---
base-commit: 1a1280df2ec93881cd639ca7b0f60af8773b3aab
change-id: 20261203-rtp_touch_enablement-3644dd5e81da
prerequisite-patch-id: a5ee3752035ac00542032673b92dfcc69a533ed4
prerequisite-patch-id: 85226eb3f252be7688aa6c71c599209767026096

Best regards,
--  
Phani Sahasra Akkinepally <phani.akkinepally@oss.qualcomm.com>

