From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Wed, 23 Dec 2026 00:08:05 +0300
Subject: [PATCH v2 10/10] arm64: dts: qcom: generalmobile-shamrock: Add
 support for rear camera
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-msm8952-camss-support-v2-10-840b98d8183a@mainlining.org>
References: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
In-Reply-To: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Robert Foss <rfoss@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Bryan O'Donoghue <bod@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-i2c@vger.kernel.org, 
 phone-devel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Muzaffer Kadir <muzafferkadir@mainlining.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797973819; l=3295;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=4PM7Xdyqt9Kp0FTUJ4QTuhIZJqAr3O2YRw8Z4hCo8OQ=;
 b=UE+DE+OxWhB0tBIcWJmxYrJSsm6vooS/75pZ5yvqsbw5cybGGS8wLn/xf0uEjr07B7d6IZUrl
 5FSgEPCb1kAA7eDN5ch643cIYLjq3RiDDsXv9Twn1crbXliqlkZl4fy
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

General Mobile Shamrock has 2 camera, imx258 for rear and
s5k3l2 for front.

Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
 .../dts/qcom/msm8952-generalmobile-shamrock.dts    | 89 ++++++++++++++++++++++
 1 file changed, 89 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8952-generalmobile-shamrock.dts b/arch/arm64/boot/dts/qcom/msm8952-generalmobile-shamrock.dts
index d9ffdcf24634..7885e4f97ed7 100644
--- a/arch/arm64/boot/dts/qcom/msm8952-generalmobile-shamrock.dts
+++ b/arch/arm64/boot/dts/qcom/msm8952-generalmobile-shamrock.dts
@@ -7,6 +7,7 @@
 #include "pmi8950.dtsi"
 #include <dt-bindings/gpio/gpio.h>
 #include <dt-bindings/leds/common.h>
+#include <dt-bindings/media/video-interface-devices.h>
 
 / {
 	model = "General Mobile GM 5 Plus";
@@ -106,6 +107,16 @@ multi-led {
 		leds = <&red_status>, <&green_status>, <&blue_status>;
 	};
 
+	vreg_cam_vana_rear: regulator-cam-vana-rear {
+		compatible = "regulator-fixed";
+		regulator-name = "vreg_cam_vana_rear";
+		gpio = <&tlmm 133 GPIO_ACTIVE_HIGH>;
+		enable-active-high;
+
+		pinctrl-0 = <&cam_sensor_vana_default>;
+		pinctrl-names = "default";
+	};
+
 	reserved-memory {
 		cont_splash_mem: cont-splash@83200000 {
 			reg = <0x0 0x83200000 0x0 (1080 * 1920 * 3)>;
@@ -209,6 +220,70 @@ blue_status: led@3 {
 	};
 };
 
+&camss {
+	vdda-supply = <&pm8950_l2>;
+
+	status = "okay";
+
+	ports {
+		port@0 {
+			reg = <0>;
+
+			csiphy0_ep: endpoint {
+				clock-lanes = <1>;
+				data-lanes = <0 2 3 4>;
+				remote-endpoint = <&rear_cam_ep>;
+			};
+		};
+	};
+};
+
+&cci {
+	status = "okay";
+};
+
+&cci_i2c0 {
+	camera@1a {
+		compatible = "sony,imx258";
+
+		reg = <0x1a>;
+
+		clocks = <&gcc GCC_CAMSS_MCLK0_CLK>;
+		assigned-clocks = <&gcc GCC_CAMSS_MCLK0_CLK>;
+		assigned-clock-rates = <24000000>;
+
+		pinctrl-0 = <&cam_sensor_rear_default>,
+			    <&camss_mclk0_default>;
+		pinctrl-names = "default";
+
+		reset-gpios = <&tlmm 36 GPIO_ACTIVE_LOW>;
+
+		vdig-supply = <&pm8950_l23>;
+		vana-supply = <&vreg_cam_vana_rear>;
+		vif-supply = <&pm8950_l6>;
+
+		orientation = <MEDIA_ORIENTATION_BACK>;
+		rotation = <90>;
+
+		port {
+			rear_cam_ep: endpoint {
+				data-lanes = <1 2 3 4>;
+				link-frequencies = /bits/ 64 <636000000>;
+				remote-endpoint = <&csiphy0_ep>;
+			};
+		};
+	};
+
+	/* actuator@18 dw9800w */
+	/* eeprom@a0 gt24c64 */
+};
+
+&cci_i2c1 {
+	/* front camera sensor s5k3l2 */
+	/* actuator@28 bu64297 */
+	/* eeprom@20 gt24c16 */
+};
+
 &pm8950_spmi_regulators {
 	/* PM8950 S5 + S6 = VDD_APC supply */
 	pm8950_s5: s5 {
@@ -383,6 +458,13 @@ &sleep_clk {
 &tlmm {
 	gpio-reserved-ranges = <20 4>; /* Unknown, TZ Protected */
 
+	cam_sensor_rear_default: cam-sensor-rear-default-state {
+		pins = "gpio36";
+		function = "gpio";
+		drive-strength = <2>;
+		bias-disable;
+	};
+
 	gpio_hall_sensor_default: gpio-hall-sensor-default-state {
 		pins = "gpio46";
 		function = "gpio";
@@ -435,6 +517,13 @@ flash-pins {
 			bias-pull-down;
 		};
 	};
+
+	cam_sensor_vana_default: cam-sensor-vana-default-state {
+		pins = "gpio133";
+		function = "gpio";
+		drive-strength = <2>;
+		bias-pull-down;
+	};
 };
 
 &xo_board {

-- 
2.56.1

