From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:46 +0200
Subject: [PATCH RFC 42/48] arm64: dts: qcom: qrb5165-rb5: Describe PMICs in
 the board file
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-42-b3488aad9392@oss.qualcomm.com>
References: <20261227-b4-spmi-pmic-flat-v1-0-b3488aad9392@oss.qualcomm.com>
In-Reply-To: <20261227-b4-spmi-pmic-flat-v1-0-b3488aad9392@oss.qualcomm.com>
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Pavel Machek <pavel@kernel.org>, Griffin Kroah-Hartman <griffin@kroah.com>, 
 Bjorn Andersson <andersson@kernel.org>, Dmitry Baryshkov <lumag@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Saravana Kannan <saravanak@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Srinivas Kandagatla <srini@kernel.org>, Amit Kucheria <amitk@kernel.org>, 
 Thara Gopinath <thara.gopinath@gmail.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Bartosz Golaszewski <brgl@kernel.org>, 
 Linus Walleij <linusw@kernel.org>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Sebastian Reichel <sre@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Nam Tran <trannamatk@gmail.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-leds@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 mfd@lists.linux.dev, driver-core@lists.linux.dev, linux-pm@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-iio@vger.kernel.org, 
 linux-rtc@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-watchdog@vger.kernel.org, linux-usb@vger.kernel.org, 
 linux-sound@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=16562;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=VioqOlfhIVIODi67+1d2SxgxbbqbE2hKAFrmdtFrVV0=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIxEjxXA43m6dMfAUeVTx7tuV4dS6fcEtS+cv
 4J//MLDJUuJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMRAAKCRCLPIo+Aiko
 1RzGB/oD9mtMG9o3FSoB35Cq/TupJWu7FbIPdn2q6IWbNcIqp01hgWH5P4BMHJeDXZvChmgm3pz
 FmwCdTMGbgweiTfdF09hsp4NgjVBxQukei3OvJ4wSgOAvghEmSVmqECAAWEBi5ywprxU2x7+ahY
 I/sVqyxoiV7tZ97fqtlP1W7HHlvbZKvZNsksO5rFktCunKwJgK+rM78i9t2SMIytvGmp9mMs1CG
 BntY4lKpKC7j7QnOnT9+Rm0SE3WnyFVkkRDDYJhx8t+UBVEfm8VO9iap3VX/ROMN4J++TSO7KN4
 yaATDG5xZrsgQu+pruMPq54Ej8cWqXb5xzYPH8pAbWGnWSdC
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Description of the PMICs is split between the board file and three PMIC
DTSI files, with the latter describing the internals of the PMICs and
the former overriding parts of them. It is hard to see which functions
of the PMIC are used by the board.

Switch to the new bindings, which leave only the board-specific data in
the device tree, and describe the PMICs in the board file. Thermal zones
come from the PMIC DTSI files without changes.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/qrb5165-rb5.dts | 703 +++++++++++++++++++------------
 1 file changed, 444 insertions(+), 259 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/qrb5165-rb5.dts b/arch/arm64/boot/dts/qcom/qrb5165-rb5.dts
index e737998cae4b..37c70b546af7 100644
--- a/arch/arm64/boot/dts/qcom/qrb5165-rb5.dts
+++ b/arch/arm64/boot/dts/qcom/qrb5165-rb5.dts
@@ -5,15 +5,15 @@
 
 /dts-v1/;
 
+#include <dt-bindings/iio/qcom,spmi-vadc.h>
+#include <dt-bindings/input/input.h>
 #include <dt-bindings/leds/common.h>
 #include <dt-bindings/regulator/qcom,rpmh-regulator.h>
 #include <dt-bindings/sound/qcom,q6afe.h>
 #include <dt-bindings/sound/qcom,q6asm.h>
+#include <dt-bindings/spmi/spmi.h>
 #include <dt-bindings/usb/pd.h>
 #include "sm8250.dtsi"
