From: Fernando Monticelli <Fernando.Monticelli@cern.ch>
Date: Mon, 30 Nov 2026 14:40:09 -0300
Subject: [PATCH] arm64: dts: qcom: x1e80100-medion-sprchrgd-14-s1: Enable
 PWM backlight
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-arm64-for-7-5-v1-1-c67eb7f42a47@cern.ch>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrDtgbGrAq0gX+ZnoFBplolKQ3
 L2xXX6L907IJEwZhuYEoYMzL6lC3Rrws00TIYdq6NquV+reopV3rzEuggYf6C35aFzQjgLUZhW
 K/Pn9xuffeXcv8ts1gVK+RthGmXEAAAA=
X-Change-ID: 20261130-arm64-for-7-5-caecf7bd4bed
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, ggo@tuxedocomputers.com, 
 Fernando Monticelli <Fernando.Monticelli@cern.ch>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796060409; l=3446;
 i=Fernando.Monticelli@cern.ch; s=20261130; h=from:subject:message-id;
 bh=u46OMmdEKQXGz9dKgSpo6x9ptlBsjcfZK3TbKnxlxBY=;
 b=P8U6QpinkeNWMnA0ccIfzHE/6oQQRfbnK6TVhiu/pNTywgYd1+Wh0FwcUHxaxeXsTIx6htu5E
 7Y9+B/uR8M7DrSGYlu9XlkKlaOO0uXUScVR9dfiYLVn90bWu8JdBA1/
X-Developer-Key: i=Fernando.Monticelli@cern.ch; a=ed25519;
 pk=I/3Wph1Zz2cDgjBGY03IXvUaL5iq6PZZEatU/bxj7Tw=
X-Endpoint-Received: by B4 Relay for Fernando.Monticelli@cern.ch/20261130 with auth_id=1699
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CSOT MNE007ZA3-2 eDP panel used in this laptop only supports
brightness control through its PWM input pin (DPCD 0x702 = 0x81:
BACKLIGHT_BRIGHTNESS_PWM_PIN_CAP set, BRIGHTNESS_AUX_SET_CAP clear), so
the DP AUX backlight that panel-edp registers ends up with
max_brightness = 0 and brightness cannot be changed.

The Windows ACPI panel configuration (\_SB.GPU0._ROM) describes the
backlight as PMIC PWM on PMIC index 1 (pm8550), bank 3, 9 bit, 2 kHz.
The PWM input of the panel is connected to pm8550 gpio9. Routing LPG
channel 4 to that pin through function "func1" does not work on this
board (the panel stays dark at any duty cycle), but routing it through
the DTEST1 line does. The backlight enable is pmc8380_3 gpio4, which
the Windows display power sequence drives high and the firmware already
leaves high.

Describe the pwm-backlight and wire it up to the panel.

Tested on a Medion SPRCHRGD 14 S1 (X1E78100, BIOS 1.04): brightness
keys and the GNOME slider work across the whole range, and the
backlight survives suspend/resume.

Signed-off-by: Fernando Monticelli <Fernando.Monticelli@cern.ch>
---
 .../dts/qcom/x1e80100-medion-sprchrgd-14-s1.dts    | 40 ++++++++++++++++++++++
 1 file changed, 40 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/x1e80100-medion-sprchrgd-14-s1.dts b/arch/arm64/boot/dts/qcom/x1e80100-medion-sprchrgd-14-s1.dts
index 9b599917c15a..b161c98ba219 100644
--- a/arch/arm64/boot/dts/qcom/x1e80100-medion-sprchrgd-14-s1.dts
+++ b/arch/arm64/boot/dts/qcom/x1e80100-medion-sprchrgd-14-s1.dts
@@ -52,6 +52,20 @@ wcd938x: audio-codec {
 		#sound-dai-cells = <1>;
 	};
 
+	backlight: backlight {
+		compatible = "pwm-backlight";
+		pwms = <&pm8550_pwm 3 500000>;
+
+		brightness-levels = <0 2048 4096 8192 16384 65535>;
+		num-interpolated-steps = <20>;
+		default-brightness-level = <80>;
+
+		enable-gpios = <&pmc8380_3_gpios 4 GPIO_ACTIVE_HIGH>;
+
+		pinctrl-0 = <&edp_bl_en>, <&edp_bl_pwm>;
+		pinctrl-names = "default";
+	};
+
 	chosen {
 		stdout-path = "serial0:115200n8";
 	};
@@ -997,6 +1011,7 @@ &mdss_dp3 {
 	aux-bus {
 		panel {
 			compatible = "edp-panel";
+			backlight = <&backlight>;
 			power-supply = <&vreg_edp_3p3>;
 
 			port {
@@ -1084,6 +1099,11 @@ &pcie6a_port0 {
 };
 
 &pm8550_gpios {
+	edp_bl_pwm: edp-bl-pwm-state {
+		pins = "gpio9";
+		function = "dtest1";
+	};
+
 	rtmr0_default: rtmr0-reset-n-active-state {
 		pins = "gpio10";
 		function = "normal";
@@ -1103,6 +1123,16 @@ usb0_3p3_reg_en: usb0-3p3-reg-en-state {
 	};
 };
 
+&pm8550_pwm {
+	/*
+	 * The panel PWM input is on pm8550 gpio9, which LPG channel 4 only
+	 * reaches through the DTEST1 line (the func1 path does not work).
+	 */
+	qcom,dtest = <0 0>, <0 0>, <0 0>, <1 1>;
+
+	status = "okay";
+};
+
 &pm8550ve_9_gpios {
 	usb0_1p8_reg_en: usb0-1p8-reg-en-state {
 		pins = "gpio8";
@@ -1114,6 +1144,16 @@ usb0_1p8_reg_en: usb0-1p8-reg-en-state {
 	};
 };
 
+&pmc8380_3_gpios {
+	edp_bl_en: edp-bl-en-state {
+		pins = "gpio4";
+		function = "normal";
+		power-source = <1>; /* 1.8V */
+		input-disable;
+		output-enable;
+	};
+};
+
 &pmc8380_5_gpios {
 	usb0_pwr_1p15_reg_en: usb0-pwr-1p15-reg-en-state {
 		pins = "gpio8";

---
base-commit: dde0308a2f8867806a444df1fdd7e685b1c56d5b
change-id: 20261130-arm64-for-7-5-caecf7bd4bed

Best regards,
--  
Fernando Monticelli <Fernando.Monticelli@cern.ch>

