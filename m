From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Thu, 17 Dec 2026 23:13:24 +0700
Subject: [PATCH 2/2] arm64: dts: qcom: qcs8550-ayaneo-pocket-ds: move PCIe
 GPIOs to root ports
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261217-pocketds-fixes-v1-2-3768eb15af77@gmail.com>
References: <20261217-pocketds-fixes-v1-0-3768eb15af77@gmail.com>
In-Reply-To: <20261217-pocketds-fixes-v1-0-3768eb15af77@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Teguh Sobirin <teguh@sobir.in>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797524004; l=1795;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=8u4NBhO5G1ZQus2vcp+gmUV/WKSzQpCfJIVl83gCGaI=;
 b=Bjh/QhEK+KSud6ai/KcHVwxd0bWlUwMAvXklH7QlNpFDE2acI0yYKaC/p5/EM1Cp03RApKmAL
 0E4dwquJg6tBr+wfjeIxha/aAUjUCUQpHAt3bxBFf3eZ+yxLKO1Ex0T
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PERST# and WAKE# are still on the RC nodes, which pcie-qcom only
tolerates:

  qcom-pcie 1c00000.pcie: Reusing PERST# from Root Complex node. DT needs to be fixed!

Move them to the root ports like the other SM8550 boards, with WAKE#
active-low.

Fixes: b1d387319cdf ("arm64: dts: qcom: qcs8550: add basic devicetree for Ayaneo Pocket DS gaming console")
Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts | 12 ++++++------
 1 file changed, 6 insertions(+), 6 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts b/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
index 72c81667c085..dc9b2f093185 100644
--- a/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
+++ b/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
@@ -1043,9 +1043,6 @@ &mdss_dsi1_phy {
 };
 
 &pcie0 {
-	wake-gpios = <&tlmm 96 GPIO_ACTIVE_HIGH>;
-	perst-gpios = <&tlmm 94 GPIO_ACTIVE_LOW>;
-
 	max-link-speed = <2>;
 
 	pinctrl-0 = <&pcie0_default_state>;
@@ -1062,6 +1059,9 @@ &pcie0_phy {
 };
 
 &pcie0_port0 {
+	reset-gpios = <&tlmm 94 GPIO_ACTIVE_LOW>;
+	wake-gpios = <&tlmm 96 GPIO_ACTIVE_LOW>;
+
 	wifi@0 {
 		compatible = "pci17cb,1107";
 		reg = <0x10000 0x0 0x0 0x0 0x0>;
@@ -1079,9 +1079,6 @@ wifi@0 {
 };
 
 &pcie1 {
-	wake-gpios = <&tlmm 99 GPIO_ACTIVE_HIGH>;
-	perst-gpios = <&tlmm 97 GPIO_ACTIVE_LOW>;
-
 	pinctrl-0 = <&pcie1_default_state>;
 	pinctrl-names = "default";
 
@@ -1097,6 +1094,9 @@ &pcie1_phy {
 };
 
 &pcie1_port0 {
+	reset-gpios = <&tlmm 97 GPIO_ACTIVE_LOW>;
+	wake-gpios = <&tlmm 99 GPIO_ACTIVE_LOW>;
+
 	/* Renesas μPD720201 PCIe USB3.0 HOST CONTROLLER */
 	usb-controller@0 {
 		compatible = "pci1912,0014";

-- 
2.56.1