-#include "pm8150.dtsi"
-#include "pm8150b.dtsi"
-#include "pm8150l.dtsi"
 
 / {
 	model = "Qualcomm Technologies, Inc. Robotics RB5";
@@ -55,7 +55,7 @@ led-user4 {
 			label = "green:user4";
 			function = LED_FUNCTION_INDICATOR;
 			color = <LED_COLOR_ID_GREEN>;
-			gpios = <&pm8150_gpios 10 GPIO_ACTIVE_HIGH>;
+			gpios = <&pm8150 10 GPIO_ACTIVE_HIGH>;
 			default-state = "off";
 			panic-indicator;
 		};
@@ -64,7 +64,7 @@ led-wlan {
 			label = "yellow:wlan";
 			function = LED_FUNCTION_WLAN;
 			color = <LED_COLOR_ID_YELLOW>;
-			gpios = <&pm8150_gpios 9 GPIO_ACTIVE_HIGH>;
+			gpios = <&pm8150 9 GPIO_ACTIVE_HIGH>;
 			linux,default-trigger = "phy0tx";
 			default-state = "off";
 		};
@@ -73,7 +73,7 @@ led-bt {
 			label = "blue:bt";
 			function = LED_FUNCTION_BLUETOOTH;
 			color = <LED_COLOR_ID_BLUE>;
-			gpios = <&pm8150_gpios 7 GPIO_ACTIVE_HIGH>;
+			gpios = <&pm8150 7 GPIO_ACTIVE_HIGH>;
 			linux,default-trigger = "bluetooth-power";
 			default-state = "off";
 		};
@@ -173,6 +173,58 @@ active-config0 {
 			};
 		};
 
+		pm8150-thermal {
+			polling-delay-passive = <100>;
+
+			thermal-sensors = <&pm8150>;
+
+			trips {
+				trip0 {
+					temperature = <95000>;
+					hysteresis = <0>;
+					type = "passive";
+				};
+
+				trip1 {
+					temperature = <115000>;
+					hysteresis = <0>;
+					type = "hot";
+				};
+
+				trip2 {
+					temperature = <145000>;
+					hysteresis = <0>;
+					type = "critical";
+				};
+			};
+		};
+
+		pm8150b-thermal {
+			polling-delay-passive = <100>;
+
+			thermal-sensors = <&pm8150b>;
+
+			trips {
+				trip0 {
+					temperature = <95000>;
+					hysteresis = <0>;
+					type = "passive";
+				};
+
+				trip1 {
+					temperature = <115000>;
+					hysteresis = <0>;
+					type = "hot";
+				};
+
+				trip2 {
+					temperature = <145000>;
+					hysteresis = <0>;
+					type = "critical";
+				};
+			};
+		};
+
 		pm8150l-pcb-thermal {
 			thermal-sensors = <&pm8150l_adc_tm 1>;
 
@@ -185,6 +237,32 @@ active-config0 {
 			};
 		};
 
