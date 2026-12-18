From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:26 +0200
Subject: [PATCH v16 60/70] arm64: dts: qcom: msm8996: scale the CPU rail
 through the CPR3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-60-34de6f321794@oss.qualcomm.com>
References: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
In-Reply-To: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jordan Crouse <jordan@cosmicpenguin.net>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Oleksij Rempel <o.rempel@pengutronix.de>, 
 Jon Hunter <jonathanh@nvidia.com>, 
 Romain Gantois <romain.gantois@bootlin.com>, 
 Robert Marko <robimarko@gmail.com>, Bjorn Andersson <andersson@kernel.org>, 
 Lee Jones <lee@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Ulf Hansson <ulfh@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Ilia Lin <ilia.lin@kernel.org>, Harry Austen <hpausten@protonmail.com>, 
 Yassine Oudjana <y.oudjana@protonmail.com>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, mfd@lists.linux.dev, 
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=40576;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=Yq6FuTM1h0AgFQqK3SOWs/Xz29SnfAhvsrGrpGRBCNs=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb3DYQSJh0KXH4/YXpIXHwzVt79d1BW/9wnDZ
 +d0wbtq0oGJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9wwAKCRCLPIo+Aiko
 1aJoCACah0cbLxnej+63uwTrDTrZ3YPwax+lq4JTn6jnC73pFM5hZj2va0acOEo8wOmMVmKzCv5
 OZrZ4yLNidtehxmU0FQeGohyWoRv8WalSpBKoP7rlJrHrmWGOq56L5aPkjcxwyg0niBW1TFp67H
 5Xo6l9/4d0GO6FyNc7XC4k1xpPysbdC12coNawGOieaS/kMuCfAVVQiETMLLFc8Rwy4KrvRjoxK
 dhvRfY0JhPEy1/9jmXrk7VVC0Wt5Zt5yLUl8SJT7J7GUPd/Q1XSNATHgDYI1dtDBXy6yXdPv6vI
 nWjhD8znOF4HNnlLCPLFknSFXYVh81LrIIaEqjn7ofX6FKAn
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CPU rail stays at a fixed voltage whatever the CPU and fabric rates.
Several boards also pin VDD_APCC, the SAW-controlled PM8994 S11, to a
single voltage, db820c at 980 mV and the OnePlus 3 at 1140 mV, and the
MTP and the IFC6640 do not describe it at all.

Describe the CPU CPR3 controller with its fuses, the aging sensor one
included, the APCC global block and the levels shared by the clusters
and the CPU bus fabric. Make the CPU OPPs require the corner of their
frequency, attach the CPUs to their cluster domain and the CBF to the
fabric one with a table of the fabric rates, those above 1305.6 MHz
only on speed bins 0 and 3 as in the vendor tables, and hand VDD_APCC
to the CPR on all boards, with the range of the vendor configuration,
470 mV to 1140 mV in steps of at most 150 mV. Describe S11 with its SAW
on the MTP and the IFC6640.

The CPR can run each cluster from its LDO instead of straight from
VDD_APCC, so describe the two cluster LDOs as well, fed from VDD_APCC.

The aging sensor is measured on VDD_APCC, and in AUTO mode the FTS2
drops to PFM at light load, whose ripple swamps the result: on a db820c
24 measurements at 905 mV ranged from -6 to +26 in AUTO and from 7 to
10 with the regulator forced to PWM. Let the consumers of S11 switch it
between PWM (HPM) and AUTO.

MSM8996Pro has different CPR tables. Keep the CPR and the LDOs disabled
there and drop the CPU and fabric power domains, so it stays at the boot
voltage for now.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi       |  21 +-
 arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts       |  28 +
 arch/arm64/boot/dts/qcom/msm8996-mtp.dts           |  28 +
 .../boot/dts/qcom/msm8996-oneplus-common.dtsi      |  18 +-
 .../boot/dts/qcom/msm8996-sony-xperia-tone.dtsi    |  15 +
 .../arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi |  14 +
 arch/arm64/boot/dts/qcom/msm8996.dtsi              | 782 +++++++++++++++++++++
 arch/arm64/boot/dts/qcom/msm8996pro.dtsi           |  35 +
 8 files changed, 936 insertions(+), 5 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi b/arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi
index 4e7d29ebf5f4..7a06d567c2f2 100644
--- a/arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi
+++ b/arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi
@@ -199,6 +199,10 @@ &gpu {
 	status = "okay";
 };
 
+&apcc_cpr {
+	vdd-supply = <&vdd_apcc>;
+};
+
 &cpr3_gfx {
 	vdd-supply = <&vdd_gfx>;
 };
@@ -260,11 +264,19 @@ &mss_pil {
 	firmware-name = "qcom/apq8096/mba.mbn", "qcom/apq8096/modem.mbn";
 };
 
+&perfcl_ldo {
+	vin-supply = <&vdd_apcc>;
+};
+
 &pm8994_resin {
 	status = "okay";
 	linux,code = <KEY_VOLUMEDOWN>;
 };
 
