From: Devon Openheim <devopenm@proton.me>
Date: Tue, 15 Dec 2026 11:10:21 +0100
Subject: [PATCH v2] arm64: dts: qcom: msm8937: add interconnect nodes and
 wire consumers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-msm8937-interconnect-v2-1-42faed6566be@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOQQ6CMBBFr0K6dggtWMSV9zAsaDtITWjJtDYaw
 t2leACX78+fl7+ygGQxsGuxMsJkg/VuB3EqmJ4G90CwZmcmKiG54A3MYb50dQvWRSTtnUMdoTo
 3qpGtNLWs2P66EI72fWjv/Y/DSz33anblhhoCgqLB6SlHqS0bIN1CzvN9siF6+hy7Es+ePxMSB
 w7GGBxFVytZ8dtCPnpXzsj6bdu+NZkzZ+oAAAA=
X-Change-ID: 20261214-msm8937-interconnect-054b4676d360
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797329420; l=9455;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=i7sR92RazyP1ePkzxI0gGHI6nLl3y2v4G8YelyDbKzw=;
 b=1dWkMo4gyR3N4QxtECtFfABbw/W1bJ7tcSarwo/XQwXD3P/zFHD3u78tRP5ZWn1GDEEXXIErM
 VG5xi9rsykEBMwWbaYxvfICxPHRIf5i6lWM0BOAZdZPTa6bhEHEFDg5
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the MSM8937 BIMC, PCNOC, and SNOC (including snoc_mm) interconnect
provider nodes with #interconnect-cells = <2> and RPM tag support, and
wire the interconnect paths for CPU0-7, MDSS, GPU, SDHC1/2, and the
BLSP1/2 UART, I2C, and SPI controllers.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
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
 arch/arm64/boot/dts/qcom/msm8937.dtsi | 77 +++++++++++++++++++++++++++++++++++
 1 file changed, 77 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8937.dtsi b/arch/arm64/boot/dts/qcom/msm8937.dtsi
index 7de6447de..752b33193 100644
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
 
@@ -659,6 +677,12 @@ rng@e3000 {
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
@@ -700,6 +724,23 @@ restart@4ab000 {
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
@@ -1046,6 +1087,12 @@ mdss: display-subsystem@1a00000 {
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
@@ -1292,6 +1339,10 @@ gpu: gpu@1c00000 {
 				      "alwayson";
 			operating-points-v2 = <&gpu_opp_table>;
 			power-domains = <&gcc OXILI_GX_GDSC>;
+			interconnects = <&bimc MAS_OXILI RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>,
+					<&bimc MAS_APPS_PROC RPM_ACTIVE_TAG
+					 &pcnoc SLV_GPU_CFG RPM_ACTIVE_TAG>;
 
 			iommus = <&adreno_smmu 0>;
 
@@ -1458,6 +1509,12 @@ sdhc_1: mmc@7824900 {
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
@@ -1488,6 +1545,12 @@ sdhc_2: mmc@7864900 {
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
@@ -1521,6 +1584,8 @@ blsp1_uart2: serial@78b0000 {
 			pinctrl-1 = <&blsp1_uart2_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			status = "disabled";
 		};
 
@@ -1539,6 +1604,8 @@ blsp1_i2c2: i2c@78b6000 {
 			pinctrl-1 = <&blsp1_i2c2_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";
@@ -1560,6 +1627,8 @@ blsp1_i2c3: i2c@78b7000 {
 			pinctrl-1 = <&blsp1_i2c3_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";
@@ -1581,6 +1650,8 @@ blsp1_spi3: spi@78b7000 {
 			pinctrl-1 = <&blsp1_spi3_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";
@@ -1602,6 +1673,8 @@ blsp1_i2c4: i2c@78b8000 {
 			pinctrl-1 = <&blsp1_i2c4_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_1 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";
@@ -1636,6 +1709,8 @@ blsp2_i2c1: i2c@7af5000 {
 			pinctrl-1 = <&blsp2_i2c1_sleep>;
 			pinctrl-names = "default",
 					"sleep";
+			interconnects = <&pcnoc MAS_BLSP_2 RPM_ALWAYS_TAG
+					 &bimc SLV_EBI RPM_ALWAYS_TAG>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 			status = "disabled";
@@ -1657,6 +1732,8 @@ blsp2_spi2: spi@7af6000 {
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

