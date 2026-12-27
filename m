From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:48 +0200
Subject: [PATCH RFC 44/48] arm64: dts: qcom: qcs6490-rb3gen2: Describe
 PMICs in the board file
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-44-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=18117;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=qKbBMs2PR4rgUtJl6Ar8VAnWXsPV7tm5Ua/PAS0+d9g=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIxHyeTE4nXgQc31mgwnhL0jqY3u+BCNwfbq+
 V3nvU3xlzWJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMRwAKCRCLPIo+Aiko
 1XEjB/4hamxUa1WXU/KLHR/h+wpU2vs11ExTroHSlGh5D52yCj9bnMDr6UZVYXFj7UgSK9WEGTK
 zrrSHBK0a+gF06Nfg0V9SMvhz3qDvkLRs/lUPRxH2+ijPOIwgiFu34CE1Vstp6uBPCPrAg9eNy1
 ayje71ugNOLX2dpExF+UVTptbF18Z8wZRT+oFYoGNJ/vGDysdGVcKZIcdLi6XyOMdJqBJ/NjGm+
 h43SQCrVRsi1LMQZAz3DI4/ESQOqiEKRlkX3X3ZIUJLX17kc3Ggty1n2D3y8ER3jsPwWj9QqSIZ
 zGEJHqG30GCj3l/MBnpKSifjMMEVz9yvxqnBAR+zdJuL7NmM
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Description of the PMICs is split between the board file and four PMIC
DTSI files, with the latter describing the internals of the PMICs and the
former overriding parts of them. PM7250B can use different user IDs, so the
board also has to define them before including the corresponding file.

Switch to the new bindings, which leave only the board-specific data in the
device tree, and describe the PMICs in the board file. The thermal zones,
the reboot mode and the ADC channels of PM7250B come from the PMIC DTSI
files.

All SDAM modules of PMK8350 are now a single NVMEM device. The LPG uses the
cells covering SDAM 21 and 22 instead of the devices. The reboot reason is
still stored at the same place, but it is now the byte 8 of the second
128-byte page, so the name of the cell in sysfs changes from
reboot-reason@48,1 to reboot-reason@88,1.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/qcs6490-rb3gen2.dts | 670 ++++++++++++++++++---------
 1 file changed, 447 insertions(+), 223 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/qcs6490-rb3gen2.dts b/arch/arm64/boot/dts/qcom/qcs6490-rb3gen2.dts
index 6cdaf5d23546..d4bc1685fbe5 100644
--- a/arch/arm64/boot/dts/qcom/qcs6490-rb3gen2.dts
+++ b/arch/arm64/boot/dts/qcom/qcs6490-rb3gen2.dts
@@ -5,20 +5,16 @@
 
 /dts-v1/;
 
-/* PM7250B is configured to use SID8/9 */
-#define PM7250B_SID 8
-#define PM7250B_SID1 9
-
 #include <dt-bindings/iio/qcom,spmi-adc7-pmk8350.h>
 #include <dt-bindings/iio/qcom,spmi-adc7-pm7325.h>
+#include <dt-bindings/iio/qcom,spmi-vadc.h>
+#include <dt-bindings/input/input.h>
 #include <dt-bindings/leds/common.h>
+#include <dt-bindings/nvmem/qcom,pmic-sdam.h>
 #include <dt-bindings/pinctrl/qcom,pmic-gpio.h>
 #include <dt-bindings/regulator/qcom,rpmh-regulator.h>
+#include <dt-bindings/spmi/spmi.h>
 #include "kodiak.dtsi"
-#include "pm7250b.dtsi"
-#include "pm7325.dtsi"
-#include "pm8350c.dtsi"
-#include "pmk8350.dtsi"
 #include "qcs6490-audioreach.dtsi"
 
 /delete-node/ &ipa_fw_mem;