+		pm8150l-thermal {
+			polling-delay-passive = <100>;
+
+			thermal-sensors = <&pm8150l>;
+
+			trips {
+				trip0 {
+					temperature = <95000>;
+					hysteresis = <0>;
+					type = "passive";
+				};
+
+				trip1 {
+					temperature = <115000>;
+					hysteresis = <0>;
+					type = "hot";
+				};
+
+				trip2 {
+					temperature = <145000>;
+					hysteresis = <0>;
+					type = "critical";
+				};
+			};
+		};
+
 		skin-msm-thermal {
 			thermal-sensors = <&pm8150l_adc_tm 0>;
 
@@ -580,7 +658,7 @@ lt9611_codec: hdmi-bridge@2b {
 
 		interrupts-extended = <&tlmm 63 IRQ_TYPE_EDGE_FALLING>;
 
-		reset-gpios = <&pm8150l_gpios 5 GPIO_ACTIVE_HIGH>;
+		reset-gpios = <&pm8150l 5 GPIO_ACTIVE_HIGH>;
 
 		vdd-supply = <&lt9611_1v2>;
 		vcc-supply = <&lt9611_3v3>;
@@ -700,40 +778,6 @@ &mdss_dsi0_phy {
 	vdds-supply = <&vreg_l5a_0p88>;
 };
 
-&pm8150_adc {
-	channel@4c {
-		reg = <ADC5_XO_THERM_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time = <200>;
-		label = "xo_therm";
-	};
-
-	channel@4e {
-		reg = <ADC5_AMUX_THM2_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time = <200>;
-		label = "wifi_therm";
-	};
-};
-
-&pm8150_adc_tm {
-	status = "okay";
-
-	xo-therm@0 {
-		reg = <0>;
-		io-channels = <&pm8150_adc ADC5_XO_THERM_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time-us = <200>;
-	};
-
-	wifi-therm@1 {
-		reg = <1>;
-		io-channels = <&pm8150_adc ADC5_AMUX_THM2_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time-us = <200>;
-	};
-};
-
 &pcie0 {
 	status = "okay";
 };
@@ -781,163 +825,6 @@ &pcie2_phy {
 	vdda-pll-supply = <&vreg_l9a_1p2>;
 };
 
-&pm8150_gpios {
-	gpio-reserved-ranges = <1 1>, <3 2>, <7 1>;
-	gpio-line-names =
-		"NC",
-		"OPTION2",
-		"PM_GPIO-F",
-		"PM_SLP_CLK_IN",
-		"OPTION1",
-		"VOL_UP_N",
-		"PM8250_GPIO7", /* Blue LED */
-		"SP_ARI_PWR_ALARM",
-		"GPIO_9_P", /* Yellow LED */
-		"GPIO_10_P"; /* Green LED */
-};
-
-&pm8150b_adc {
-	channel@4f {
-		reg = <ADC5_AMUX_THM3_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time = <200>;
-		label = "conn_therm";
-	};
-};
-
-&pm8150b_adc_tm {
-	status = "okay";
-
-	conn-therm@0 {
-		reg = <0>;
-		io-channels = <&pm8150b_adc ADC5_AMUX_THM3_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time-us = <200>;
-	};
-};
-
-&pm8150b_gpios {
-	gpio-line-names =
-		"NC",
-		"NC",
-		"NC",
-		"NC",
-		"HAP_BOOST_EN", /* SOM */
-		"SMB_STAT", /* SOM */
-		"NC",
-		"NC",
-		"SDM_FORCE_USB_BOOT",
-		"NC",
-		"NC",
-		"NC";
-};
-
-&pm8150l_adc {
-	channel@4e {
-		reg = <ADC5_AMUX_THM2_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time = <200>;
-		label = "skin_msm_therm";
-	};
-
-	channel@4f {
-		reg = <ADC5_AMUX_THM3_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time = <200>;
-		label = "pm8150l_therm";
-	};
-};
-
-&pm8150l_adc_tm {
-	status = "okay";
-
-	skin-msm-therm@0 {
-		reg = <0>;
-		io-channels = <&pm8150l_adc ADC5_AMUX_THM2_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time-us = <200>;
-	};
-
-	pm8150l-therm@1 {
-		reg = <1>;
-		io-channels = <&pm8150l_adc ADC5_AMUX_THM3_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time-us = <200>;
-	};
-};
-
-&pm8150l_gpios {
-	gpio-line-names =
-		"NC",
-		"PM3003A_EN",
-		"NC",
-		"NC",
-		"PM_GPIO5", /* HDMI RST_N */
-		"PM_GPIO-A", /* PWM */
-		"PM_GPIO7",
-		"NC",
-		"NC",
-		"PM_GPIO-B",
-		"NC",
-		"PM3003A_MODE";
-
-	lt9611_rst_pin: lt9611-rst-state {
-		pins = "gpio5";
-		function = "normal";
-
-		output-high;
-		input-disable;
-		power-source = <0>;
-	};
-};
-
-&pm8150l_lpg {
-	status = "okay";
-
-	#address-cells = <1>;
-	#size-cells = <0>;
-
-	led@1 {
-		reg = <1>;
-		color = <LED_COLOR_ID_GREEN>;
-		function = LED_FUNCTION_HEARTBEAT;
-		function-enumerator = <3>;
-
-		linux,default-trigger = "heartbeat";
-		default-state = "on";
-	};
-
-	led@2 {
-		reg = <2>;
-		color = <LED_COLOR_ID_GREEN>;
-		function = LED_FUNCTION_INDICATOR;
-		function-enumerator = <2>;
-		default-state = "on";
-	};
-
-	led@3 {
-		reg = <3>;
-		color = <LED_COLOR_ID_GREEN>;
-		function = LED_FUNCTION_INDICATOR;
-		function-enumerator = <1>;
-	};
-};
-
-&pon {
-	mode-bootloader = <0x2>;
-	mode-recovery = <0x1>;
-};
-
-&pon_pwrkey {
-	status = "okay";
-};
-
-&pon_resin {
-	status = "okay";
-
-	linux,code = <KEY_VOLUMEDOWN>;
-};
-
 &qupv3_id_0 {
 	status = "okay";
 };
@@ -1107,6 +994,365 @@ can@0 {
 	};
 };
 
+&spmi_bus {
+	pm8150: pmic@0 {
+		compatible = "qcom,pm8150", "qcom,spmi-pmic";
+		reg = <0x0 SPMI_USID>, <0x1 SPMI_USID>;
+
+		gpio-controller;
+		#gpio-cells = <2>;
+		gpio-ranges = <&pm8150 0 0 10>;
+		gpio-reserved-ranges = <1 1>, <3 2>, <7 1>;
+		gpio-line-names =
+			"NC",
+			"OPTION2",
+			"PM_GPIO-F",
+			"PM_SLP_CLK_IN",
+			"OPTION1",
+			"VOL_UP_N",
+			"PM8250_GPIO7", /* Blue LED */
+			"SP_ARI_PWR_ALARM",
+			"GPIO_9_P", /* Yellow LED */
+			"GPIO_10_P"; /* Green LED */
+
+		interrupt-controller;
+		#interrupt-cells = <2>;
+
+		#thermal-sensor-cells = <0>;
+		io-channels = <&pm8150_adc ADC5_DIE_TEMP>;
+		io-channel-names = "thermal";
+
+		mode-bootloader = <0x2>;
+		mode-recovery = <0x1>;
+
+		pm8150_adc: adc {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#io-channel-cells = <1>;
+
+			channel@0 {
+				reg = <ADC5_REF_GND>;
+				label = "ref_gnd";
+			};
+
+			channel@1 {
+				reg = <ADC5_1P25VREF>;
+				label = "vref_1p25";
+			};
+
+			channel@6 {
+				reg = <ADC5_DIE_TEMP>;
+				label = "die_temp";
+			};
+
+			channel@4c {
+				reg = <ADC5_XO_THERM_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time = <200>;
+				label = "xo_therm";
+			};
+
+			channel@4e {
+				reg = <ADC5_AMUX_THM2_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time = <200>;
+				label = "wifi_therm";
+			};
+		};
+
+		pm8150_adc_tm: adc-tm {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#thermal-sensor-cells = <1>;
+
+			xo-therm@0 {
+				reg = <0>;
+				io-channels = <&pm8150_adc ADC5_XO_THERM_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time-us = <200>;
+			};
+
+			wifi-therm@1 {
+				reg = <1>;
+				io-channels = <&pm8150_adc ADC5_AMUX_THM2_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time-us = <200>;
+			};
+		};
+
+		pwrkey {
+			debounce = <15625>;
+			bias-pull-up;
+			linux,code = <KEY_POWER>;
+		};
+
+		resin {
+			debounce = <15625>;
+			bias-pull-up;
+			linux,code = <KEY_VOLUMEDOWN>;
+		};
+	};
+
+	pm8150b: pmic@2 {
+		compatible = "qcom,pm8150b", "qcom,spmi-pmic";
+		reg = <0x2 SPMI_USID>, <0x3 SPMI_USID>;
+
+		gpio-controller;
+		#gpio-cells = <2>;
+		gpio-ranges = <&pm8150b 0 0 12>;
+		gpio-line-names =
+			"NC",
+			"NC",
+			"NC",
+			"NC",
+			"HAP_BOOST_EN", /* SOM */
+			"SMB_STAT", /* SOM */
+			"NC",
+			"NC",
+			"SDM_FORCE_USB_BOOT",
+			"NC",
+			"NC",
+			"NC";
+
+		interrupt-controller;
+		#interrupt-cells = <2>;
+
+		#thermal-sensor-cells = <0>;
+		io-channels = <&pm8150b_adc ADC5_DIE_TEMP>;
+		io-channel-names = "thermal";
+
+		pm8150b_adc: adc {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#io-channel-cells = <1>;
+
+			channel@0 {
+				reg = <ADC5_REF_GND>;
+				label = "ref_gnd";
+			};
+
+			channel@1 {
+				reg = <ADC5_1P25VREF>;
+				label = "vref_1p25";
+			};
+
+			channel@6 {
+				reg = <ADC5_DIE_TEMP>;
+				label = "die_temp";
+			};
+
+			channel@9 {
+				reg = <ADC5_CHG_TEMP>;
+				label = "chg_temp";
+			};
+
+			channel@4f {
+				reg = <ADC5_AMUX_THM3_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time = <200>;
+				label = "conn_therm";
+			};
+		};
+
+		pm8150b_adc_tm: adc-tm {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#thermal-sensor-cells = <1>;
+
+			conn-therm@0 {
+				reg = <0>;
+				io-channels = <&pm8150b_adc ADC5_AMUX_THM3_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time-us = <200>;
+			};
+		};
+
+		pm8150b_typec: typec {
+			vdd-pdphy-supply = <&vreg_l2a_3p1>;
+
+			connector {
+				compatible = "usb-c-connector";
+
+				power-role = "source";
+				data-role = "dual";
+				self-powered;
+
+				vbus-supply = <&pm8150b_vbus>;
+
+				source-pdos = <PDO_FIXED(5000, 3000,
+							 PDO_FIXED_DUAL_ROLE |
+							 PDO_FIXED_USB_COMM |
+							 PDO_FIXED_DATA_SWAP)>;
+
+				altmodes {
+					displayport {
+						svid = /bits/ 16 <0xff01>;
+						vdo = <0x00001c46>;
+					};
+				};
+
+				ports {
+					#address-cells = <1>;
+					#size-cells = <0>;
+
+					port@0 {
+						reg = <0>;
+						pm8150b_hs_in: endpoint {
+							remote-endpoint = <&usb_1_dwc3_hs_out>;
+						};
+					};
+
+					port@1 {
+						reg = <1>;
+						pm8150b_typec_mux_in: endpoint {
+							remote-endpoint = <&redriver_usb_con_ss>;
+						};
+					};
+
+					port@2 {
+						reg = <2>;
+
+						pm8150b_typec_sbu_out: endpoint {
+							remote-endpoint = <&redriver_usb_con_sbu>;
+						};
+					};
+				};
+			};
+		};
+
+		pm8150b_vbus: regulator-usb-vbus {
+			regulator-min-microamp = <500000>;
+			regulator-max-microamp = <3000000>;
+		};
+	};
+
+	pm8150l: pmic@4 {
+		compatible = "qcom,pm8150l", "qcom,spmi-pmic";
+		reg = <0x4 SPMI_USID>, <0x5 SPMI_USID>;
+
+		gpio-controller;
+		#gpio-cells = <2>;
+		gpio-ranges = <&pm8150l 0 0 12>;
+		gpio-line-names =
+			"NC",
+			"PM3003A_EN",
+			"NC",
+			"NC",
+			"PM_GPIO5", /* HDMI RST_N */
+			"PM_GPIO-A", /* PWM */
+			"PM_GPIO7",
+			"NC",
+			"NC",
+			"PM_GPIO-B",
+			"NC",
+			"PM3003A_MODE";
+
+		interrupt-controller;
+		#interrupt-cells = <2>;
+
+		#thermal-sensor-cells = <0>;
+		io-channels = <&pm8150l_adc ADC5_DIE_TEMP>;
+		io-channel-names = "thermal";
+
+		pm8150l_adc: adc {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#io-channel-cells = <1>;
+
+			channel@0 {
+				reg = <ADC5_REF_GND>;
+				label = "ref_gnd";
+			};
+
+			channel@1 {
+				reg = <ADC5_1P25VREF>;
+				label = "vref_1p25";
+			};
+
+			channel@6 {
+				reg = <ADC5_DIE_TEMP>;
+				label = "die_temp";
+			};
+
+			channel@4e {
+				reg = <ADC5_AMUX_THM2_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time = <200>;
+				label = "skin_msm_therm";
+			};
+
+			channel@4f {
+				reg = <ADC5_AMUX_THM3_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time = <200>;
+				label = "pm8150l_therm";
+			};
+		};
+
+		pm8150l_adc_tm: adc-tm {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#thermal-sensor-cells = <1>;
+
+			skin-msm-therm@0 {
+				reg = <0>;
+				io-channels = <&pm8150l_adc ADC5_AMUX_THM2_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time-us = <200>;
+			};
+
+			pm8150l-therm@1 {
+				reg = <1>;
+				io-channels = <&pm8150l_adc ADC5_AMUX_THM3_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time-us = <200>;
+			};
+		};
+
+		pinctrl {
+			lt9611_rst_pin: lt9611-rst-state {
+				pins = "gpio5";
+				function = "normal";
+
+				output-high;
+				input-disable;
+				power-source = <0>;
+			};
+		};
+
+		pwm {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#pwm-cells = <2>;
+
+			led@1 {
+				reg = <1>;
+				color = <LED_COLOR_ID_GREEN>;
+				function = LED_FUNCTION_HEARTBEAT;
+				function-enumerator = <3>;
+
+				linux,default-trigger = "heartbeat";
+				default-state = "on";
+			};
+
+			led@2 {
+				reg = <2>;
+				color = <LED_COLOR_ID_GREEN>;
+				function = LED_FUNCTION_INDICATOR;
+				function-enumerator = <2>;
+				default-state = "on";
+			};
+
+			led@3 {
+				reg = <3>;
+				color = <LED_COLOR_ID_GREEN>;
+				function = LED_FUNCTION_INDICATOR;
+				function-enumerator = <1>;
+			};
+		};
+	};
+};
+
 &swr0 {
 	status = "okay";
 
@@ -1480,67 +1726,6 @@ &qup_spi0_data_clk {
 	bias-disable;
 };
 
-&pm8150b_vbus {
-	regulator-min-microamp = <500000>;
-	regulator-max-microamp = <3000000>;
-	status = "okay";
-};
-
-&pm8150b_typec {
-	status = "okay";
-
-	vdd-pdphy-supply = <&vreg_l2a_3p1>;
-
-	connector {
-		compatible = "usb-c-connector";
-
-		power-role = "source";
-		data-role = "dual";
-		self-powered;
-
-		vbus-supply = <&pm8150b_vbus>;
-
-		source-pdos = <PDO_FIXED(5000, 3000,
-					 PDO_FIXED_DUAL_ROLE |
-					 PDO_FIXED_USB_COMM |
-					 PDO_FIXED_DATA_SWAP)>;
-
-		altmodes {
-			displayport {
-				svid = /bits/ 16 <0xff01>;
-				vdo = <0x00001c46>;
-			};
-		};
-
-		ports {
-			#address-cells = <1>;
-			#size-cells = <0>;
-
-			port@0 {
-				reg = <0>;
-				pm8150b_hs_in: endpoint {
-					remote-endpoint = <&usb_1_dwc3_hs_out>;
-				};
-			};
-
-			port@1 {
-				reg = <1>;
-				pm8150b_typec_mux_in: endpoint {
-					remote-endpoint = <&redriver_usb_con_ss>;
-				};
-			};
-
-			port@2 {
-				reg = <2>;
-
-				pm8150b_typec_sbu_out: endpoint {
-					remote-endpoint = <&redriver_usb_con_sbu>;
-				};
-			};
-		};
-	};
-};
-
 &usb_1_qmpphy_dp_in {
 	remote-endpoint = <&mdss_dp_out>;
 };

-- 
2.47.3

