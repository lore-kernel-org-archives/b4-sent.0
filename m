From: Devon Openheim <devopenm@proton.me>
Date: Wed, 16 Dec 2026 12:06:59 +0100
Subject: [PATCH v3] arm64: dts: qcom: msm8937: add interconnect nodes and
 wire consumers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-msm8937-interconnect-v3-1-ad2442f59496@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOQQ7CIBBFr9KwdppCKVVX3sO4KDC1mBQaqETT9
 O5C3XRjXP4/f17eQgJ6g4Gci4V4jCYYZ1OoDwVRQ2fvCEanTFjFBGWUwxjG46luwdgZvXLWopq
 harjkohW6FhVJr5PH3rw27PX2zeEpH2maWXkhu4AgfWfVkKvYlhy8aiH3+T6YMDv/3rwizZw/C
 pECBa019uxUS1HRy+Td7Gw5IskKke0hzQ8ISxDO+g61aISQuIes6/oB95mWeS8BAAA=
X-Change-ID: 20261214-msm8937-interconnect-054b4676d360
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797419219; l=12569;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=mAe7VLDIiRfZ09c9HEzDDnXMQkj79PPxHUdk10p5SWs=;
 b=oXgY+90mHzVG4buJvzvdeykR1meWO8/aQWJavwVyxVgT2UigD8Lzksu0gBera4p9y4zOt64tW
 6n2938lxBEOAemg9TiATpD66fj3VGgAFQQk30xYlAkFBwF98mwFZmh3
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the MSM8937 BIMC, PCNOC, and SNOC (including snoc_mm) interconnect
provider nodes with #interconnect-cells = <2> and RPM tag support, wire
the interconnect paths for CPU0-7, MDSS, GPU, SDHC1/2, and the BLSP1/2
UART, I2C, and SPI controllers, and populate opp-peak-kBps bandwidth
votes in cpu_opp_table_c0, cpu_opp_table_c1, and gpu_opp_table using
the MSM8937 BIMC/DDR and GPU bus-scaling tables.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Changes in v3:
- Addressed Konrad Dybcio and Sashiko review feedback:
  - Add opp-peak-kBps bandwidth votes to cpu_opp_table_c0 and
    cpu_opp_table_c1 (1 path: MAS_APPS_PROC -> SLV_EBI) derived from
    the downstream MSM8937 cpubw/corner BIMC DDR bandwidth table
    (3072000 to 7372800 kBps).
  - Add opp-peak-kBps bandwidth votes to gpu_opp_table (2 paths:
    MAS_OXILI -> SLV_EBI from downstream MSM8937 gpu-pwrlevels /
    vectors-KBps 0 to 6451200 kBps, and MAS_APPS_PROC -> SLV_GPU_CFG
    100000 kBps for active OPPs).
- Link to v2: https://patch.msgid.link/20261215-msm8937-interconnect-v2-1-42faed6566be@proton.me

Changes in v2:
- Addressed Konrad Dybcio's review feedback:
  - Include <dt-bindings/interconnect/qcom,rpm-icc.h> and switch
    #interconnect-cells from <1> to <2> on bimc, pcnoc, snoc, and
    snoc_mm, adding RPM_ALWAYS_TAG / RPM_ACTIVE_TAG to all paths.
  - Wire remaining SoC consumers: cpu0-cpu7, gpu, sdhc_1, sdhc_2,
    blsp1_uart2, blsp1_i2c2-4, blsp1_spi3, blsp2_i2c1, and blsp2_spi2.
- Addressed Sashiko review fixes:
  - Trim bimc, pcnoc, and snoc reg sizes to match msm8937.c max_register
    (0x5a000, 0x13080, and 0x16080).
  - Move interconnects and interconnect-names from mdp to mdss and add
    the missing cpu-cfg path.
  - Add the cpu-cfg path (MAS_APPS_PROC -> SLV_GPU_CFG) on gpu.
- Link to v1: https://patch.msgid.link/20261214-msm8937-interconnect-v1-1-dddef293b601@proton.me