@@ -183,7 +179,7 @@ gpio-keys {
 
 		key-volume-up {
 			label = "Volume Up";
-			gpios = <&pm7325_gpios 6 GPIO_ACTIVE_LOW>;
+			gpios = <&pm7325 6 GPIO_ACTIVE_LOW>;
 			linux,code = <KEY_VOLUMEUP>;
 			linux,can-disable;
 		};
@@ -240,9 +236,83 @@ vph_pwr: regulator-vph-pwr {
 		regulator-max-microvolt = <3700000>;
 	};
 
+	reboot-mode {
+		compatible = "nvmem-reboot-mode";
+		nvmem-cells = <&reboot_reason>;
+		nvmem-cell-names = "reboot-mode";
+		mode-recovery = <0x01>;
+		mode-bootloader = <0x02>;
+	};
+
 	thermal-zones {
-		sdm-skin-thermal {
-			thermal-sensors = <&pmk8350_adc_tm 3>;
+		pm7250b-thermal {
+			polling-delay-passive = <100>;
+
+			thermal-sensors = <&pm7250b>;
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
+		pm7325-thermal {
+			polling-delay-passive = <100>;
+
+			thermal-sensors = <&pm7325>;
+
+			trips {
+				trip0 {
+					temperature = <95000>;
+					hysteresis = <0>;
+					type = "passive";
+				};
+
+				pm7325-crit {
+					temperature = <115000>;
+					hysteresis = <0>;
+					type = "critical";
+				};
+			};
+		};
+
+		pm8350c-thermal {
+			polling-delay-passive = <100>;
+
+			thermal-sensors = <&pm8350c>;
+
+			trips {
+				trip0 {
+					temperature = <95000>;
+					hysteresis = <0>;
+					type = "passive";
+				};
+
+				pm8350c-crit {
+					temperature = <115000>;
+					hysteresis = <0>;
+					type = "critical";
+				};
+			};
+		};
+
+		quiet-thermal {
+			thermal-sensors = <&pmk8350_adc_tm 1>;
 
 			trips {
 				active-config0 {
@@ -253,8 +323,8 @@ active-config0 {
 			};
 		};
 
-		quiet-thermal {
-			thermal-sensors = <&pmk8350_adc_tm 1>;
+		sdm-skin-thermal {
+			thermal-sensors = <&pmk8350_adc_tm 3>;
 
 			trips {
 				active-config0 {
@@ -281,7 +351,7 @@ active-config0 {
 	vreg_pcie0_1p05: regulator-pcie0-1p05v {
 		compatible = "regulator-fixed";
 		regulator-name = "PCIE0_1.05V";
-		gpio = <&pm7250b_gpios 4 GPIO_ACTIVE_HIGH>;
+		gpio = <&pm7250b 4 GPIO_ACTIVE_HIGH>;
 		regulator-min-microvolt = <1050000>;
 		regulator-max-microvolt = <1050000>;
 		enable-active-high;
@@ -292,7 +362,7 @@ vreg_pcie0_1p05: regulator-pcie0-1p05v {
 	vreg_pcie0_3p3: regulator-pcie0-3p3v-dual {
 		compatible = "regulator-fixed";
 		regulator-name = "PCIE0_3.3V_Dual";
-		gpio = <&pm7250b_gpios 1 GPIO_ACTIVE_HIGH>;
+		gpio = <&pm7250b 1 GPIO_ACTIVE_HIGH>;
 		regulator-min-microvolt = <3300000>;
 		regulator-max-microvolt = <3300000>;
 		enable-active-high;
@@ -303,7 +373,7 @@ vreg_pcie0_3p3: regulator-pcie0-3p3v-dual {
 	vdd_ntn_0p9: regulator-vdd-ntn-0p9 {
 		compatible = "regulator-fixed";
 		regulator-name = "VDD_NTN_0P9";
-		gpio = <&pm8350c_gpios 2 GPIO_ACTIVE_HIGH>;
+		gpio = <&pm8350c 2 GPIO_ACTIVE_HIGH>;
 		regulator-min-microvolt = <899400>;
 		regulator-max-microvolt = <899400>;
 		enable-active-high;
@@ -315,7 +385,7 @@ vdd_ntn_0p9: regulator-vdd-ntn-0p9 {
 	vdd_ntn_1p8: regulator-vdd-ntn-1p8 {
 		compatible = "regulator-fixed";
 		regulator-name = "VDD_NTN_1P8";
-		gpio = <&pm8350c_gpios 3 GPIO_ACTIVE_HIGH>;
+		gpio = <&pm8350c 3 GPIO_ACTIVE_HIGH>;
 		regulator-min-microvolt = <1800000>;
 		regulator-max-microvolt = <1800000>;
 		enable-active-high;
@@ -713,7 +783,7 @@ lt9611_codec: hdmi-bridge@2b {
 		#sound-dai-cells = <1>;
 
 		interrupts-extended = <&tlmm 24 IRQ_TYPE_EDGE_FALLING>;
-		reset-gpios = <&pm7250b_gpios 2 GPIO_ACTIVE_HIGH>;
+		reset-gpios = <&pm7250b 2 GPIO_ACTIVE_HIGH>;
 
 		vdd-supply = <&lt9611_1v2>;
 		vcc-supply = <&vreg_l11c_2p8>;
@@ -886,7 +956,7 @@ tc9563: pcie@0,0 {
 
 		i2c-parent = <&i2c0 0x77>;
 
-		resx-gpios = <&pm8350c_gpios 1 GPIO_ACTIVE_LOW>;
+		resx-gpios = <&pm8350c 1 GPIO_ACTIVE_LOW>;
 
 		pinctrl-0 = <&tc9563_resx_n>;
 		pinctrl-names = "default";
@@ -1004,138 +1074,6 @@ pci-ep-bus@4 {
 	};
 };
 
-&pm7325_gpios {
-	kypd_vol_up_n: kypd-vol-up-n-state {
-		pins = "gpio6";
-		function = PMIC_GPIO_FUNC_NORMAL;
-		power-source = <1>;
-		bias-pull-up;
-		input-enable;
-	};
-};
-
-&pm7325_temp_alarm {
-	io-channels = <&pmk8350_vadc PM7325_ADC7_DIE_TEMP>;
-	io-channel-names = "thermal";
-};
-
-&pmk8350_adc_tm {
-	status = "okay";
-
-	xo-therm@0 {
-		reg = <0>;
-		io-channels = <&pmk8350_vadc PMK8350_ADC7_AMUX_THM1_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time-us = <200>;
-	};
-
-	quiet-therm@1 {
-		reg = <1>;
-		io-channels = <&pmk8350_vadc PM7325_ADC7_AMUX_THM1_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time-us = <200>;
-	};
-
-	sdm-skin-therm@3 {
-		reg = <3>;
-		io-channels = <&pmk8350_vadc PM7325_ADC7_AMUX_THM3_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time-us = <200>;
-	};
-};
-
-&pm8350c_pwm {
-	nvmem = <&pmk8350_sdam_21>,
-		<&pmk8350_sdam_22>;
-	nvmem-names = "lpg_chan_sdam",
-		      "lut_sdam";
-
-	#address-cells = <1>;
-	#size-cells = <0>;
-
-	status = "okay";
-
-	led@1 {
-		reg = <1>;
-		color = <LED_COLOR_ID_GREEN>;
-		function = LED_FUNCTION_INDICATOR;
-		function-enumerator = <3>;
-		linux,default-trigger = "none";
-		default-state = "off";
-		panic-indicator;
-	};
-
-	led@2 {
-		reg = <2>;
-		color = <LED_COLOR_ID_GREEN>;
-		function = LED_FUNCTION_INDICATOR;
-		function-enumerator = <2>;
-		linux,default-trigger = "none";
-		default-state = "off";
-	};
-
-	led@3 {
-		reg = <3>;
-		color = <LED_COLOR_ID_GREEN>;
-		function = LED_FUNCTION_INDICATOR;
-		function-enumerator = <1>;
-		linux,default-trigger = "none";
-		default-state = "off";
-	};
-};
-
-&pmk8350_rtc {
-	status = "okay";
-};
-
-&pmk8350_vadc {
-	channel@3 {
-		reg = <PMK8350_ADC7_DIE_TEMP>;
-		label = "pmk8350_die_temp";
-		qcom,pre-scaling = <1 1>;
-	};
-
-	channel@44 {
-		reg = <PMK8350_ADC7_AMUX_THM1_100K_PU>;
-		label = "xo_therm";
-		qcom,hw-settle-time = <200>;
-		qcom,pre-scaling = <1 1>;
-		qcom,ratiometric;
-	};
-
-	channel@103 {
-		reg = <PM7325_ADC7_DIE_TEMP>;
-		label = "pm7325_die_temp";
-		qcom,pre-scaling = <1 1>;
-	};
-
-	channel@144 {
-		reg = <PM7325_ADC7_AMUX_THM1_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time = <200>;
-		qcom,pre-scaling = <1 1>;
-		label = "pm7325_quiet_therm";
-	};
-
-	channel@146 {
-		reg = <PM7325_ADC7_AMUX_THM3_100K_PU>;
-		qcom,ratiometric;
-		qcom,hw-settle-time = <200>;
-		qcom,pre-scaling = <1 1>;
-		label = "pm7325_sdm_skin_therm";
-	};
-};
-
-&pon_pwrkey {
-	status = "okay";
-};
-
-&pon_resin {
-	linux,code = <KEY_VOLUMEDOWN>;
-
-	status = "okay";
-};
-
 &qup_spi3_cs {
 	drive-strength = <8>;
 	bias-disable;
@@ -1315,6 +1253,364 @@ can@0 {
 	};
 };
 
+&spmi_bus {
+	pmk8350: pmic@0 {
+		compatible = "qcom,pmk8350", "qcom,spmi-pmic";
+		reg = <0x0 SPMI_USID>;
+
+		gpio-controller;
+		#gpio-cells = <2>;
+		gpio-ranges = <&pmk8350 0 0 4>;
+
+		interrupt-controller;
+		#interrupt-cells = <2>;
+
+		pmk8350_vadc: adc {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#io-channel-cells = <1>;
+
+			channel@3 {
+				reg = <PMK8350_ADC7_DIE_TEMP>;
+				label = "pmk8350_die_temp";
+				qcom,pre-scaling = <1 1>;
+			};
+
+			channel@44 {
+				reg = <PMK8350_ADC7_AMUX_THM1_100K_PU>;
+				label = "xo_therm";
+				qcom,hw-settle-time = <200>;
+				qcom,pre-scaling = <1 1>;
+				qcom,ratiometric;
+			};
+
+			channel@103 {
+				reg = <PM7325_ADC7_DIE_TEMP>;
+				label = "pm7325_die_temp";
+				qcom,pre-scaling = <1 1>;
+			};
+
+			channel@144 {
+				reg = <PM7325_ADC7_AMUX_THM1_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time = <200>;
+				qcom,pre-scaling = <1 1>;
+				label = "pm7325_quiet_therm";
+			};
+
+			channel@146 {
+				reg = <PM7325_ADC7_AMUX_THM3_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time = <200>;
+				qcom,pre-scaling = <1 1>;
+				label = "pm7325_sdm_skin_therm";
+			};
+		};
+
+		pmk8350_adc_tm: adc-tm {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#thermal-sensor-cells = <1>;
+
+			xo-therm@0 {
+				reg = <0>;
+				io-channels = <&pmk8350_vadc PMK8350_ADC7_AMUX_THM1_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time-us = <200>;
+			};
+
+			quiet-therm@1 {
+				reg = <1>;
+				io-channels = <&pmk8350_vadc PM7325_ADC7_AMUX_THM1_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time-us = <200>;
+			};
+
+			sdm-skin-therm@3 {
+				reg = <3>;
+				io-channels = <&pmk8350_vadc PM7325_ADC7_AMUX_THM3_100K_PU>;
+				qcom,ratiometric;
+				qcom,hw-settle-time-us = <200>;
+			};
+		};
+
+		nvram {
+			nvmem-layout {
+				compatible = "fixed-layout";
+				#address-cells = <1>;
+				#size-cells = <1>;
+
+				reboot_reason: reboot-reason@88 {
+					reg = <PMIC_SDAM(2, 0x08) 0x1>;
+					bits = <1 7>;
+				};
+
+				pmk8350_sdam_21: sdam@a00 {
+					reg = <PMIC_SDAM(21, 0x0) 0x80>;
+				};
+
+				pmk8350_sdam_22: sdam@a80 {
+					reg = <PMIC_SDAM(22, 0x0) 0x80>;
+				};
+			};
+		};
+
+		pwrkey {
+			linux,code = <KEY_POWER>;
+		};
+
+		resin {
+			linux,code = <KEY_VOLUMEDOWN>;
+		};
+	};
+
+	pm7325: pmic@1 {
+		compatible = "qcom,pm7325", "qcom,spmi-pmic";
+		reg = <0x1 SPMI_USID>;
+
+		gpio-controller;
+		#gpio-cells = <2>;
+		gpio-ranges = <&pm7325 0 0 10>;
+
+		interrupt-controller;
+		#interrupt-cells = <2>;
+
+		#thermal-sensor-cells = <0>;
+		io-channels = <&pmk8350_vadc PM7325_ADC7_DIE_TEMP>;
+		io-channel-names = "thermal";
+
+		pinctrl {
+			kypd_vol_up_n: kypd-vol-up-n-state {
+				pins = "gpio6";
+				function = PMIC_GPIO_FUNC_NORMAL;
+				power-source = <1>;
+				bias-pull-up;
+				input-enable;
+			};
+		};
+	};
+
+	pm8350c: pmic@2 {
+		compatible = "qcom,pm8350c", "qcom,spmi-pmic";
+		reg = <0x2 SPMI_USID>;
+
+		gpio-controller;
+		#gpio-cells = <2>;
+		gpio-ranges = <&pm8350c 0 0 9>;
+
+		interrupt-controller;
+		#interrupt-cells = <2>;
+
+		#thermal-sensor-cells = <0>;
+
+		pinctrl {
+			ntn_0p9_en: ntn-0p9-en-state {
+				pins = "gpio2";
+				function = "normal";
+
+				bias-disable;
+				input-disable;
+				output-enable;
+				power-source = <0>;
+			};
+
+			ntn_1p8_en: ntn-1p8-en-state {
+				pins = "gpio3";
+				function = "normal";
+
+				bias-disable;
+				input-disable;
+				output-enable;
+				power-source = <0>;
+			};
+
+			upd_hub_rst_state: upd-hub-rst-state {
+				pins = "gpio4";
+				function = "normal";
+
+				bias-disable;
+				input-disable;
+				output-enable;
+				output-high;
+				power-source = <0>;
+			};
+
+			tc9563_resx_n: tc9563-resx-state {
+				pins = "gpio1";
+				function = "normal";
+
+				bias-disable;
+				input-disable;
+				output-enable;
+				power-source = <0>;
+			};
+		};
+
+		pwm {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#pwm-cells = <2>;
+
+			nvmem-cells = <&pmk8350_sdam_21>, <&pmk8350_sdam_22>;
+			nvmem-cell-names = "lpg_chan_sdam", "lut_sdam";
+
+			led@1 {
+				reg = <1>;
+				color = <LED_COLOR_ID_GREEN>;
+				function = LED_FUNCTION_INDICATOR;
+				function-enumerator = <3>;
+				linux,default-trigger = "none";
+				default-state = "off";
+				panic-indicator;
+			};
+
+			led@2 {
+				reg = <2>;
+				color = <LED_COLOR_ID_GREEN>;
+				function = LED_FUNCTION_INDICATOR;
+				function-enumerator = <2>;
+				linux,default-trigger = "none";
+				default-state = "off";
+			};
+
+			led@3 {
+				reg = <3>;
+				color = <LED_COLOR_ID_GREEN>;
+				function = LED_FUNCTION_INDICATOR;
+				function-enumerator = <1>;
+				linux,default-trigger = "none";
+				default-state = "off";
+			};
+		};
+	};
+
+	pm7250b: pmic@8 {
+		compatible = "qcom,pm7250b", "qcom,spmi-pmic";
+		reg = <0x8 SPMI_USID>, <0x9 SPMI_USID>;
+
+		gpio-controller;
+		#gpio-cells = <2>;
+		gpio-ranges = <&pm7250b 0 0 12>;
+
+		interrupt-controller;
+		#interrupt-cells = <2>;
+
+		#thermal-sensor-cells = <0>;
+		io-channels = <&pm7250b_adc ADC5_DIE_TEMP>;
+		io-channel-names = "thermal";
+
+		pm7250b_adc: adc {
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#io-channel-cells = <1>;
+
+			channel@0 {
+				reg = <ADC5_REF_GND>;
+				qcom,pre-scaling = <1 1>;
+				label = "ref_gnd";
+			};
+
+			channel@1 {
+				reg = <ADC5_1P25VREF>;
+				qcom,pre-scaling = <1 1>;
+				label = "vref_1p25";
+			};
+
+			channel@6 {
+				reg = <ADC5_DIE_TEMP>;
+				qcom,pre-scaling = <1 1>;
+				label = "die_temp";
+			};
+
+			channel@7 {
+				reg = <ADC5_USB_IN_I>;
+				qcom,pre-scaling = <1 1>;
+				label = "usb_in_i_uv";
+			};
+
+			channel@8 {
+				reg = <ADC5_USB_IN_V_16>;
+				qcom,pre-scaling = <1 16>;
+				label = "usb_in_v_div_16";
+			};
+
+			channel@9 {
+				reg = <ADC5_CHG_TEMP>;
+				qcom,pre-scaling = <1 1>;
+				label = "chg_temp";
+			};
+
+			channel@e {
+				reg = <ADC5_AMUX_THM2>;
+				qcom,hw-settle-time = <200>;
+				qcom,pre-scaling = <1 1>;
+				label = "smb1390_therm";
+			};
+
+			channel@1e {
+				reg = <ADC5_MID_CHG_DIV6>;
+				qcom,pre-scaling = <1 6>;
+				label = "chg_mid";
+			};
+
+			channel@4b {
+				reg = <ADC5_BAT_ID_100K_PU>;
+				qcom,hw-settle-time = <200>;
+				qcom,pre-scaling = <1 1>;
+				qcom,ratiometric;
+				label = "bat_id";
+			};
+
+			channel@83 {
+				reg = <ADC5_VPH_PWR>;
+				qcom,pre-scaling = <1 3>;
+				label = "vph_pwr";
+			};
+
+			channel@84 {
+				reg = <ADC5_VBAT_SNS>;
+				qcom,pre-scaling = <1 3>;
+				label = "vbat_sns";
+			};
+
+			channel@99 {
+				reg = <ADC5_SBUx>;
+				qcom,pre-scaling = <1 3>;
+				label = "chg_sbux";
+			};
+		};
+
+		pinctrl {
+			upd_pwr_en1_state: upd-pwr-en1-state {
+				pins = "gpio1";
+				function = "normal";
+
+				output-enable;
+				input-disable;
+				power-source = <0>;
+			};
+
+			lt9611_rst_pin: lt9611-rst-state {
+				pins = "gpio2";
+				function = "normal";
+
+				output-high;
+				input-disable;
+				power-source = <0>;
+			};
+
+			upd_pwr_en2_state: upd-pwr-en2-state {
+				pins = "gpio4";
+				function = "normal";
+
+				output-enable;
+				input-disable;
+				power-source = <0>;
+			};
+		};
+	};
+};
+
 &swr2 {
 	status = "okay";
 
@@ -1341,49 +1637,6 @@ right_spkr: speaker@0,2 {
 	};
 };
 
-&pm8350c_gpios {
-	ntn_0p9_en: ntn-0p9-en-state {
-		pins = "gpio2";
-		function = "normal";
-
-		bias-disable;
-		input-disable;
-		output-enable;
-		power-source = <0>;
-	};
-
-	ntn_1p8_en: ntn-1p8-en-state {
-		pins = "gpio3";
-		function = "normal";
-
-		bias-disable;
-		input-disable;
-		output-enable;
-		power-source = <0>;
-	};
-
-	upd_hub_rst_state: upd-hub-rst-state {
-		pins = "gpio4";
-		function = "normal";
-
-		bias-disable;
-		input-disable;
-		output-enable;
-		output-high;
-		power-source = <0>;
-	};
-
-	tc9563_resx_n: tc9563-resx-state {
-		pins = "gpio1";
-		function = "normal";
-
-		bias-disable;
-		input-disable;
-		output-enable;
-		power-source = <0>;
-	};
-};
-
 &tlmm {
 	gpio-reserved-ranges = <32 2>, /* ADSP */
 			       <48 4>; /* NFC */
@@ -1552,35 +1805,6 @@ &edp_hot_plug_det {
 	bias-disable;
 };
 
-&pm7250b_gpios {
-	upd_pwr_en1_state: upd-pwr-en1-state {
-		pins = "gpio1";
-		function = "normal";
-
-		output-enable;
-		input-disable;
-		power-source = <0>;
-	};
-
-	lt9611_rst_pin: lt9611-rst-state {
-		pins = "gpio2";
-		function = "normal";
-
-		output-high;
-		input-disable;
-		power-source = <0>;
-	};
-
-	upd_pwr_en2_state: upd-pwr-en2-state {
-		pins = "gpio4";
-		function = "normal";
-
-		output-enable;
-		input-disable;
-		power-source = <0>;
-	};
-};
-
 &sdc2_clk {
 	bias-disable;
 	drive-strength = <16>;

-- 
2.47.3

