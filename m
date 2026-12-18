From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:25 +0200
Subject: [PATCH v16 59/70] arm64: dts: qcom: msm8996: Add and wire the GFX
 CPR3 node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-59-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=16056;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=xs8nsyeaTpGBNd4V8+GWej/GENKUhpzzHSIvOlriCxE=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7bq3sOWRxQWJ8xp6cjWKuO0jpt7bibnmrApDpIRkZJhg
 vLe5/U7GY1ZGBi5GGTFFFl8ClqmxmxKDvuwY2o9zCBWJpApDFycAjCRyq/s/5Rq5v479+L6PukE
 hyeGae4rMh8xFyi3+rdwvX03e+Ilg3XuZdtd/X/vPnfw7P3AGuHFl9XetV+9aWogtjX+b+NBxgl
 9QhmsJS5f9i6SLWnyK8iMs4/6UHHyruDZS7tCpcusNS95eFeZZR/n2vD3faTQRYFfNfEyRYEPD5
 kuzeefFnN7f05JanzhhWOuJbWLPv1I4n/H7nO0x/qO0v2D4XKtLLwq9tnp09I/HunkYr/qb5LM+
 35B+9/m+8LxblJCdQ9sUyOmnhSS2rL7yLxdlRu/hk7KdDF5KadVxJm+bfIioegMA4u7Bq1XV1mu
 ec7cV36RJ+pivcfXvaea2izztt80kM9qjXt5cfccS25bAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Nothing scales the GPU rail with the GPU frequency, so each board copes
on its own: db820c runs VDD_GFX at a fixed conservative voltage and Sony
Tone pins it at 1015 mV always-on "to avoid random crashes" - a
workaround for exactly the missing CPR management.