To: Bjorn Andersson <andersson@kernel.org>
To: Konrad Dybcio <konradybcio@kernel.org>
To: Abel Vesa <abelvesa@kernel.org>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org
Cc: devicetree@vger.kernel.org
---
 arch/arm64/boot/dts/qcom/msm8937.dtsi | 93 +++++++++++++++++++++++++++++++++++
 1 file changed, 93 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8937.dtsi b/arch/arm64/boot/dts/qcom/msm8937.dtsi
index 7de6447de..8a4c060bd 100644
--- a/arch/arm64/boot/dts/qcom/msm8937.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8937.dtsi
@@ -6,6 +6,8 @@
 #include <dt-bindings/clock/qcom,dsi-phy-28nm.h>
 #include <dt-bindings/clock/qcom,gcc-msm8917.h>
 #include <dt-bindings/clock/qcom,rpmcc.h>
+#include <dt-bindings/interconnect/qcom,msm8937.h>
+#include <dt-bindings/interconnect/qcom,rpm-icc.h>
 #include <dt-bindings/interrupt-controller/arm-gic.h>
 #include <dt-bindings/power/qcom-rpmpd.h>
 #include <dt-bindings/thermal/thermal.h>
@@ -38,6 +40,8 @@ cpu0: cpu@0 {
 			device_type = "cpu";
 			enable-method = "psci";
 			operating-points-v2 = <&cpu_opp_table_c0>;
+			interconnects = <&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &bimc SLV_EBI RPM_ACTIVE_TAG>;
 			next-level-cache = <&l2_0>;
 			#cooling-cells = <2>;
 
@@ -55,6 +59,8 @@ cpu1: cpu@1 {
 			device_type = "cpu";
 			enable-method = "psci";
 			operating-points-v2 = <&cpu_opp_table_c0>;
+			interconnects = <&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &bimc SLV_EBI RPM_ACTIVE_TAG>;
 			next-level-cache = <&l2_0>;
 			#cooling-cells = <2>;
 		};
@@ -65,6 +71,8 @@ cpu2: cpu@2 {
 			device_type = "cpu";
 			enable-method = "psci";
 			operating-points-v2 = <&cpu_opp_table_c0>;
+			interconnects = <&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &bimc SLV_EBI RPM_ACTIVE_TAG>;
 			next-level-cache = <&l2_0>;
 			#cooling-cells = <2>;
 		};
@@ -75,6 +83,8 @@ cpu3: cpu@3 {
 			device_type = "cpu";
 			enable-method = "psci";
 			operating-points-v2 = <&cpu_opp_table_c0>;
+			interconnects = <&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &bimc SLV_EBI RPM_ACTIVE_TAG>;
 			next-level-cache = <&l2_0>;
 			#cooling-cells = <2>;
 		};
@@ -86,6 +96,8 @@ cpu4: cpu@100 {
 			next-level-cache = <&l2_1>;
 			enable-method = "psci";
 			operating-points-v2 = <&cpu_opp_table_c1>;
+			interconnects = <&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &bimc SLV_EBI RPM_ACTIVE_TAG>;
 			#cooling-cells = <2>;
 
 			l2_1: l2-cache {
@@ -103,6 +115,8 @@ cpu5: cpu@101 {
 			next-level-cache = <&l2_1>;
 			enable-method = "psci";
 			operating-points-v2 = <&cpu_opp_table_c1>;
+			interconnects = <&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &bimc SLV_EBI RPM_ACTIVE_TAG>;
 			#cooling-cells = <2>;
 		};
 
@@ -113,6 +127,8 @@ cpu6: cpu@102 {
 			next-level-cache = <&l2_1>;
 			enable-method = "psci";
 			operating-points-v2 = <&cpu_opp_table_c1>;
+			interconnects = <&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &bimc SLV_EBI RPM_ACTIVE_TAG>;
 			#cooling-cells = <2>;
 		};
 
@@ -123,6 +139,8 @@ cpu7: cpu@103 {
 			next-level-cache = <&l2_1>;
 			enable-method = "psci";
 			operating-points-v2 = <&cpu_opp_table_c1>;
+			interconnects = <&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &bimc SLV_EBI RPM_ACTIVE_TAG>;
 			#cooling-cells = <2>;
 		};
 
@@ -259,18 +277,22 @@ cpu_opp_table_c0: opp-table-c0 {
 
 		opp-768000000 {
 			opp-hz = /bits/ 64 <768000000>;
+			opp-peak-kBps = <3072000>;
 		};
 
 		opp-902400000 {
 			opp-hz = /bits/ 64 <902400000>;
+			opp-peak-kBps = <5299200>;
 		};
 
 		opp-998400000 {
 			opp-hz = /bits/ 64 <998400000>;
+			opp-peak-kBps = <5990400>;
 		};
 
 		opp-1094400000 {
 			opp-hz = /bits/ 64 <1094400000>;
+			opp-peak-kBps = <7372800>;
 		};
 	};
 
@@ -280,26 +302,32 @@ cpu_opp_table_c1: opp-table-c1 {
 
 		opp-960000000 {
 			opp-hz = /bits/ 64 <960000000>;
+			opp-peak-kBps = <3072000>;
 		};
 
 		opp-1094400000 {
 			opp-hz = /bits/ 64 <1094400000>;
+			opp-peak-kBps = <5299200>;
 		};
 
 		opp-1209600000 {
 			opp-hz = /bits/ 64 <1209600000>;
+			opp-peak-kBps = <5990400>;
 		};
 
 		opp-1248000000 {
 			opp-hz = /bits/ 64 <1248000000>;
+			opp-peak-kBps = <5990400>;
 		};
 
 		opp-1344000000 {
 			opp-hz = /bits/ 64 <1344000000>;
+			opp-peak-kBps = <6451200>;
 		};
 
 		opp-1401600000 {
 			opp-hz = /bits/ 64 <1401600000>;
+			opp-peak-kBps = <7372800>;
 		};
 	};
 
@@ -659,6 +687,12 @@ rng@e3000 {
 			clock-names = "core";
 		};
 
+		bimc: interconnect@400000 {
+			compatible = "qcom,msm8937-bimc";
+			reg = <0x00400000 0x5a000>;
+			#interconnect-cells = <2>;
+		};
+
 		tsens: thermal-sensor@4a9000 {
 			compatible = "qcom,msm8937-tsens", "qcom,tsens-v1";
 			reg = <0x004a9000 0x1000>,
@@ -700,6 +734,23 @@ restart@4ab000 {
 			reg = <0x004ab000 0x4>;
 		};
 
+		pcnoc: interconnect@500000 {
+			compatible = "qcom,msm8937-pcnoc";
+			reg = <0x00500000 0x13080>;
+			#interconnect-cells = <2>;
+		};
+
+		snoc: interconnect@580000 {
+			compatible = "qcom,msm8937-snoc";
+			reg = <0x00580000 0x16080>;
+			#interconnect-cells = <2>;
+
+			snoc_mm: interconnect-snoc {
+				compatible = "qcom,msm8937-snoc-mm";
+				#interconnect-cells = <2>;
+			};
+		};
+
 		tlmm: pinctrl@1000000 {
 			compatible = "qcom,msm8917-pinctrl";
 			reg = <0x01000000 0x300000>;
@@ -1046,6 +1097,12 @@ mdss: display-subsystem@1a00000 {
 				      "vsync";
 			resets = <&gcc GCC_MDSS_BCR>;
 			interrupts = <GIC_SPI 72 IRQ_TYPE_LEVEL_HIGH>;
+			interconnects = <&snoc_mm MAS_MDP RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>,
+					<&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &pcnoc SLV_DISP_SS_CFG RPM_ACTIVE_TAG>;
+			interconnect-names = "mdp0-mem",
+					     "cpu-cfg";
 
 			interrupt-controller;
 			#interrupt-cells = <1>;
@@ -1292,6 +1349,10 @@ gpu: gpu@1c00000 {
 				      "alwayson";
 			operating-points-v2 = <&gpu_opp_table>;
 			power-domains = <&gcc OXILI_GX_GDSC>;
+			interconnects = <&bimc MAS_OXILI RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>,
+					<&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &pcnoc SLV_GPU_CFG RPM_ACTIVE_TAG>;
 
 			iommus = <&adreno_smmu 0>;
 
@@ -1305,36 +1366,42 @@ gpu_opp_table: opp-table {
 
 				opp-19200000 {
 					opp-hz = /bits/ 64 <19200000>;
+					opp-peak-kBps = <0 0>;
 					opp-supported-hw = <0xff>;
 					required-opps = <&rpmpd_opp_min_svs>;
 				};
 
 				opp-216000000 {
 					opp-hz = /bits/ 64 <216000000>;
+					opp-peak-kBps = <2227200 100000>;
 					opp-supported-hw = <0xff>;
 					required-opps = <&rpmpd_opp_svs>;
 				};
 
 				opp-300000000 {
 					opp-hz = /bits/ 64 <300000000>;
+					opp-peak-kBps = <4300800 100000>;
 					opp-supported-hw = <0xff>;
 					required-opps = <&rpmpd_opp_svs_plus>;
 				};
 
 				opp-375000000 {
 					opp-hz = /bits/ 64 <375000000>;
+					opp-peak-kBps = <4454400 100000>;
 					opp-supported-hw = <0xff>;
 					required-opps = <&rpmpd_opp_nom>;
 				};
 
 				opp-400000000 {
 					opp-hz = /bits/ 64 <400000000>;
+					opp-peak-kBps = <5299200 100000>;
 					opp-supported-hw = <0xff>;
 					required-opps = <&rpmpd_opp_nom_plus>;
 				};
 
 				opp-450000000 {
 					opp-hz = /bits/ 64 <450000000>;
+					opp-peak-kBps = <6451200 100000>;
 					opp-supported-hw = <0xff>;
 					required-opps = <&rpmpd_opp_turbo>;
 				};
@@ -1458,6 +1525,12 @@ sdhc_1: mmc@7824900 {
 			pinctrl-names = "default",
 					"sleep";
 			power-domains = <&rpmpd RPMPD_VDDCX>;
+			interconnects = <&pcnoc MAS_SDCC_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>,
+					<&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &pcnoc SLV_SDCC_1 RPM_ACTIVE_TAG>;
+			interconnect-names = "sdhc-ddr",
+					     "cpu-sdhc";
 			mmc-hs200-1_8v;
 			mmc-hs400-1_8v;
 			mmc-ddr-1_8v;
@@ -1488,6 +1561,12 @@ sdhc_2: mmc@7864900 {
 			pinctrl-names = "default",
 					"sleep";
 			power-domains = <&rpmpd RPMPD_VDDCX>;
+			interconnects = <&pcnoc MAS_SDCC_2 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>,
+					<&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &pcnoc SLV_SDCC_2 RPM_ACTIVE_TAG>;
+			interconnect-names = "sdhc-ddr",
+					     "cpu-sdhc";
 			bus-width = <4>;
 			status = "disabled";
 		};
@@ -1521,6 +1600,8 @@ blsp1_uart2: serial@78b0000 {
 			pinctrl-1 = <&blsp1_uart2_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			status = "disabled";
 		};
 
@@ -1539,6 +1620,8 @@ blsp1_i2c2: i2c@78b6000 {
 			pinctrl-1 = <&blsp1_i2c2_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";
@@ -1560,6 +1643,8 @@ blsp1_i2c3: i2c@78b7000 {
 			pinctrl-1 = <&blsp1_i2c3_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";
@@ -1581,6 +1666,8 @@ blsp1_spi3: spi@78b7000 {
 			pinctrl-1 = <&blsp1_spi3_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";
@@ -1602,6 +1689,8 @@ blsp1_i2c4: i2c@78b8000 {
 			pinctrl-1 = <&blsp1_i2c4_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";
@@ -1636,6 +1725,8 @@ blsp2_i2c1: i2c@7af5000 {
 			pinctrl-1 = <&blsp2_i2c1_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_2 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";
@@ -1657,6 +1748,8 @@ blsp2_spi2: spi@7af6000 {
 			pinctrl-1 = <&blsp2_spi2_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_2 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261214-msm8937-interconnect-054b4676d360

Best regards,
--  
Devon Openheim <devopenm@proton.me>

