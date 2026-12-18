From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:32 +0200
Subject: [PATCH v16 66/70] arm64: dts: qcom: msm8998: wire up the GFX CPR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-66-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=9695;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=NygLTaBPi/LYswjyq1EYidLQ1a9978MK4QsPBi5PH/g=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb3HjS7aKpZzPx9L74+enUfmR0flhTHgcI5id
 +YfLMbXbmCJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9xwAKCRCLPIo+Aiko
 1ScSB/96SAUIREQZfqoIFMtfM0F3cXgXtStNDcyr+AOK+o6zI24SqM+umGNdYUMbg5CbfQiCmgu
 0e97zGikFTkA+hdOwEPM27T+JlebMLOv0Au+HCDjnahJoQ3xk9ZoyoVCzCTI8GGm2kelgIOLknG
 b/Kz72Gk5mwnspUsVYA68sRVBpRqizsE2iy/By7t2f+OiHMOni/ze/0bjwtWicUdyTyxgRYUbY8
 v1CY89nhxWK6BeGlvrPHOiWUDal5hCW3kbUoL+W0WPU/qOicF0w8s7OT3wU9xEonqOb/3/AdFYJ
 KAOHKgH4vawSgQ/CBqEprrBTfs98iCyq70hasYph5WfSpwzS
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GPU only votes MX levels: the GFX rail stays at whatever voltage the
regulator was left at, the GX GDSC is left to the SMMU, and some MX votes
are lower than the vendor ones (257, 342, 515 and 670 MHz). 180 MHz, the
lowest level the vendor kernel uses, is missing.

Add the GFX CPR4 controller, its fuse cells and OPP table, make the GPU
vote the GX, CPR and MX domains with the vendor CPR corner and MX level
of each frequency, and add the 180 MHz OPP. Every MSM8998 board has its
VDD_GFX on PM8005 S1, so supply the controller from it on all of them.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/msm8998-clamshell.dtsi    |   4 +
 arch/arm64/boot/dts/qcom/msm8998-fxtec-pro1.dts    |   4 +
 arch/arm64/boot/dts/qcom/msm8998-mtp.dts           |   4 +
 .../boot/dts/qcom/msm8998-oneplus-common.dtsi      |   5 +
 .../boot/dts/qcom/msm8998-sony-xperia-yoshino.dtsi |   4 +
 arch/arm64/boot/dts/qcom/msm8998-xiaomi-sagit.dts  |   4 +
 arch/arm64/boot/dts/qcom/msm8998.dtsi              | 147 +++++++++++++++++++--
 7 files changed, 164 insertions(+), 8 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/msm8998-clamshell.dtsi b/arch/arm64/boot/dts/qcom/msm8998-clamshell.dtsi
index 157c4f04564b..9804d6a98dba 100644
--- a/arch/arm64/boot/dts/qcom/msm8998-clamshell.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8998-clamshell.dtsi
@@ -93,6 +93,10 @@ &cpu7 {
 	cpu-idle-states = <&big_cpu_sleep_1>;
 };
 
+&gfx_cpr {
+	vdd-supply = <&pm8005_s1>;
+};
+
 /*
  * If EFIFB is used, enabling MMCC will cause important MMSS clocks to be cleaned
  * up, because as far as Linux is concerned - they are unused. Disable it by default
diff --git a/arch/arm64/boot/dts/qcom/msm8998-fxtec-pro1.dts b/arch/arm64/boot/dts/qcom/msm8998-fxtec-pro1.dts
index f5558495cb02..975a08625249 100644
--- a/arch/arm64/boot/dts/qcom/msm8998-fxtec-pro1.dts
+++ b/arch/arm64/boot/dts/qcom/msm8998-fxtec-pro1.dts
@@ -317,6 +317,10 @@ &funnel5 {
 	/* FIXME: Figure out why clock late_initcall crashes the board with this enabled. */
 };
 
+&gfx_cpr {
+	vdd-supply = <&pm8005_s1>;
+};
+
 &pcie0 {
 	status = "okay";
 };
diff --git a/arch/arm64/boot/dts/qcom/msm8998-mtp.dts b/arch/arm64/boot/dts/qcom/msm8998-mtp.dts
index ad425267e902..dbd0374e2392 100644
--- a/arch/arm64/boot/dts/qcom/msm8998-mtp.dts
+++ b/arch/arm64/boot/dts/qcom/msm8998-mtp.dts
@@ -132,6 +132,10 @@ &funnel5 {
 	/* FIXME: Figure out why clock late_initcall crashes the board with this enabled. */
 };
 
+&gfx_cpr {
+	vdd-supply = <&pm8005_s1>;
+};
+
 &pcie0 {
 	status = "okay";
 };