+&pwrcl_ldo {
+	vin-supply = <&vdd_apcc>;
+};
+
 &tlmm {
 	gpio-line-names =
 		"[SPI0_DOUT]", /* GPIO_0, BLSP1_SPI_MOSI, LSEC pin 14 */
@@ -619,12 +631,15 @@ s9 {
 	s10 {
 		qcom,saw-slave;
 	};
-	s11 {
+	vdd_apcc: s11 {
 		qcom,saw-leader;
 		regulator-name = "VDD_APCC";
 		regulator-always-on;
-		regulator-min-microvolt = <980000>;
-		regulator-max-microvolt = <980000>;
+		regulator-min-microvolt = <470000>;
+		regulator-max-microvolt = <1140000>;
+		regulator-max-step-microvolt = <150000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
 	};
 };
 
diff --git a/arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts b/arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts
index 970177a3d8eb..a40984d26f9a 100644
--- a/arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts
+++ b/arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts
@@ -89,6 +89,10 @@ &blsp2_uart2 {
 	pinctrl-1 = <&blsp2_uart2_2pins_sleep>;
 };
 
+&apcc_cpr {
+	vdd-supply = <&vdd_apcc>;
+};
+
 &cpr3_gfx {
 	vdd-supply = <&vdd_gfx>;
 };
@@ -113,6 +117,14 @@ &mmcc {
 	vdd-gfx-supply = <&vdd_gfx>;
 };
 
+&perfcl_ldo {
+	vin-supply = <&vdd_apcc>;
+};
+
+&pwrcl_ldo {
+	vin-supply = <&vdd_apcc>;
+};
+
 &sdc2_state_on {
 	cd-pins {
 		pins = "gpio38";
@@ -132,6 +144,22 @@ cd-pins {
 	};
 };
 
+&pm8994_spmi_regulators {
+	qcom,saw-reg = <&saw3>;
+	vdd_s11-supply = <&vph_pwr>;
+
+	vdd_apcc: s11 {
+		qcom,saw-leader;
+		regulator-name = "VDD_APCC";
+		regulator-always-on;
+		regulator-min-microvolt = <470000>;
+		regulator-max-microvolt = <1140000>;
+		regulator-max-step-microvolt = <150000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
+	};
+};
+
 &pmi8994_spmi_regulators {
 	vdd_s2-supply = <&vph_pwr>;
 
diff --git a/arch/arm64/boot/dts/qcom/msm8996-mtp.dts b/arch/arm64/boot/dts/qcom/msm8996-mtp.dts
index 49a511a2b2ad..1136f497c906 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-mtp.dts
+++ b/arch/arm64/boot/dts/qcom/msm8996-mtp.dts
@@ -6,6 +6,7 @@
 /dts-v1/;
 
 #include "msm8996.dtsi"
+#include "pm8994.dtsi"
 #include "pmi8994.dtsi"
 #include <dt-bindings/regulator/qcom,spmi-regulator.h>
 
@@ -23,6 +24,10 @@ chosen {
 	};
 };
 
+&apcc_cpr {
+	vdd-supply = <&vdd_apcc>;
+};
+
 &blsp2_uart2 {
 	status = "okay";
 };
@@ -39,6 +44,25 @@ &cpr3_gfx {
 	vdd-supply = <&vdd_gfx>;
 };
 
+&perfcl_ldo {
+	vin-supply = <&vdd_apcc>;
+};
+
+&pm8994_spmi_regulators {
+	qcom,saw-reg = <&saw3>;
+
+	vdd_apcc: s11 {
+		qcom,saw-leader;
+		regulator-name = "VDD_APCC";
+		regulator-always-on;
+		regulator-min-microvolt = <470000>;
+		regulator-max-microvolt = <1140000>;
+		regulator-max-step-microvolt = <150000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
+	};
+};
+
 &pmi8994_spmi_regulators {
 	vdd_gfx: s2 {
 		regulator-name = "VDD_GFX";
@@ -48,3 +72,7 @@ vdd_gfx: s2 {
 					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
 	};
 };
+
+&pwrcl_ldo {
+	vin-supply = <&vdd_apcc>;
+};
diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
index c295b350034e..6a9009050d6d 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
@@ -164,6 +164,10 @@ &camss {
 	vdda-supply = <&vreg_l2a_1p25>;
 };
 
+&apcc_cpr {
+	vdd-supply = <&vdd_apcc>;
+};
+
 &cpr3_gfx {
 	vdd-supply = <&vdd_gfx>;
 };
@@ -227,6 +231,10 @@ &pcie_phy {
 	status = "okay";
 };
 
+&perfcl_ldo {
+	vin-supply = <&vdd_apcc>;
+};
+
 &pm8994_gpios {
 	bt_en_gpios: bt-en-gpios-state {
 		pins = "gpio19";
@@ -271,11 +279,13 @@ s10 {
 		qcom,saw-slave;
 	};
 
-	s11 {
+	vdd_apcc: s11 {
 		qcom,saw-leader;
-		regulator-min-microvolt = <1140000>;
+		regulator-min-microvolt = <470000>;
 		regulator-max-microvolt = <1140000>;
 		regulator-max-step-microvolt = <150000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
 		regulator-always-on;
 	};
 };
@@ -290,6 +300,10 @@ vdd_gfx: s2 {
 	};
 };
 
+&pwrcl_ldo {
+	vin-supply = <&vdd_apcc>;
+};
+
 &q6asmdai {
 	#address-cells = <1>;
 	#size-cells = <0>;
diff --git a/arch/arm64/boot/dts/qcom/msm8996-sony-xperia-tone.dtsi b/arch/arm64/boot/dts/qcom/msm8996-sony-xperia-tone.dtsi
index 0a78f45034ce..dcd9afb53568 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-sony-xperia-tone.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996-sony-xperia-tone.dtsi
@@ -187,6 +187,10 @@ &hsusb_phy1 {
 	status = "okay";
 };
 
+&apcc_cpr {
+	vdd-supply = <&pm8994_s11>;
+};
+
 &cpr3_gfx {
 	vdd-supply = <&vdd_gfx>;
 };
@@ -212,6 +216,10 @@ &pcie_phy {
 	status = "okay";
 };
 
+&perfcl_ldo {
+	vin-supply = <&pm8994_s11>;
+};
+
 &pm8994_gpios {
 	pinctrl-names = "default";
 	pinctrl-0 = <&pm8994_gpios_defaults>;
@@ -611,6 +619,9 @@ pm8994_s11: s11 {
 		regulator-always-on;
 		regulator-min-microvolt = <470000>;
 		regulator-max-microvolt = <1140000>;
+		regulator-max-step-microvolt = <150000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
 	};
 };
 
@@ -659,6 +670,10 @@ &pmi8994_wled {
 	status = "okay";
 };
 
+&pwrcl_ldo {
+	vin-supply = <&pm8994_s11>;
+};
+
 &rpm_requests {
 	regulators-0 {
 		compatible = "qcom,rpm-pm8994-regulators";
diff --git a/arch/arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi b/arch/arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi
index 65ffcf537005..f7b7b8303286 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi
@@ -232,6 +232,10 @@ bluetooth: bluetooth {
 	};
 };
 
+&apcc_cpr {
+	vdd-supply = <&vreg_apc_0p8>;
+};
+
 &cpr3_gfx {
 	vdd-supply = <&vdd_gfx>;
 };
@@ -297,6 +301,10 @@ &pcie_phy {
 	vdda-pll-supply = <&vreg_l12a_1p8>;
 };
 
+&perfcl_ldo {
+	vin-supply = <&vreg_apc_0p8>;
+};
+
 &pm8994_resin {
 	status = "okay";
 
@@ -338,6 +346,10 @@ led@3 {
 	};
 };
 
+&pwrcl_ldo {
+	vin-supply = <&vreg_apc_0p8>;
+};
+
 &slim_msm {
 	status = "okay";
 
@@ -666,6 +678,8 @@ vreg_apc_0p8: s11 {
 		regulator-min-microvolt = <470000>;
 		regulator-max-microvolt = <1140000>;
 		regulator-max-step-microvolt = <150000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
 		regulator-always-on;
 	};
 };
diff --git a/arch/arm64/boot/dts/qcom/msm8996.dtsi b/arch/arm64/boot/dts/qcom/msm8996.dtsi
index 161056122fc9..23aedd4f237d 100644
--- a/arch/arm64/boot/dts/qcom/msm8996.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996.dtsi
@@ -54,6 +54,8 @@ cpu0: cpu@0 {
 			clocks = <&kryocc 0>;
 			interconnects = <&cbf MASTER_CBF_M4M &cbf SLAVE_CBF_M4M>;
 			operating-points-v2 = <&cluster0_opp>;
+			power-domains = <&apcc_cpr 0>;
+			power-domain-names = "cpr";
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_0>;
 			l2_0: l2-cache {
@@ -73,6 +75,8 @@ cpu1: cpu@1 {
 			clocks = <&kryocc 0>;
 			interconnects = <&cbf MASTER_CBF_M4M &cbf SLAVE_CBF_M4M>;
 			operating-points-v2 = <&cluster0_opp>;
+			power-domains = <&apcc_cpr 0>;
+			power-domain-names = "cpr";
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_0>;
 		};
@@ -87,6 +91,8 @@ cpu2: cpu@100 {
 			clocks = <&kryocc 1>;
 			interconnects = <&cbf MASTER_CBF_M4M &cbf SLAVE_CBF_M4M>;
 			operating-points-v2 = <&cluster1_opp>;
+			power-domains = <&apcc_cpr 1>;
+			power-domain-names = "cpr";
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_1>;
 			l2_1: l2-cache {
@@ -106,6 +112,8 @@ cpu3: cpu@101 {
 			clocks = <&kryocc 1>;
 			interconnects = <&cbf MASTER_CBF_M4M &cbf SLAVE_CBF_M4M>;
 			operating-points-v2 = <&cluster1_opp>;
+			power-domains = <&apcc_cpr 1>;
+			power-domain-names = "cpr";
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_1>;
 		};
@@ -154,108 +162,126 @@ cluster0_opp: opp-table-cluster0 {
 		/* Nominal fmax for now */
 		opp-307200000 {
 			opp-hz = /bits/ 64 <307200000>;
+			required-opps = <&cpr3_cpu_opp1>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <307200>;
 		};
 		opp-422400000 {
 			opp-hz = /bits/ 64 <422400000>;
+			required-opps = <&cpr3_cpu_opp2>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <307200>;
 		};
 		opp-480000000 {
 			opp-hz = /bits/ 64 <480000000>;
+			required-opps = <&cpr3_cpu_opp3>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <307200>;
 		};
 		opp-556800000 {
 			opp-hz = /bits/ 64 <556800000>;
+			required-opps = <&cpr3_cpu_opp4>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <307200>;
 		};
 		opp-652800000 {
 			opp-hz = /bits/ 64 <652800000>;
+			required-opps = <&cpr3_cpu_opp5>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <384000>;
 		};
 		opp-729600000 {
 			opp-hz = /bits/ 64 <729600000>;
+			required-opps = <&cpr3_cpu_opp6>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <460800>;
 		};
 		opp-844800000 {
 			opp-hz = /bits/ 64 <844800000>;
+			required-opps = <&cpr3_cpu_opp7>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <537600>;
 		};
 		opp-960000000 {
 			opp-hz = /bits/ 64 <960000000>;
+			required-opps = <&cpr3_cpu_opp8>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <672000>;
 		};
 		opp-1036800000 {
 			opp-hz = /bits/ 64 <1036800000>;
+			required-opps = <&cpr3_cpu_opp9>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <672000>;
 		};
 		opp-1113600000 {
 			opp-hz = /bits/ 64 <1113600000>;
+			required-opps = <&cpr3_cpu_opp10>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <825600>;
 		};
 		opp-1190400000 {
 			opp-hz = /bits/ 64 <1190400000>;
+			required-opps = <&cpr3_cpu_opp11>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <825600>;
 		};
 		opp-1228800000 {
 			opp-hz = /bits/ 64 <1228800000>;
+			required-opps = <&cpr3_cpu_opp12>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <902400>;
 		};
 		opp-1324800000 {
 			opp-hz = /bits/ 64 <1324800000>;
+			required-opps = <&cpr3_cpu_opp13>;
 			opp-supported-hw = <0xd>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1056000>;
 		};
 		opp-1363200000 {
 			opp-hz = /bits/ 64 <1363200000>;
+			required-opps = <&cpr3_cpu_opp13>;
 			opp-supported-hw = <0x2>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1132800>;
 		};
 		opp-1401600000 {
 			opp-hz = /bits/ 64 <1401600000>;
+			required-opps = <&cpr3_cpu_opp14>;
 			opp-supported-hw = <0xd>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1132800>;
 		};
 		opp-1478400000 {
 			opp-hz = /bits/ 64 <1478400000>;
+			required-opps = <&cpr3_cpu_opp15>;
 			opp-supported-hw = <0x9>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1190400>;
 		};
 		opp-1497600000 {
 			opp-hz = /bits/ 64 <1497600000>;
+			required-opps = <&cpr3_cpu_opp15>;
 			opp-supported-hw = <0x04>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1305600>;
 		};
 		opp-1593600000 {
 			opp-hz = /bits/ 64 <1593600000>;
+			required-opps = <&cpr3_cpu_opp16>;
 			opp-supported-hw = <0x9>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1382400>;
@@ -270,162 +296,189 @@ cluster1_opp: opp-table-cluster1 {
 		/* Nominal fmax for now */
 		opp-307200000 {
 			opp-hz = /bits/ 64 <307200000>;
+			required-opps = <&cpr3_cpu_opp1>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <307200>;
 		};
 		opp-403200000 {
 			opp-hz = /bits/ 64 <403200000>;
+			required-opps = <&cpr3_cpu_opp2>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <307200>;
 		};
 		opp-480000000 {
 			opp-hz = /bits/ 64 <480000000>;
+			required-opps = <&cpr3_cpu_opp3>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <307200>;
 		};
 		opp-556800000 {
 			opp-hz = /bits/ 64 <556800000>;
+			required-opps = <&cpr3_cpu_opp4>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <307200>;
 		};
 		opp-652800000 {
 			opp-hz = /bits/ 64 <652800000>;
+			required-opps = <&cpr3_cpu_opp5>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <307200>;
 		};
 		opp-729600000 {
 			opp-hz = /bits/ 64 <729600000>;
+			required-opps = <&cpr3_cpu_opp6>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <307200>;
 		};
 		opp-806400000 {
 			opp-hz = /bits/ 64 <806400000>;
+			required-opps = <&cpr3_cpu_opp7>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <384000>;
 		};
 		opp-883200000 {
 			opp-hz = /bits/ 64 <883200000>;
+			required-opps = <&cpr3_cpu_opp8>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <460800>;
 		};
 		opp-940800000 {
 			opp-hz = /bits/ 64 <940800000>;
+			required-opps = <&cpr3_cpu_opp9>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <537600>;
 		};
 		opp-1036800000 {
 			opp-hz = /bits/ 64 <1036800000>;
+			required-opps = <&cpr3_cpu_opp10>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <595200>;
 		};
 		opp-1113600000 {
 			opp-hz = /bits/ 64 <1113600000>;
+			required-opps = <&cpr3_cpu_opp11>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <672000>;
 		};
 		opp-1190400000 {
 			opp-hz = /bits/ 64 <1190400000>;
+			required-opps = <&cpr3_cpu_opp12>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <672000>;
 		};
 		opp-1248000000 {
 			opp-hz = /bits/ 64 <1248000000>;
+			required-opps = <&cpr3_cpu_opp13>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <748800>;
 		};
 		opp-1324800000 {
 			opp-hz = /bits/ 64 <1324800000>;
+			required-opps = <&cpr3_cpu_opp14>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <825600>;
 		};
 		opp-1401600000 {
 			opp-hz = /bits/ 64 <1401600000>;
+			required-opps = <&cpr3_cpu_opp15>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <902400>;
 		};
 		opp-1478400000 {
 			opp-hz = /bits/ 64 <1478400000>;
+			required-opps = <&cpr3_cpu_opp16>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <979200>;
 		};
 		opp-1555200000 {
 			opp-hz = /bits/ 64 <1555200000>;
+			required-opps = <&cpr3_cpu_opp17>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1056000>;
 		};
 		opp-1632000000 {
 			opp-hz = /bits/ 64 <1632000000>;
+			required-opps = <&cpr3_cpu_opp18>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1190400>;
 		};
 		opp-1708800000 {
 			opp-hz = /bits/ 64 <1708800000>;
+			required-opps = <&cpr3_cpu_opp19>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1228800>;
 		};
 		opp-1785600000 {
 			opp-hz = /bits/ 64 <1785600000>;
+			required-opps = <&cpr3_cpu_opp20>;
 			opp-supported-hw = <0xf>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1305600>;
 		};
 		opp-1804800000 {
 			opp-hz = /bits/ 64 <1804800000>;
+			required-opps = <&cpr3_cpu_opp21>;
 			opp-supported-hw = <0xe>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1305600>;
 		};
 		opp-1824000000 {
 			opp-hz = /bits/ 64 <1824000000>;
+			required-opps = <&cpr3_cpu_opp21>;
 			opp-supported-hw = <0x1>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1382400>;
 		};
 		opp-1900800000 {
 			opp-hz = /bits/ 64 <1900800000>;
+			required-opps = <&cpr3_cpu_opp22>;
 			opp-supported-hw = <0x4>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1305600>;
 		};
 		opp-1920000000 {
 			opp-hz = /bits/ 64 <1920000000>;
+			required-opps = <&cpr3_cpu_opp22>;
 			opp-supported-hw = <0x1>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1459200>;
 		};
 		opp-1996800000 {
 			opp-hz = /bits/ 64 <1996800000>;
+			required-opps = <&cpr3_cpu_opp23>;
 			opp-supported-hw = <0x1>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1593600>;
 		};
 		opp-2073600000 {
 			opp-hz = /bits/ 64 <2073600000>;
+			required-opps = <&cpr3_cpu_opp24>;
 			opp-supported-hw = <0x1>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1593600>;
 		};
 		opp-2150400000 {
 			opp-hz = /bits/ 64 <2150400000>;
+			required-opps = <&cpr3_cpu_opp25>;
 			opp-supported-hw = <0x1>;
 			clock-latency-ns = <200000>;
 			opp-peak-kBps = <1593600>;
@@ -816,6 +869,316 @@ cpr_gfx_offset_voltage4: gfx-offset-voltage4@207 {
 				reg = <0x207 0x1>;
 				bits = <2 4>;
 			};
+
+			cpr_hmss_fuse_revision: hmss-fuse-revision@13e {
+				reg = <0x13e 0x1>;
+				bits = <3 3>;
+			};
+
+			cpr_hmss_partial_binning: hmss-partial-binning@13e {
+				reg = <0x13e 0x2>;
+				bits = <7 5>;
+			};
+
+			cpr_hmss_redundant: hmss-redundant@24f {
+				reg = <0x24f 0x1>;
+				bits = <5 3>;
+			};
+
+			cpr_hmss_aging_quot_diff: hmss-aging-quot-diff@221 {
+				reg = <0x221 0x2>;
+				bits = <6 6>;
+			};
+
+			cpr_hmss_quot1_pwrcl: hmss-quot1-pwrcl@21d {
+				reg = <0x21d 0x2>;
+				bits = <2 12>;
+			};
+
+			cpr_hmss_quot23_pwrcl: hmss-quot23-pwrcl@21b {
+				reg = <0x21b 0x3>;
+				bits = <6 12>;
+			};
+
+			cpr_hmss_quot4_pwrcl: hmss-quot4-pwrcl@21a {
+				reg = <0x21a 0x2>;
+				bits = <2 12>;
+			};
+
+			cpr_hmss_quot5_pwrcl: hmss-quot5-pwrcl@218 {
+				reg = <0x218 0x3>;
+				bits = <6 12>;
+			};
+
+			cpr_hmss_qoff3_pwrcl: hmss-qoff3-pwrcl@220 {
+				reg = <0x220 0x2>;
+				bits = <6 8>;
+			};
+
+			cpr_hmss_qoff4_pwrcl: hmss-qoff4-pwrcl@21f {
+				reg = <0x21f 0x2>;
+				bits = <6 8>;
+			};
+
+			cpr_hmss_qoff5_pwrcl: hmss-qoff5-pwrcl@21e {
+				reg = <0x21e 0x2>;
+				bits = <6 8>;
+			};
+
+			cpr_hmss_ivolt1_pwrcl: hmss-ivolt1-pwrcl@218 {
+				reg = <0x218 0x1>;
+				bits = <0 6>;
+			};
+
+			cpr_hmss_ivolt23_pwrcl: hmss-ivolt23-pwrcl@217 {
+				reg = <0x217 0x1>;
+				bits = <2 6>;
+			};
+
+			cpr_hmss_ivolt4_pwrcl: hmss-ivolt4-pwrcl@216 {
+				reg = <0x216 0x2>;
+				bits = <4 6>;
+			};
+
+			cpr_hmss_ivolt5_pwrcl: hmss-ivolt5-pwrcl@215 {
+				reg = <0x215 0x2>;
+				bits = <6 6>;
+			};
+
+			cpr_hmss_rosel13_pwrcl: hmss-rosel13-pwrcl@214 {
+				reg = <0x214 0x2>;
+				bits = <6 4>;
+			};
+
+			cpr_hmss_rosel4_pwrcl: hmss-rosel4-pwrcl@214 {
+				reg = <0x214 0x1>;
+				bits = <2 4>;
+			};
+
+			cpr_hmss_rosel5_pwrcl: hmss-rosel5-pwrcl@213 {
+				reg = <0x213 0x2>;
+				bits = <6 4>;
+			};
+
+			cpr_hmss_quot1_perfcl: hmss-quot1-perfcl@20f {
+				reg = <0x20f 0x2>;
+				bits = <2 12>;
+			};
+
+			cpr_hmss_quot23_perfcl: hmss-quot23-perfcl@20d {
+				reg = <0x20d 0x3>;
+				bits = <6 12>;
+			};
+
+			cpr_hmss_quot4_perfcl: hmss-quot4-perfcl@20c {
+				reg = <0x20c 0x2>;
+				bits = <2 12>;
+			};
+
+			cpr_hmss_quot5_perfcl: hmss-quot5-perfcl@20a {
+				reg = <0x20a 0x3>;
+				bits = <6 12>;
+			};
+
+			cpr_hmss_qoff3_perfcl: hmss-qoff3-perfcl@212 {
+				reg = <0x212 0x2>;
+				bits = <6 8>;
+			};
+
+			cpr_hmss_qoff4_perfcl: hmss-qoff4-perfcl@211 {
+				reg = <0x211 0x2>;
+				bits = <6 8>;
+			};
+
+			cpr_hmss_qoff5_perfcl: hmss-qoff5-perfcl@210 {
+				reg = <0x210 0x2>;
+				bits = <6 8>;
+			};
+
+			cpr_hmss_ivolt1_perfcl: hmss-ivolt1-perfcl@20a {
+				reg = <0x20a 0x1>;
+				bits = <0 6>;
+			};
+
+			cpr_hmss_ivolt23_perfcl: hmss-ivolt23-perfcl@209 {
+				reg = <0x209 0x1>;
+				bits = <2 6>;
+			};
+
+			cpr_hmss_ivolt4_perfcl: hmss-ivolt4-perfcl@208 {
+				reg = <0x208 0x2>;
+				bits = <4 6>;
+			};
+
+			cpr_hmss_ivolt5_perfcl: hmss-ivolt5-perfcl@207 {
+				reg = <0x207 0x2>;
+				bits = <6 6>;
+			};
+
+			cpr_hmss_rosel13_perfcl: hmss-rosel13-perfcl@206 {
+				reg = <0x206 0x2>;
+				bits = <6 4>;
+			};
+
+			cpr_hmss_rosel4_perfcl: hmss-rosel4-perfcl@206 {
+				reg = <0x206 0x1>;
+				bits = <2 4>;
+			};
+
+			cpr_hmss_rosel5_perfcl: hmss-rosel5-perfcl@205 {
+				reg = <0x205 0x2>;
+				bits = <6 4>;
+			};
+
+			cpr_hmss_quot1_pwrcl_redun: hmss-quot1-pwrcl-redun@26c {
+				reg = <0x26c 0x2>;
+				bits = <4 12>;
+			};
+
+			cpr_hmss_quot23_pwrcl_redun: hmss-quot23-pwrcl-redun@26b {
+				reg = <0x26b 0x2>;
+				bits = <0 12>;
+			};
+
+			cpr_hmss_quot4_pwrcl_redun: hmss-quot4-pwrcl-redun@269 {
+				reg = <0x269 0x2>;
+				bits = <4 12>;
+			};
+
+			cpr_hmss_quot5_pwrcl_redun: hmss-quot5-pwrcl-redun@268 {
+				reg = <0x268 0x2>;
+				bits = <0 12>;
+			};
+
+			cpr_hmss_qoff3_pwrcl_redun: hmss-qoff3-pwrcl-redun@221 {
+				reg = <0x221 0x2>;
+				bits = <3 8>;
+			};
+
+			cpr_hmss_qoff4_pwrcl_redun: hmss-qoff4-pwrcl-redun@26f {
+				reg = <0x26f 0x1>;
+				bits = <0 8>;
+			};
+
+			cpr_hmss_qoff5_pwrcl_redun: hmss-qoff5-pwrcl-redun@26e {
+				reg = <0x26e 0x1>;
+				bits = <0 8>;
+			};
+
+			cpr_hmss_ivolt1_pwrcl_redun: hmss-ivolt1-pwrcl-redun@267 {
+				reg = <0x267 0x1>;
+				bits = <2 6>;
+			};
+
+			cpr_hmss_ivolt23_pwrcl_redun: hmss-ivolt23-pwrcl-redun@266 {
+				reg = <0x266 0x2>;
+				bits = <4 6>;
+			};
+
+			cpr_hmss_ivolt4_pwrcl_redun: hmss-ivolt4-pwrcl-redun@265 {
+				reg = <0x265 0x2>;
+				bits = <6 6>;
+			};
+
+			cpr_hmss_ivolt5_pwrcl_redun: hmss-ivolt5-pwrcl-redun@265 {
+				reg = <0x265 0x1>;
+				bits = <0 6>;
+			};
+
+			cpr_hmss_rosel1_pwrcl_redun: hmss-rosel1-pwrcl-redun@264 {
+				reg = <0x264 0x1>;
+				bits = <4 4>;
+			};
+
+			cpr_hmss_rosel23_pwrcl_redun: hmss-rosel23-pwrcl-redun@264 {
+				reg = <0x264 0x1>;
+				bits = <0 4>;
+			};
+
+			cpr_hmss_rosel4_pwrcl_redun: hmss-rosel4-pwrcl-redun@263 {
+				reg = <0x263 0x1>;
+				bits = <4 4>;
+			};
+
+			cpr_hmss_rosel5_pwrcl_redun: hmss-rosel5-pwrcl-redun@263 {
+				reg = <0x263 0x1>;
+				bits = <0 4>;
+			};
+
+			cpr_hmss_quot1_perfcl_redun: hmss-quot1-perfcl-redun@25e {
+				reg = <0x25e 0x2>;
+				bits = <4 12>;
+			};
+
+			cpr_hmss_quot23_perfcl_redun: hmss-quot23-perfcl-redun@25d {
+				reg = <0x25d 0x2>;
+				bits = <0 12>;
+			};
+
+			cpr_hmss_quot4_perfcl_redun: hmss-quot4-perfcl-redun@25b {
+				reg = <0x25b 0x2>;
+				bits = <4 12>;
+			};
+
+			cpr_hmss_quot5_perfcl_redun: hmss-quot5-perfcl-redun@25a {
+				reg = <0x25a 0x2>;
+				bits = <0 12>;
+			};
+
+			cpr_hmss_qoff3_perfcl_redun: hmss-qoff3-perfcl-redun@262 {
+				reg = <0x262 0x1>;
+				bits = <0 8>;
+			};
+
+			cpr_hmss_qoff4_perfcl_redun: hmss-qoff4-perfcl-redun@261 {
+				reg = <0x261 0x1>;
+				bits = <0 8>;
+			};
+
+			cpr_hmss_qoff5_perfcl_redun: hmss-qoff5-perfcl-redun@260 {
+				reg = <0x260 0x1>;
+				bits = <0 8>;
+			};
+
+			cpr_hmss_ivolt1_perfcl_redun: hmss-ivolt1-perfcl-redun@259 {
+				reg = <0x259 0x1>;
+				bits = <2 6>;
+			};
+
+			cpr_hmss_ivolt23_perfcl_redun: hmss-ivolt23-perfcl-redun@258 {
+				reg = <0x258 0x2>;
+				bits = <4 6>;
+			};
+
+			cpr_hmss_ivolt4_perfcl_redun: hmss-ivolt4-perfcl-redun@257 {
+				reg = <0x257 0x2>;
+				bits = <6 6>;
+			};
+
+			cpr_hmss_ivolt5_perfcl_redun: hmss-ivolt5-perfcl-redun@257 {
+				reg = <0x257 0x1>;
+				bits = <0 6>;
+			};
+
+			cpr_hmss_rosel1_perfcl_redun: hmss-rosel1-perfcl-redun@256 {
+				reg = <0x256 0x1>;
+				bits = <4 4>;
+			};
+
+			cpr_hmss_rosel23_perfcl_redun: hmss-rosel23-perfcl-redun@256 {
+				reg = <0x256 0x1>;
+				bits = <0 4>;
+			};
+
+			cpr_hmss_rosel4_perfcl_redun: hmss-rosel4-perfcl-redun@255 {
+				reg = <0x255 0x1>;
+				bits = <4 4>;
+			};
+
+			cpr_hmss_rosel5_perfcl_redun: hmss-rosel5-perfcl-redun@255 {
+				reg = <0x255 0x1>;
+				bits = <0 4>;
+			};
 		};
 
 		rng: rng@83000 {
@@ -3923,6 +4286,304 @@ frame@98c0000 {
 			};
 		};
 
+		pwrcl_ldo: regulator@99a2000 {
+			compatible = "qcom,msm8996-kryo-ldo";
+			reg = <0x099a2000 0x1000>;
+			regulator-name = "pwrcl_ldo";
+			regulator-min-microvolt = <468197>;
+			regulator-max-microvolt = <892467>;
+			regulator-allow-bypass;
+		};
+
+		perfcl_ldo: regulator@99d2000 {
+			compatible = "qcom,msm8996-kryo-ldo";
+			reg = <0x099d2000 0x1000>;
+			regulator-name = "perfcl_ldo";
+			regulator-min-microvolt = <468197>;
+			regulator-max-microvolt = <892467>;
+			regulator-allow-bypass;
+		};
+
+		apcc_glb: syscon@99e0000 {
+			compatible = "qcom,msm8996-apcc-glb", "syscon";
+			reg = <0x099e0000 0x1000>;
+		};
+
+		apcc_cpr: power-controller@99e8000 {
+			compatible = "qcom,msm8996-cpr3-cpu";
+			reg = <0x099e8000 0x4000>;
+			interrupts = <GIC_SPI 48 IRQ_TYPE_EDGE_RISING>;
+			clocks = <&gcc GCC_HMSS_RBCPR_CLK>;
+			clock-names = "core";
+			#power-domain-cells = <1>;
+			operating-points-v2 = <&cpr3_cpu_opp_table>;
+
+			acc-syscon = <&apcc_glb>;
+			pwrcl-ldo-supply = <&pwrcl_ldo>;
+			perfcl-ldo-supply = <&perfcl_ldo>;
+
+			nvmem-cells = <&speedbin_efuse>,
+				      <&cpr_hmss_fuse_revision>,
+				      <&cpr_limitation>,
+				      <&cpr_hmss_partial_binning>,
+				      <&cpr_hmss_redundant>,
+				      <&cpr_hmss_quot1_pwrcl>,
+				      <&cpr_hmss_quot23_pwrcl>,
+				      <&cpr_hmss_quot23_pwrcl>,
+				      <&cpr_hmss_quot4_pwrcl>,
+				      <&cpr_hmss_quot5_pwrcl>,
+				      <&cpr_hmss_qoff3_pwrcl>,
+				      <&cpr_hmss_qoff4_pwrcl>,
+				      <&cpr_hmss_qoff5_pwrcl>,
+				      <&cpr_hmss_ivolt1_pwrcl>,
+				      <&cpr_hmss_ivolt23_pwrcl>,
+				      <&cpr_hmss_ivolt23_pwrcl>,
+				      <&cpr_hmss_ivolt4_pwrcl>,
+				      <&cpr_hmss_ivolt5_pwrcl>,
+				      <&cpr_hmss_rosel13_pwrcl>,
+				      <&cpr_hmss_rosel13_pwrcl>,
+				      <&cpr_hmss_rosel13_pwrcl>,
+				      <&cpr_hmss_rosel4_pwrcl>,
+				      <&cpr_hmss_rosel5_pwrcl>,
+				      <&cpr_hmss_quot1_perfcl>,
+				      <&cpr_hmss_quot23_perfcl>,
+				      <&cpr_hmss_quot23_perfcl>,
+				      <&cpr_hmss_quot4_perfcl>,
+				      <&cpr_hmss_quot5_perfcl>,
+				      <&cpr_hmss_qoff3_perfcl>,
+				      <&cpr_hmss_qoff4_perfcl>,
+				      <&cpr_hmss_qoff5_perfcl>,
+				      <&cpr_hmss_ivolt1_perfcl>,
+				      <&cpr_hmss_ivolt23_perfcl>,
+				      <&cpr_hmss_ivolt23_perfcl>,
+				      <&cpr_hmss_ivolt4_perfcl>,
+				      <&cpr_hmss_ivolt5_perfcl>,
+				      <&cpr_hmss_rosel13_perfcl>,
+				      <&cpr_hmss_rosel13_perfcl>,
+				      <&cpr_hmss_rosel13_perfcl>,
+				      <&cpr_hmss_rosel4_perfcl>,
+				      <&cpr_hmss_rosel5_perfcl>,
+				      <&cpr_hmss_quot1_pwrcl_redun>,
+				      <&cpr_hmss_quot23_pwrcl_redun>,
+				      <&cpr_hmss_quot23_pwrcl_redun>,
+				      <&cpr_hmss_quot4_pwrcl_redun>,
+				      <&cpr_hmss_quot5_pwrcl_redun>,
+				      <&cpr_hmss_qoff3_pwrcl_redun>,
+				      <&cpr_hmss_qoff4_pwrcl_redun>,
+				      <&cpr_hmss_qoff5_pwrcl_redun>,
+				      <&cpr_hmss_ivolt1_pwrcl_redun>,
+				      <&cpr_hmss_ivolt23_pwrcl_redun>,
+				      <&cpr_hmss_ivolt23_pwrcl_redun>,
+				      <&cpr_hmss_ivolt4_pwrcl_redun>,
+				      <&cpr_hmss_ivolt5_pwrcl_redun>,
+				      <&cpr_hmss_rosel1_pwrcl_redun>,
+				      <&cpr_hmss_rosel23_pwrcl_redun>,
+				      <&cpr_hmss_rosel23_pwrcl_redun>,
+				      <&cpr_hmss_rosel4_pwrcl_redun>,
+				      <&cpr_hmss_rosel5_pwrcl_redun>,
+				      <&cpr_hmss_quot1_perfcl_redun>,
+				      <&cpr_hmss_quot23_perfcl_redun>,
+				      <&cpr_hmss_quot23_perfcl_redun>,
+				      <&cpr_hmss_quot4_perfcl_redun>,
+				      <&cpr_hmss_quot5_perfcl_redun>,
+				      <&cpr_hmss_qoff3_perfcl_redun>,
+				      <&cpr_hmss_qoff4_perfcl_redun>,
+				      <&cpr_hmss_qoff5_perfcl_redun>,
+				      <&cpr_hmss_ivolt1_perfcl_redun>,
+				      <&cpr_hmss_ivolt23_perfcl_redun>,
+				      <&cpr_hmss_ivolt23_perfcl_redun>,
+				      <&cpr_hmss_ivolt4_perfcl_redun>,
+				      <&cpr_hmss_ivolt5_perfcl_redun>,
+				      <&cpr_hmss_rosel1_perfcl_redun>,
+				      <&cpr_hmss_rosel23_perfcl_redun>,
+				      <&cpr_hmss_rosel23_perfcl_redun>,
+				      <&cpr_hmss_rosel4_perfcl_redun>,
+				      <&cpr_hmss_rosel5_perfcl_redun>,
+				      <&cpr_hmss_aging_quot_diff>;
+			nvmem-cell-names = "cpr_speed_bin",
+					   "cpr_fuse_revision",
+					   "cpr_limitation",
+					   "cpr_partial_binning",
+					   "cpr_redundant",
+					   "cpr0_quotient1",
+					   "cpr0_quotient2",
+					   "cpr0_quotient3",
+					   "cpr0_quotient4",
+					   "cpr0_quotient5",
+					   "cpr0_quotient_offset3",
+					   "cpr0_quotient_offset4",
+					   "cpr0_quotient_offset5",
+					   "cpr0_init_voltage1",
+					   "cpr0_init_voltage2",
+					   "cpr0_init_voltage3",
+					   "cpr0_init_voltage4",
+					   "cpr0_init_voltage5",
+					   "cpr0_ring_osc1",
+					   "cpr0_ring_osc2",
+					   "cpr0_ring_osc3",
+					   "cpr0_ring_osc4",
+					   "cpr0_ring_osc5",
+					   "cpr1_quotient1",
+					   "cpr1_quotient2",
+					   "cpr1_quotient3",
+					   "cpr1_quotient4",
+					   "cpr1_quotient5",
+					   "cpr1_quotient_offset3",
+					   "cpr1_quotient_offset4",
+					   "cpr1_quotient_offset5",
+					   "cpr1_init_voltage1",
+					   "cpr1_init_voltage2",
+					   "cpr1_init_voltage3",
+					   "cpr1_init_voltage4",
+					   "cpr1_init_voltage5",
+					   "cpr1_ring_osc1",
+					   "cpr1_ring_osc2",
+					   "cpr1_ring_osc3",
+					   "cpr1_ring_osc4",
+					   "cpr1_ring_osc5",
+					   "cpr0_quotient1_redun",
+					   "cpr0_quotient2_redun",
+					   "cpr0_quotient3_redun",
+					   "cpr0_quotient4_redun",
+					   "cpr0_quotient5_redun",
+					   "cpr0_quotient_offset3_redun",
+					   "cpr0_quotient_offset4_redun",
+					   "cpr0_quotient_offset5_redun",
+					   "cpr0_init_voltage1_redun",
+					   "cpr0_init_voltage2_redun",
+					   "cpr0_init_voltage3_redun",
+					   "cpr0_init_voltage4_redun",
+					   "cpr0_init_voltage5_redun",
+					   "cpr0_ring_osc1_redun",
+					   "cpr0_ring_osc2_redun",
+					   "cpr0_ring_osc3_redun",
+					   "cpr0_ring_osc4_redun",
+					   "cpr0_ring_osc5_redun",
+					   "cpr1_quotient1_redun",
+					   "cpr1_quotient2_redun",
+					   "cpr1_quotient3_redun",
+					   "cpr1_quotient4_redun",
+					   "cpr1_quotient5_redun",
+					   "cpr1_quotient_offset3_redun",
+					   "cpr1_quotient_offset4_redun",
+					   "cpr1_quotient_offset5_redun",
+					   "cpr1_init_voltage1_redun",
+					   "cpr1_init_voltage2_redun",
+					   "cpr1_init_voltage3_redun",
+					   "cpr1_init_voltage4_redun",
+					   "cpr1_init_voltage5_redun",
+					   "cpr1_ring_osc1_redun",
+					   "cpr1_ring_osc2_redun",
+					   "cpr1_ring_osc3_redun",
+					   "cpr1_ring_osc4_redun",
+					   "cpr1_ring_osc5_redun",
+					   "cpr_aging_quot_diff";
+
+			cpr3_cpu_opp_table: opp-table-cpr {
+				compatible = "operating-points-v2";
+
+				cpr3_cpu_opp1: opp1 {
+					opp-level = <1>;
+				};
+
+				cpr3_cpu_opp2: opp2 {
+					opp-level = <2>;
+				};
+
+				cpr3_cpu_opp3: opp3 {
+					opp-level = <3>;
+				};
+
+				cpr3_cpu_opp4: opp4 {
+					opp-level = <4>;
+				};
+
+				cpr3_cpu_opp5: opp5 {
+					opp-level = <5>;
+				};
+
+				cpr3_cpu_opp6: opp6 {
+					opp-level = <6>;
+				};
+
+				cpr3_cpu_opp7: opp7 {
+					opp-level = <7>;
+				};
+
+				cpr3_cpu_opp8: opp8 {
+					opp-level = <8>;
+				};
+
+				cpr3_cpu_opp9: opp9 {
+					opp-level = <9>;
+				};
+
+				cpr3_cpu_opp10: opp10 {
+					opp-level = <10>;
+				};
+
+				cpr3_cpu_opp11: opp11 {
+					opp-level = <11>;
+				};
+
+				cpr3_cpu_opp12: opp12 {
+					opp-level = <12>;
+				};
+
+				cpr3_cpu_opp13: opp13 {
+					opp-level = <13>;
+				};
+
+				cpr3_cpu_opp14: opp14 {
+					opp-level = <14>;
+				};
+
+				cpr3_cpu_opp15: opp15 {
+					opp-level = <15>;
+				};
+
+				cpr3_cpu_opp16: opp16 {
+					opp-level = <16>;
+				};
+
+				cpr3_cpu_opp17: opp17 {
+					opp-level = <17>;
+				};
+
+				cpr3_cpu_opp18: opp18 {
+					opp-level = <18>;
+				};
+
+				cpr3_cpu_opp19: opp19 {
+					opp-level = <19>;
+				};
+
+				cpr3_cpu_opp20: opp20 {
+					opp-level = <20>;
+				};
+
+				cpr3_cpu_opp21: opp21 {
+					opp-level = <21>;
+				};
+
+				cpr3_cpu_opp22: opp22 {
+					opp-level = <22>;
+				};
+
+				cpr3_cpu_opp23: opp23 {
+					opp-level = <23>;
+				};
+
+				cpr3_cpu_opp24: opp24 {
+					opp-level = <24>;
+				};
+
+				cpr3_cpu_opp25: opp25 {
+					opp-level = <25>;
+				};
+			};
+		};
+
 		saw3: syscon@9a10000 {
 			compatible = "qcom,msm8996-saw3-cbf", "syscon";
 			reg = <0x09a10000 0x1000>;
@@ -3934,6 +4595,127 @@ cbf: clock-controller@9a11000 {
 			clocks = <&rpmcc RPM_SMD_XO_A_CLK_SRC>, <&apcs_glb>;
 			#clock-cells = <0>;
 			#interconnect-cells = <1>;
+			power-domains = <&apcc_cpr 2>;
+			nvmem-cells = <&speedbin_efuse>;
+			operating-points-v2 = <&cbf_opp_table>;
+
+			cbf_opp_table: opp-table {
+				compatible = "operating-points-v2";
+
+				opp-307200000 {
+					opp-hz = /bits/ 64 <307200000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp1>;
+				};
+
+				opp-384000000 {
+					opp-hz = /bits/ 64 <384000000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp2>;
+				};
+
+				opp-460800000 {
+					opp-hz = /bits/ 64 <460800000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp3>;
+				};
+
+				opp-537600000 {
+					opp-hz = /bits/ 64 <537600000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp4>;
+				};
+
+				opp-595200000 {
+					opp-hz = /bits/ 64 <595200000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp5>;
+				};
+
+				opp-672000000 {
+					opp-hz = /bits/ 64 <672000000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp6>;
+				};
+
+				opp-748800000 {
+					opp-hz = /bits/ 64 <748800000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp7>;
+				};
+
+				opp-825600000 {
+					opp-hz = /bits/ 64 <825600000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp8>;
+				};
+
+				opp-902400000 {
+					opp-hz = /bits/ 64 <902400000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp9>;
+				};
+
+				opp-979200000 {
+					opp-hz = /bits/ 64 <979200000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp10>;
+				};
+
+				opp-1056000000 {
+					opp-hz = /bits/ 64 <1056000000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp11>;
+				};
+
+				opp-1132800000 {
+					opp-hz = /bits/ 64 <1132800000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp12>;
+				};
+
+				opp-1190400000 {
+					opp-hz = /bits/ 64 <1190400000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp13>;
+				};
+
+				opp-1228800000 {
+					opp-hz = /bits/ 64 <1228800000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp14>;
+				};
+
+				opp-1305600000 {
+					opp-hz = /bits/ 64 <1305600000>;
+					opp-supported-hw = <0xf>;
+					required-opps = <&cpr3_cpu_opp15>;
+				};
+
+				opp-1382400000 {
+					opp-hz = /bits/ 64 <1382400000>;
+					opp-supported-hw = <0x9>;
+					required-opps = <&cpr3_cpu_opp16>;
+				};
+
+				opp-1459200000 {
+					opp-hz = /bits/ 64 <1459200000>;
+					opp-supported-hw = <0x9>;
+					required-opps = <&cpr3_cpu_opp17>;
+				};
+
+				opp-1536000000 {
+					opp-hz = /bits/ 64 <1536000000>;
+					opp-supported-hw = <0x9>;
+					required-opps = <&cpr3_cpu_opp18>;
+				};
+
+				opp-1593600000 {
+					opp-hz = /bits/ 64 <1593600000>;
+					opp-supported-hw = <0x9>;
+					required-opps = <&cpr3_cpu_opp19>;
+				};
+			};
 		};
 
 		intc: interrupt-controller@9bc0000 {
diff --git a/arch/arm64/boot/dts/qcom/msm8996pro.dtsi b/arch/arm64/boot/dts/qcom/msm8996pro.dtsi
index cc4aa38aca57..fd3af250c4de 100644
--- a/arch/arm64/boot/dts/qcom/msm8996pro.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996pro.dtsi
@@ -342,8 +342,35 @@ opp-560000000 {
 	/* The rest is inherited from msm8996 */
 };
 
+&apcc_cpr {
+	status = "disabled";
+};
+
 &cbf {
 	compatible = "qcom,msm8996pro-cbf";
+	/delete-property/ power-domains;
+	/delete-property/ operating-points-v2;
+	/delete-node/ opp-table;
+};
+
+&cpu0 {
+	/delete-property/ power-domains;
+	/delete-property/ power-domain-names;
+};
+
+&cpu1 {
+	/delete-property/ power-domains;
+	/delete-property/ power-domain-names;
+};
+
+&cpu2 {
+	/delete-property/ power-domains;
+	/delete-property/ power-domain-names;
+};
+
+&cpu3 {
+	/delete-property/ power-domains;
+	/delete-property/ power-domain-names;
 };
 
 &cpr3_gfx {
@@ -381,6 +408,14 @@ &kryocc {
 	compatible = "qcom,msm8996pro-apcc", "qcom,msm8996-apcc";
 };
 
+&perfcl_ldo {
+	status = "disabled";
+};
+
+&pwrcl_ldo {
+	status = "disabled";
+};
+
 &qfprom {
 	gpu_speed_bin: gpu-speed-bin@13f {
 		reg = <0x13f 0x1>;

-- 
2.47.3

