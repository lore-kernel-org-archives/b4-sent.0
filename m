From: Haipeng Lin <jimmie.lin@gmail.com>
Date: Mon, 21 Dec 2026 21:54:45 -0500
Subject: [PATCH v2 2/2] arm64: dts: qcom: Add Surface Pro 11 5G (LCD and
 OLED)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-sp11-5g-dt-v2-2-88a5dc3ecf74@gmail.com>
References: <20261221-sp11-5g-dt-v2-0-88a5dc3ecf74@gmail.com>
In-Reply-To: <20261221-sp11-5g-dt-v2-0-88a5dc3ecf74@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Dale Whinham <daleyo@gmail.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797908129; l=7836;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=lDYQpQr0ADZGhoMwEUsEKMNvGUp+it/G9Cd478NY9hg=;
 b=E3TrVfB4II5A7Cbi/LyWrBffKBD7B+IVMjTY0o+TBiKa2o29Yrx65W256YFQNLi/O7jHg0ZXz
 V5AuzYzmtdzD18z20im6/JawsHtgWqggJvIEKgww0Ry+5Oh5FDDYdTo
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add devicetrees for the 5G variants of Surface Pro 11 (Snapdragon):
LCD, X1P-64-100 and OLED, X1E-80-100.

The 5G variants have a Snapdragon X65 Modem (SDX65 17cb:0308) on pcie5.
UEFI powers up the modem and leaves it running (gpio221 VPH load switch
and PM8550VE gpio4 power-on high, PERST# released).
Windows does not power it on from ACPI, only off or power cycles it.

Describe the pcie5 supplies and pins in the common
x1-microsoft-denali.dtsi and model the VPH switch there as a boot-on
fixed regulator, to keep modem power and the power-on line as left from
UEFI (same behavior as X1 CRD, X13s, and SP9 5G). pcie5, its PHY and the
regulator stay disabled in the common file. The LCD and OLED 5G board
files include the corresponding non-5G board file and enables these
nodes, to keep pcie5 or modem rail enablement out of non-5G units.

Also add EL2 variants similar to other X1 boards.

The pins match the Qualcomm reference design and verified against
Windows ACPI and UEFI state:

- CLKREQ# on gpio150 (pcie5_clk), pull-up, 2 mA, from the PCIe5 D0
  power-engine entry in the DSDT.
- PERST# on gpio149, no pull, from the PCIe port helper's per-port
  reset list.
- WAKE# on gpio151: ACPI exposes only a virtual interrupt for this port,
  so this is the reference-design pin.
- The modem's VPH load switch enable on gpio221, 4 mA, no pull, as
  left from the UEFI.

Tested on a Surface_Pro_with_5G_11th_Edition_2077 (LCD): the link
trains at Gen3 x2 as under Windows, the modem boots its own firmware
into mission mode, and with the matching MHI MBIM channel config it
registers and passes data over 5G NR.

Signed-off-by: Haipeng Lin <jimmie.lin@gmail.com>
---
 arch/arm64/boot/dts/qcom/Makefile                  |  4 ++
 arch/arm64/boot/dts/qcom/x1-microsoft-denali.dtsi  | 71 ++++++++++++++++++++++
 .../dts/qcom/x1e80100-microsoft-denali-oled-5g.dts | 24 ++++++++
 .../boot/dts/qcom/x1p64100-microsoft-denali-5g.dts | 24 ++++++++
 4 files changed, 123 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/Makefile b/arch/arm64/boot/dts/qcom/Makefile
index 9072da5c3848..e5ba2478587a 100644
--- a/arch/arm64/boot/dts/qcom/Makefile
+++ b/arch/arm64/boot/dts/qcom/Makefile
@@ -570,6 +570,8 @@ x1e80100-medion-sprchrgd-14-s1-el2-dtbs	:= x1e80100-medion-sprchrgd-14-s1.dtb x1
 dtb-$(CONFIG_ARCH_QCOM)	+= x1e80100-medion-sprchrgd-14-s1.dtb x1e80100-medion-sprchrgd-14-s1-el2.dtb
 x1e80100-microsoft-denali-oled-el2-dtbs	:= x1e80100-microsoft-denali-oled.dtb x1-el2.dtbo
 dtb-$(CONFIG_ARCH_QCOM)	+= x1e80100-microsoft-denali-oled.dtb x1e80100-microsoft-denali-oled-el2.dtb
+x1e80100-microsoft-denali-oled-5g-el2-dtbs	:= x1e80100-microsoft-denali-oled-5g.dtb x1-el2.dtbo
+dtb-$(CONFIG_ARCH_QCOM)	+= x1e80100-microsoft-denali-oled-5g.dtb x1e80100-microsoft-denali-oled-5g-el2.dtb
 x1e80100-microsoft-romulus13-el2-dtbs	:= x1e80100-microsoft-romulus13.dtb x1-el2.dtbo
 dtb-$(CONFIG_ARCH_QCOM)	+= x1e80100-microsoft-romulus13.dtb x1e80100-microsoft-romulus13-el2.dtb
 x1e80100-microsoft-romulus15-el2-dtbs	:= x1e80100-microsoft-romulus15.dtb x1-el2.dtbo
@@ -596,5 +598,7 @@ x1p42100-lenovo-thinkbook-16-el2-dtbs	:= x1p42100-lenovo-thinkbook-16.dtb x1-el2
 dtb-$(CONFIG_ARCH_QCOM)	+= x1p42100-lenovo-thinkbook-16.dtb x1p42100-lenovo-thinkbook-16-el2.dtb
 x1p64100-microsoft-denali-el2-dtbs	:= x1p64100-microsoft-denali.dtb x1-el2.dtbo
 dtb-$(CONFIG_ARCH_QCOM)	+= x1p64100-microsoft-denali.dtb x1p64100-microsoft-denali-el2.dtb
+x1p64100-microsoft-denali-5g-el2-dtbs	:= x1p64100-microsoft-denali-5g.dtb x1-el2.dtbo
+dtb-$(CONFIG_ARCH_QCOM)	+= x1p64100-microsoft-denali-5g.dtb x1p64100-microsoft-denali-5g-el2.dtb
 x1p42100-microsoft-sp12in-el2-dtbs	:= x1p42100-microsoft-sp12in.dtb x1-el2.dtbo
 dtb-$(CONFIG_ARCH_QCOM)	+= x1p42100-microsoft-sp12in.dtb x1p42100-microsoft-sp12in-el2.dtb
diff --git a/arch/arm64/boot/dts/qcom/x1-microsoft-denali.dtsi b/arch/arm64/boot/dts/qcom/x1-microsoft-denali.dtsi
index cc7cbd46c0d7..a545ee86234d 100644
--- a/arch/arm64/boot/dts/qcom/x1-microsoft-denali.dtsi
+++ b/arch/arm64/boot/dts/qcom/x1-microsoft-denali.dtsi
@@ -324,6 +324,29 @@ vreg_wcn_1p9: regulator-wcn-1p9 {
 		vin-supply = <&vreg_wcn_3p3>;
 	};
 
+	/*
+	 * Switched VPH rail for the SDX65 modem, only populated on 5G SKUs.
+	 * UEFI powers the modem up and leaves it on.
+	 * Leave its power-on line (PM8550VE GPIO 4) untouched.
+	 */
+	vreg_wwan: regulator-wwan {
+		compatible = "regulator-fixed";
+
+		regulator-name = "SDX_VPH_PWR";
+		regulator-min-microvolt = <3300000>;
+		regulator-max-microvolt = <3300000>;
+
+		gpio = <&tlmm 221 GPIO_ACTIVE_HIGH>;
+		enable-active-high;
+
+		pinctrl-0 = <&wwan_sw_en>;
+		pinctrl-names = "default";
+
+		regulator-boot-on;
+
+		status = "disabled";
+	};
+
 	sound {
 		compatible = "qcom,x1e80100-sndcard";
 		model = "X1E80100-Microsoft-Surface-Pro-11";
@@ -1016,6 +1039,24 @@ wifi@0 {
 	};
 };
 
+/* SDX65 modem, only populated on 5G SKUs which enable pcie5 and its PHY */
+&pcie5 {
+	vddpe-3v3-supply = <&vreg_wwan>;
+
+	pinctrl-0 = <&pcie5_default>;
+	pinctrl-names = "default";
+};
+
+&pcie5_phy {
+	vdda-phy-supply = <&vreg_l3i_0p8>;
+	vdda-pll-supply = <&vreg_l3e_1p2>;
+};
+
+&pcie5_port0 {
+	reset-gpios = <&tlmm 149 GPIO_ACTIVE_LOW>;
+	wake-gpios = <&tlmm 151 GPIO_ACTIVE_LOW>;
+};
+
 &pcie6a {
 	vddpe-3v3-supply = <&vreg_nvme>;
 
@@ -1258,6 +1299,29 @@ wake-n-pins {
 		};
 	};
 
+	pcie5_default: pcie5-default-state {
+		perst-n-pins {
+			pins = "gpio149";
+			function = "gpio";
+			drive-strength = <2>;
+			bias-disable;
+		};
+
+		clkreq-n-pins {
+			pins = "gpio150";
+			function = "pcie5_clk";
+			drive-strength = <2>;
+			bias-pull-up;
+		};
+
+		wake-n-pins {
+			pins = "gpio151";
+			function = "gpio";
+			drive-strength = <2>;
+			bias-pull-up;
+		};
+	};
+
 	pcie6a_default: pcie6a-default-state {
 		perst-n-pins {
 			pins = "gpio152";
@@ -1309,6 +1373,13 @@ wcn_sw_en: wcn-sw-en-state {
 		bias-disable;
 	};
 
+	wwan_sw_en: wwan-sw-en-state {
+		pins = "gpio221";
+		function = "gpio";
+		drive-strength = <4>;
+		bias-disable;
+	};
+
 	cam_indicator_en: cam-indicator-en-state {
 		pins = "gpio225";
 		function = "gpio";
diff --git a/arch/arm64/boot/dts/qcom/x1e80100-microsoft-denali-oled-5g.dts b/arch/arm64/boot/dts/qcom/x1e80100-microsoft-denali-oled-5g.dts
new file mode 100644
index 000000000000..93d6a346e063
--- /dev/null
+++ b/arch/arm64/boot/dts/qcom/x1e80100-microsoft-denali-oled-5g.dts
@@ -0,0 +1,24 @@
+// SPDX-License-Identifier: BSD-3-Clause
+/*
+ * Copyright (c) 2026 Haipeng Lin <jimmie.lin@gmail.com>
+ */
+
+#include "x1e80100-microsoft-denali-oled.dts"
+
+/ {
+	model = "Microsoft Surface Pro 11th Edition (OLED, 5G)";
+	compatible = "microsoft,denali-oled-5g", "microsoft,denali-oled",
+		     "microsoft,denali", "qcom,x1e80100";
+};
+
+&pcie5 {
+	status = "okay";
+};
+
+&pcie5_phy {
+	status = "okay";
+};
+
+&vreg_wwan {
+	status = "okay";
+};
diff --git a/arch/arm64/boot/dts/qcom/x1p64100-microsoft-denali-5g.dts b/arch/arm64/boot/dts/qcom/x1p64100-microsoft-denali-5g.dts
new file mode 100644
index 000000000000..d62c329f9c10
--- /dev/null
+++ b/arch/arm64/boot/dts/qcom/x1p64100-microsoft-denali-5g.dts
@@ -0,0 +1,24 @@
+// SPDX-License-Identifier: BSD-3-Clause
+/*
+ * Copyright (c) 2026 Haipeng Lin <jimmie.lin@gmail.com>
+ */
+
+#include "x1p64100-microsoft-denali.dts"
+
+/ {
+	model = "Microsoft Surface Pro 11th Edition (LCD, 5G)";
+	compatible = "microsoft,denali-lcd-5g", "microsoft,denali-lcd",
+		     "microsoft,denali", "qcom,x1p64100", "qcom,x1e80100";
+};
+
+&pcie5 {
+	status = "okay";
+};
+
+&pcie5_phy {
+	status = "okay";
+};
+
+&vreg_wwan {
+	status = "okay";
+};

-- 
2.56.1