diff --git a/arch/arm64/boot/dts/qcom/msm8998-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/msm8998-oneplus-common.dtsi
index e6a69d942a4a..14ca9de88fb6 100644
--- a/arch/arm64/boot/dts/qcom/msm8998-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8998-oneplus-common.dtsi
@@ -140,6 +140,11 @@ vph_pwr: vph-pwr-regulator {
 &adsp_mem {
 	reg = <0x0 0x8b200000 0x0 0x1e00000>;
 };
+
+&gfx_cpr {
+	vdd-supply = <&pm8005_s1>;
+};
+
 &mpss_mem {
 	reg = <0x0 0x8d000000 0x0 0x7000000>;
 };
diff --git a/arch/arm64/boot/dts/qcom/msm8998-sony-xperia-yoshino.dtsi b/arch/arm64/boot/dts/qcom/msm8998-sony-xperia-yoshino.dtsi
index 04d4741cdb5f..7b3eb78c52d6 100644
--- a/arch/arm64/boot/dts/qcom/msm8998-sony-xperia-yoshino.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8998-sony-xperia-yoshino.dtsi
@@ -267,6 +267,10 @@ proximity@29 {
 	};
 };
 
+&gfx_cpr {
+	vdd-supply = <&pm8005_s1>;
+};
+
 &ibb {
 	regulator-min-microamp = <800000>;
 	regulator-max-microamp = <800000>;
diff --git a/arch/arm64/boot/dts/qcom/msm8998-xiaomi-sagit.dts b/arch/arm64/boot/dts/qcom/msm8998-xiaomi-sagit.dts
index 69528771eda2..17d6abe6190a 100644
--- a/arch/arm64/boot/dts/qcom/msm8998-xiaomi-sagit.dts
+++ b/arch/arm64/boot/dts/qcom/msm8998-xiaomi-sagit.dts
@@ -257,6 +257,10 @@ &blsp2_uart1 {
 	status = "okay";
 };
 
+&gfx_cpr {
+	vdd-supply = <&pm8005_s1>;
+};
+
 &pm8005_regulators {
 	compatible = "qcom,pm8005-regulators";
 
diff --git a/arch/arm64/boot/dts/qcom/msm8998.dtsi b/arch/arm64/boot/dts/qcom/msm8998.dtsi
index 9ebf2b9c151f..6117062bac79 100644
--- a/arch/arm64/boot/dts/qcom/msm8998.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8998.dtsi
@@ -1643,6 +1643,56 @@ cpr_force_highest_corner: cpr-force-highest-corner@325 {
 				reg = <0x325 0x1>;
 				bits = <5 1>;
 			};
+
+			cpr_gfx_fuse_revision: cpr-gfx-fusing-rev@13e {
+				reg = <0x13e 0x1>;
+				bits = <0 3>;
+			};
+
+			cpr_gfx_limitation: cpr-gfx-limitation@14d {
+				reg = <0x14d 0x1>;
+				bits = <6 2>;
+			};
+
+			cpr_gfx_init_voltage1: cpr-gfx-init-voltage1@20c {
+				reg = <0x20c 0x2>;
+				bits = <7 5>;
+			};
+
+			cpr_gfx_init_voltage2: cpr-gfx-init-voltage2@20c {
+				reg = <0x20c 0x1>;
+				bits = <2 5>;
+			};
+
+			cpr_gfx_init_voltage3: cpr-gfx-init-voltage3@20b {
+				reg = <0x20b 0x2>;
+				bits = <5 5>;
+			};
+
+			cpr_gfx_init_voltage4: cpr-gfx-init-voltage4@20b {
+				reg = <0x20b 0x1>;
+				bits = <0 5>;
+			};
+
+			cpr_gfx_offset_voltage1: cpr-gfx-offset-voltage1@20f {
+				reg = <0x20f 0x1>;
+				bits = <0 4>;
+			};
+
+			cpr_gfx_offset_voltage2: cpr-gfx-offset-voltage2@20e {
+				reg = <0x20e 0x1>;
+				bits = <4 4>;
+			};
+
+			cpr_gfx_offset_voltage3: cpr-gfx-offset-voltage3@20e {
+				reg = <0x20e 0x1>;
+				bits = <0 4>;
+			};
+
+			cpr_gfx_offset_voltage4: cpr-gfx-offset-voltage4@20d {
+				reg = <0x20d 0x1>;
+				bits = <4 4>;
+			};
 		};
 
 		tsens0: thermal@10ab000 {
@@ -2330,50 +2380,60 @@ adreno_gpu: gpu@5000000 {
 			interrupts = <GIC_SPI 300 IRQ_TYPE_LEVEL_HIGH>;
 			iommus = <&adreno_smmu 0>;
 			operating-points-v2 = <&gpu_opp_table>;
-			power-domains = <&rpmpd RPMPD_VDDMX>;
+			power-domains = <&gpucc GPU_GX_GDSC>,
+					<&gfx_cpr>,
+					<&rpmpd RPMPD_VDDMX>;
+			power-domain-names = "gx", "cpr", "mx";
 			status = "disabled";
 
 			gpu_opp_table: opp-table {
 				compatible = "operating-points-v2";
+
 				opp-710000097 {
 					opp-hz = /bits/ 64 <710000097>;
-					opp-level = <RPM_SMD_LEVEL_TURBO>;
+					required-opps = <&gfx_cpr_opp8>, <&rpmpd_opp_turbo>;
 					opp-supported-hw = <0xff>;
 				};
 
 				opp-670000048 {
 					opp-hz = /bits/ 64 <670000048>;
-					opp-level = <RPM_SMD_LEVEL_NOM_PLUS>;
+					required-opps = <&gfx_cpr_opp7>, <&rpmpd_opp_turbo>;
 					opp-supported-hw = <0xff>;
 				};
 
 				opp-596000097 {
 					opp-hz = /bits/ 64 <596000097>;
-					opp-level = <RPM_SMD_LEVEL_NOM>;
+					required-opps = <&gfx_cpr_opp6>, <&rpmpd_opp_nom>;
 					opp-supported-hw = <0xff>;
 				};
 
 				opp-515000097 {
 					opp-hz = /bits/ 64 <515000097>;
-					opp-level = <RPM_SMD_LEVEL_SVS_PLUS>;
+					required-opps = <&gfx_cpr_opp5>, <&rpmpd_opp_nom>;
 					opp-supported-hw = <0xff>;
 				};
 
 				opp-414000000 {
 					opp-hz = /bits/ 64 <414000000>;
-					opp-level = <RPM_SMD_LEVEL_SVS>;
+					required-opps = <&gfx_cpr_opp4>, <&rpmpd_opp_svs>;
 					opp-supported-hw = <0xff>;
 				};
 
 				opp-342000000 {
 					opp-hz = /bits/ 64 <342000000>;
-					opp-level = <RPM_SMD_LEVEL_LOW_SVS>;
+					required-opps = <&gfx_cpr_opp3>, <&rpmpd_opp_svs>;
 					opp-supported-hw = <0xff>;
 				};
 
 				opp-257000000 {
 					opp-hz = /bits/ 64 <257000000>;
-					opp-level = <RPM_SMD_LEVEL_MIN_SVS>;
+					required-opps = <&gfx_cpr_opp2>, <&rpmpd_opp_svs>;
+					opp-supported-hw = <0xff>;
+				};
+
+				opp-180000000 {
+					opp-hz = /bits/ 64 <180000000>;
+					required-opps = <&gfx_cpr_opp1>, <&rpmpd_opp_svs>;
 					opp-supported-hw = <0xff>;
 				};
 			};
@@ -2404,6 +2464,77 @@ adreno_smmu: iommu@5040000 {
 			power-domains = <&gpucc GPU_GX_GDSC>;
 		};
 
+		gfx_cpr: power-controller@5061000 {
+			compatible = "qcom,msm8998-cpr4-gfx";
+			reg = <0x05061000 0x4000>;
+			interrupts = <GIC_SPI 285 IRQ_TYPE_EDGE_RISING>;
+			clocks = <&gpucc RBCPR_CLK>;
+			clock-names = "core";
+			#power-domain-cells = <0>;
+			operating-points-v2 = <&gfx_cpr_opp_table>;
+
+			acc-syscon = <&tcsr_regs_2>;
+
+			nvmem-cells = <&cpr_gfx_fuse_revision>,
+				      <&cpr_gfx_limitation>,
+				      <&cpr_force_highest_corner>,
+				      <&cpr_gfx_init_voltage1>,
+				      <&cpr_gfx_init_voltage2>,
+				      <&cpr_gfx_init_voltage3>,
+				      <&cpr_gfx_init_voltage4>,
+				      <&cpr_gfx_offset_voltage1>,
+				      <&cpr_gfx_offset_voltage2>,
+				      <&cpr_gfx_offset_voltage3>,
+				      <&cpr_gfx_offset_voltage4>;
+			nvmem-cell-names = "cpr_fuse_revision",
+					   "cpr_limitation",
+					   "cpr_force_highest_corner",
+					   "cpr_init_voltage1",
+					   "cpr_init_voltage2",
+					   "cpr_init_voltage3",
+					   "cpr_init_voltage4",
+					   "cpr_offset_voltage1",
+					   "cpr_offset_voltage2",
+					   "cpr_offset_voltage3",
+					   "cpr_offset_voltage4";
+
+			gfx_cpr_opp_table: opp-table-cpr {
+				compatible = "operating-points-v2";
+
+				gfx_cpr_opp1: opp1 {
+					opp-level = <1>;
+				};
+
+				gfx_cpr_opp2: opp2 {
+					opp-level = <2>;
+				};
+
+				gfx_cpr_opp3: opp3 {
+					opp-level = <3>;
+				};
+
+				gfx_cpr_opp4: opp4 {
+					opp-level = <4>;
+				};
+
+				gfx_cpr_opp5: opp5 {
+					opp-level = <5>;
+				};
+
+				gfx_cpr_opp6: opp6 {
+					opp-level = <6>;
+				};
+
+				gfx_cpr_opp7: opp7 {
+					opp-level = <7>;
+				};
+
+				gfx_cpr_opp8: opp8 {
+					opp-level = <8>;
+				};
+			};
+		};
+
 		gpucc: clock-controller@5065000 {
 			compatible = "qcom,msm8998-gpucc";
 			#clock-cells = <1>;

-- 
2.47.3