Describe the GFX CPR3 instance -- the controller, the mem-acc selector
in the TCSR, the fuse cells carrying the MMSS fusing revision (row 39
bits 48-50, next to the HMSS one), the per-corner initial voltages and
the aging and closed-loop offset fuses, and the corner OPP table (seven
driving corners over four fuse corners) -- and wire the GPU to it: the
GX power domain plus the CPR and MX performance domains, with the
per-frequency corner votes in the GPU OPP table. The MX votes follow the
per-frequency pairing used by the vendor kernel, translated to the
rpmpd opp-levels (which are the raw RPM corner values, one below the
vendor DT's 1-based corner constants).

The CPR driver only has the v3.1 tables and refuses MSM8996 v3.0, so on
such a part the GPU no longer probes, and with it the display, which msm
binds together with the GPU.

MSM8996pro shares the fuse layout but uses its own compatible (different
reference voltages and fusing-revision adjustments), its own speed-bin
fuse, and one extra corner for the 652.8 MHz frequency.

The CPR must own the rail it votes for, so hand VDD_GFX to it on every
board in the same change: widen the regulator ranges to cover the corner
voltages (520 mV floor; Tone loses its pin and always-on) and raise
natrium's ceiling to the 8996pro top corner of 1.065 V, as scorpio
already does. IFC6640 enables the GPU but never described the rail;
give it the PMI8994 S2 description of db820c and hook it to the GPU
GDSC. The MTP did not describe the PMI8994 at all; add it with the same
S2.

The GFX CPR forces the rail to PWM while it measures the aging sensor,
as the vendor driver does: in AUTO the regulator drops to PFM at light
load and the ripple swamps the reading. Let the consumers of the rail
switch it between PWM (HPM) and AUTO.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi       |  11 +-
 arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts       |  21 ++++
 arch/arm64/boot/dts/qcom/msm8996-mtp.dts           |  16 +++
 .../boot/dts/qcom/msm8996-oneplus-common.dtsi      |   9 +-
 .../boot/dts/qcom/msm8996-sony-xperia-tone.dtsi    |  11 +-
 .../arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi |   7 ++
 arch/arm64/boot/dts/qcom/msm8996.dtsi              | 123 ++++++++++++++++++++-
 .../boot/dts/qcom/msm8996pro-xiaomi-natrium.dts    |   4 +
 arch/arm64/boot/dts/qcom/msm8996pro.dtsi           |  32 ++++++
 9 files changed, 227 insertions(+), 7 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi b/arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi
index ad435a13ba24..4e7d29ebf5f4 100644
--- a/arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi
+++ b/arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi
@@ -10,6 +10,7 @@
 #include <dt-bindings/gpio/gpio.h>
 #include <dt-bindings/leds/common.h>
 #include <dt-bindings/pinctrl/qcom,pmic-gpio.h>
+#include <dt-bindings/regulator/qcom,spmi-regulator.h>
 #include <dt-bindings/sound/qcom,q6afe.h>
 #include <dt-bindings/sound/qcom,q6asm.h>
 #include <dt-bindings/sound/qcom,wcd9335.h>
@@ -198,6 +199,10 @@ &gpu {
 	status = "okay";
 };
 
+&cpr3_gfx {
+	vdd-supply = <&vdd_gfx>;
+};
+
 &gpu_zap_shader {
 	firmware-name = "qcom/apq8096/a530_zap.mbn";
 };
@@ -708,8 +713,10 @@ &pmi8994_spmi_regulators {
 
 	vdd_gfx: s2 {
 		regulator-name = "VDD_GFX";
-		regulator-min-microvolt = <980000>;
-		regulator-max-microvolt = <980000>;
+		regulator-min-microvolt = <520000>;
+		regulator-max-microvolt = <1015000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
 	};
 };
 
diff --git a/arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts b/arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts
index ac6471d1db1f..970177a3d8eb 100644
--- a/arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts
+++ b/arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts
@@ -8,6 +8,7 @@
 #include <dt-bindings/gpio/gpio.h>
 #include <dt-bindings/input/input.h>
 #include <dt-bindings/pinctrl/qcom,pmic-gpio.h>
+#include <dt-bindings/regulator/qcom,spmi-regulator.h>
 
 / {
 	model = "Inforce 6640 Single Board Computer";
@@ -88,6 +89,10 @@ &blsp2_uart2 {
 	pinctrl-1 = <&blsp2_uart2_2pins_sleep>;
 };
 
+&cpr3_gfx {
+	vdd-supply = <&vdd_gfx>;
+};
+
 &gpu {
 	status = "okay";
 };
@@ -104,6 +109,10 @@ &mdss_hdmi_phy {
 	status = "okay";
 };
 
+&mmcc {
+	vdd-gfx-supply = <&vdd_gfx>;
+};
+
 &sdc2_state_on {
 	cd-pins {
 		pins = "gpio38";
@@ -123,6 +132,18 @@ cd-pins {
 	};
 };
 
+&pmi8994_spmi_regulators {
+	vdd_s2-supply = <&vph_pwr>;
+
+	vdd_gfx: s2 {
+		regulator-name = "VDD_GFX";
+		regulator-min-microvolt = <520000>;
+		regulator-max-microvolt = <1015000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
+	};
+};
+
 &rpm_requests {
 	regulators-0 {
 		compatible = "qcom,rpm-pm8994-regulators";
diff --git a/arch/arm64/boot/dts/qcom/msm8996-mtp.dts b/arch/arm64/boot/dts/qcom/msm8996-mtp.dts
index 6e9c9caf25b1..49a511a2b2ad 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-mtp.dts
+++ b/arch/arm64/boot/dts/qcom/msm8996-mtp.dts
@@ -6,6 +6,8 @@
 /dts-v1/;
 
 #include "msm8996.dtsi"
+#include "pmi8994.dtsi"
+#include <dt-bindings/regulator/qcom,spmi-regulator.h>
 
 / {
 	model = "Qualcomm Technologies, Inc. MSM 8996 MTP";
@@ -32,3 +34,17 @@ &mdss_hdmi {
 &mdss_hdmi_phy {
 	status = "okay";
 };
+
+&cpr3_gfx {
+	vdd-supply = <&vdd_gfx>;
+};
+
+&pmi8994_spmi_regulators {
+	vdd_gfx: s2 {
+		regulator-name = "VDD_GFX";
+		regulator-min-microvolt = <520000>;
+		regulator-max-microvolt = <1015000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
+	};
+};
diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
index fcf5ee35396f..c295b350034e 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
@@ -8,6 +8,7 @@
 #include "pmi8996.dtsi"
 #include <dt-bindings/gpio/gpio.h>
 #include <dt-bindings/pinctrl/qcom,pmic-gpio.h>
+#include <dt-bindings/regulator/qcom,spmi-regulator.h>
 #include <dt-bindings/sound/qcom,q6afe.h>
 #include <dt-bindings/sound/qcom,q6asm.h>
 #include <dt-bindings/sound/qcom,wcd9335.h>
@@ -163,6 +164,10 @@ &camss {
 	vdda-supply = <&vreg_l2a_1p25>;
 };
 
+&cpr3_gfx {
+	vdd-supply = <&vdd_gfx>;
+};
+
 &hsusb_phy1 {
 	vdd-supply = <&vreg_l28a_0p925>;
 	vdda-pll-supply = <&vreg_l12a_1p8>;
@@ -278,8 +283,10 @@ s11 {
 &pmi8994_spmi_regulators {
 	vdd_gfx: s2 {
 		regulator-name = "vdd-gfx";
-		regulator-min-microvolt = <980000>;
+		regulator-min-microvolt = <520000>;
 		regulator-max-microvolt = <1230000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
 	};
 };
 
diff --git a/arch/arm64/boot/dts/qcom/msm8996-sony-xperia-tone.dtsi b/arch/arm64/boot/dts/qcom/msm8996-sony-xperia-tone.dtsi
index 20b5eeef46e4..0a78f45034ce 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-sony-xperia-tone.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996-sony-xperia-tone.dtsi
@@ -14,6 +14,7 @@
 #include <dt-bindings/leds/common.h>
 #include <dt-bindings/pinctrl/qcom,pmic-gpio.h>
 #include <dt-bindings/pinctrl/qcom,pmic-mpp.h>
+#include <dt-bindings/regulator/qcom,spmi-regulator.h>
 
 /delete-node/ &adsp_mem;
 /delete-node/ &slpi_mem;
@@ -186,6 +187,10 @@ &hsusb_phy1 {
 	status = "okay";
 };
 
+&cpr3_gfx {
+	vdd-supply = <&vdd_gfx>;
+};
+
 &mmcc {
 	vdd-gfx-supply = <&vdd_gfx>;
 };
@@ -640,11 +645,11 @@ led@3 {
 &pmi8994_spmi_regulators {
 	vdd_gfx:
 	pmi8994_s2: s2 {
-		/* Pinned to a high value for now to avoid random crashes. */
-		regulator-min-microvolt = <1015000>;
+		regulator-min-microvolt = <520000>;
 		regulator-max-microvolt = <1015000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
 		regulator-name = "vdd_gfx";
-		regulator-always-on;
 	};
 };
 
diff --git a/arch/arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi b/arch/arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi
index 3c70a9be45d2..65ffcf537005 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi
@@ -9,6 +9,7 @@
 #include <dt-bindings/gpio/gpio.h>
 #include <dt-bindings/leds/common.h>
 #include <dt-bindings/pinctrl/qcom,pmic-gpio.h>
+#include <dt-bindings/regulator/qcom,spmi-regulator.h>
 
 / {
 	divclk1_cdc: divclk1 {
@@ -231,6 +232,10 @@ bluetooth: bluetooth {
 	};
 };
 
+&cpr3_gfx {
+	vdd-supply = <&vdd_gfx>;
+};
+
 &gpu {
 	status = "okay";
 };
@@ -670,6 +675,8 @@ vdd_gfx: s2 {
 		regulator-name = "vdd_gfx";
 		regulator-min-microvolt = <400000>;
 		regulator-max-microvolt = <1015000>;
+		regulator-allowed-modes = <QCOM_SPMI_REGULATOR_MODE_HPM
+					   QCOM_SPMI_REGULATOR_MODE_AUTO>;
 		regulator-enable-ramp-delay = <500>;
 	};
 };
diff --git a/arch/arm64/boot/dts/qcom/msm8996.dtsi b/arch/arm64/boot/dts/qcom/msm8996.dtsi
index fb31882d9a4c..161056122fc9 100644
--- a/arch/arm64/boot/dts/qcom/msm8996.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996.dtsi
@@ -771,6 +771,51 @@ speedbin_efuse: speedbin@133 {
 				reg = <0x133 0x1>;
 				bits = <5 3>;
 			};
+
+			cpr_fuse_revision: fuse-revision@13e {
+				reg = <0x13e 0x1>;
+				bits = <0 3>;
+			};
+
+			cpr_limitation: limitation@14b {
+				reg = <0x14b 0x2>;
+				bits = <7 2>;
+			};
+
+			cpr_gfx_init_voltage4: gfx-init-voltage4@1fd {
+				reg = <0x1fd 0x1>;
+				bits = <0 5>;
+			};
+
+			cpr_gfx_init_voltage3: gfx-init-voltage3@1fd {
+				reg = <0x1fd 0x2>;
+				bits = <5 5>;
+			};
+
+			cpr_gfx_init_voltage2: gfx-init-voltage2@1fe {
+				reg = <0x1fe 0x1>;
+				bits = <2 5>;
+			};
+
+			cpr_gfx_init_voltage1: gfx-init-voltage1@1fe {
+				reg = <0x1fe 0x2>;
+				bits = <7 5>;
+			};
+
+			cpr_gfx_aging_quot_diff: gfx-aging-quot-diff@223 {
+				reg = <0x223 0x1>;
+				bits = <2 6>;
+			};
+
+			cpr_gfx_offset_voltage2: gfx-offset-voltage2@215 {
+				reg = <0x215 0x1>;
+				bits = <2 3>;
+			};
+
+			cpr_gfx_offset_voltage4: gfx-offset-voltage4@207 {
+				reg = <0x207 0x1>;
+				bits = <2 4>;
+			};
 		};
 
 		rng: rng@83000 {
@@ -919,6 +964,73 @@ tcsr_mutex: hwlock@740000 {
 			#hwlock-cells = <1>;
 		};
 
+		cpr3_gfx: power-controller@838000 {
+			compatible = "qcom,msm8996-cpr3-gfx";
+			reg = <0x00838000 0x4000>;
+			interrupts = <GIC_SPI 166 IRQ_TYPE_EDGE_RISING>;
+			clocks = <&mmcc MMSS_RBCPR_CLK>,
+				 <&mmcc MMSS_RBCPR_AHB_CLK>,
+				 <&mmcc MMSS_MMAGIC_AHB_CLK>;
+			clock-names = "core", "iface", "bus";
+			#power-domain-cells = <0>;
+			operating-points-v2 = <&cpr3_gfx_opp_table>;
+
+			acc-syscon = <&tcsr_2>;
+
+			nvmem-cells = <&speedbin_efuse>,
+				      <&cpr_fuse_revision>,
+				      <&cpr_limitation>,
+				      <&cpr_gfx_init_voltage1>,
+				      <&cpr_gfx_init_voltage2>,
+				      <&cpr_gfx_init_voltage3>,
+				      <&cpr_gfx_init_voltage4>,
+				      <&cpr_gfx_aging_quot_diff>,
+				      <&cpr_gfx_offset_voltage2>,
+				      <&cpr_gfx_offset_voltage4>;
+			nvmem-cell-names = "cpr_speed_bin",
+					   "cpr_fuse_revision",
+					   "cpr_limitation",
+					   "cpr_init_voltage1",
+					   "cpr_init_voltage2",
+					   "cpr_init_voltage3",
+					   "cpr_init_voltage4",
+					   "cpr_aging_quot_diff",
+					   "cpr_offset_voltage2",
+					   "cpr_offset_voltage4";
+
+			cpr3_gfx_opp_table: opp-table-cpr {
+				compatible = "operating-points-v2";
+
+				cpr3_gfx_opp1: opp1 {
+					opp-level = <1>;
+				};
+
+				cpr3_gfx_opp2: opp2 {
+					opp-level = <2>;
+				};
+
+				cpr3_gfx_opp3: opp3 {
+					opp-level = <3>;
+				};
+
+				cpr3_gfx_opp4: opp4 {
+					opp-level = <4>;
+				};
+
+				cpr3_gfx_opp5: opp5 {
+					opp-level = <5>;
+				};
+
+				cpr3_gfx_opp6: opp6 {
+					opp-level = <6>;
+				};
+
+				cpr3_gfx_opp7: opp7 {
+					opp-level = <7>;
+				};
+			};
+		};
+
 		tcsr_1: syscon@760000 {
 			compatible = "qcom,tcsr-msm8996", "syscon";
 			reg = <0x00760000 0x20000>;
@@ -1283,7 +1395,9 @@ gpu: gpu@b00000 {
 			interconnects = <&bimc MASTER_GRAPHICS_3D &bimc SLAVE_EBI_CH0>;
 			interconnect-names = "gfx-mem";
 
-			power-domains = <&mmcc GPU_GX_GDSC>;
+			power-domains = <&mmcc GPU_GX_GDSC>, <&cpr3_gfx>,
+					<&rpmpd MSM8996_VDDMX>;
+			power-domain-names = "gx", "cpr", "mx";
 			iommus = <&adreno_smmu 0>;
 
 			nvmem-cells = <&speedbin_efuse>;
@@ -1305,30 +1419,37 @@ gpu_opp_table: opp-table {
 				 */
 				opp-624000000 {
 					opp-hz = /bits/ 64 <624000000>;
+					required-opps = <&cpr3_gfx_opp7>, <&rpmpd_opp6>;
 					opp-supported-hw = <0x09>;
 				};
 				opp-560000000 {
 					opp-hz = /bits/ 64 <560000000>;
+					required-opps = <&cpr3_gfx_opp6>, <&rpmpd_opp6>;
 					opp-supported-hw = <0x0d>;
 				};
 				opp-510000000 {
 					opp-hz = /bits/ 64 <510000000>;
+					required-opps = <&cpr3_gfx_opp5>, <&rpmpd_opp4>;
 					opp-supported-hw = <0xff>;
 				};
 				opp-401800000 {
 					opp-hz = /bits/ 64 <401800000>;
+					required-opps = <&cpr3_gfx_opp4>, <&rpmpd_opp4>;
 					opp-supported-hw = <0xff>;
 				};
 				opp-315000000 {
 					opp-hz = /bits/ 64 <315000000>;
+					required-opps = <&cpr3_gfx_opp3>, <&rpmpd_opp3>;
 					opp-supported-hw = <0xff>;
 				};
 				opp-214000000 {
 					opp-hz = /bits/ 64 <214000000>;
+					required-opps = <&cpr3_gfx_opp2>, <&rpmpd_opp3>;
 					opp-supported-hw = <0xff>;
 				};
 				opp-133000000 {
 					opp-hz = /bits/ 64 <133000000>;
+					required-opps = <&cpr3_gfx_opp1>, <&rpmpd_opp3>;
 					opp-supported-hw = <0xff>;
 				};
 			};
diff --git a/arch/arm64/boot/dts/qcom/msm8996pro-xiaomi-natrium.dts b/arch/arm64/boot/dts/qcom/msm8996pro-xiaomi-natrium.dts
index 7e2ee9a4e9f0..55643d8dfd67 100644
--- a/arch/arm64/boot/dts/qcom/msm8996pro-xiaomi-natrium.dts
+++ b/arch/arm64/boot/dts/qcom/msm8996pro-xiaomi-natrium.dts
@@ -192,6 +192,10 @@ vreg_l29a_2p8: l29 {
 	};
 };
 
+&vdd_gfx {
+	regulator-max-microvolt = <1065000>;
+};
+
 &pm8994_gpios {
 	gpio-line-names =
 		"NC",			/* GPIO_1  */
diff --git a/arch/arm64/boot/dts/qcom/msm8996pro.dtsi b/arch/arm64/boot/dts/qcom/msm8996pro.dtsi
index a2c6a263878f..cc4aa38aca57 100644
--- a/arch/arm64/boot/dts/qcom/msm8996pro.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996pro.dtsi
@@ -328,6 +328,7 @@ &gpu_opp_table {
 
 	opp-652800000 {
 		opp-hz = /bits/ 64 <652800000>;
+		required-opps = <&cpr3_gfx_opp8>, <&rpmpd_opp6>;
 		opp-supported-hw = <0x01>;
 	};
 	opp-624000000 {
@@ -345,6 +346,37 @@ &cbf {
 	compatible = "qcom,msm8996pro-cbf";
 };
 
+&cpr3_gfx {
+	compatible = "qcom,msm8996pro-cpr3-gfx";
+
+	nvmem-cells = <&gpu_speed_bin>,
+		      <&cpr_fuse_revision>,
+		      <&cpr_limitation>,
+		      <&cpr_gfx_init_voltage1>,
+		      <&cpr_gfx_init_voltage2>,
+		      <&cpr_gfx_init_voltage3>,
+		      <&cpr_gfx_init_voltage4>,
+		      <&cpr_gfx_aging_quot_diff>,
+		      <&cpr_gfx_offset_voltage2>,
+		      <&cpr_gfx_offset_voltage4>;
+	nvmem-cell-names = "cpr_speed_bin",
+			   "cpr_fuse_revision",
+			   "cpr_limitation",
+			   "cpr_init_voltage1",
+			   "cpr_init_voltage2",
+			   "cpr_init_voltage3",
+			   "cpr_init_voltage4",
+			   "cpr_aging_quot_diff",
+			   "cpr_offset_voltage2",
+			   "cpr_offset_voltage4";
+};
+
+&cpr3_gfx_opp_table {
+	cpr3_gfx_opp8: opp8 {
+		opp-level = <8>;
+	};
+};
+
 &kryocc {
 	compatible = "qcom,msm8996pro-apcc", "qcom,msm8996-apcc";
 };

-- 
2.47.3

