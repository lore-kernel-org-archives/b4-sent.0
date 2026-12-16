From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Wed, 16 Dec 2026 12:23:50 +0100
Subject: [PATCH v2 5/7] arm64: dts: qcom: ideacentre-mini: Use one 3V3 rail
 for both M.2 slots
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-x1-ideacentre-mini-prettify-v2-5-83980f537640@oldschoolsolutions.biz>
References: <20261216-x1-ideacentre-mini-prettify-v2-0-83980f537640@oldschoolsolutions.biz>
In-Reply-To: <20261216-x1-ideacentre-mini-prettify-v2-0-83980f537640@oldschoolsolutions.biz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mostafa Saleh <smostafa@google.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797420251; l=2231;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=51MlstFubKVB8AxJ8mKbpyT9QdSVAzOisUv8eoMOd/Q=;
 b=HhDDjVqW9xYPGkpP/J6ge+FrvXGR2G7Ag9bk1FxFF33slZnaUrTRRyZ9Z2SheVU23J1VaU434
 SkLCvrOdr9ZBTPvVeR1tzxMz8rwb3r8IVpPnpRAQ6F9lpPs6yGFsj75
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

TLMM 18 switches the 3.3 V rail for both M.2 slots. Driving it low on
the sibling IdeaPad Slim 3 15Q8X10 (same q8x10 board) makes both NVMe
drives, in pcie6a and pcie3, stop responding within a second, with
completion timeouts on both root ports [1].

Drop vreg_nvme2_3p3, rename vreg_nvme1_3p3 to vreg_nvme_3p3 and use it
as vddpe-3v3-supply for both pcie6a and pcie3.

Tested on the Purwa IdeaCentre Mini 01Q8X10 with both M.2 slots
populated; both links come up Gen4 x4.

[1]: https://github.com/jglathe/linux_ms_dev_kit/issues/112

Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 .../qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi    | 24 ++++------------------
 1 file changed, 4 insertions(+), 20 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi b/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi
index 1af97c5f86fd3..38ab540d6e74b 100644
--- a/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi
+++ b/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi
@@ -150,26 +150,10 @@ pmic_glink_port0_sbu_in: endpoint {
 		};
 	};
 
-	vreg_nvme1_3p3: regulator-nvme1-3p3 {
+	vreg_nvme_3p3: regulator-nvme-3p3 {
 		compatible = "regulator-fixed";
 
-		regulator-name = "VREG_NVME1_3P3";
-		regulator-min-microvolt = <3300000>;
-		regulator-max-microvolt = <3300000>;
-
-		gpio = <&tlmm 18 GPIO_ACTIVE_HIGH>;
-		enable-active-high;
-
-		pinctrl-0 = <&nvme_reg_en>;
-		pinctrl-names = "default";
-
-		regulator-boot-on;
-	};
-
-	vreg_nvme2_3p3: regulator-nvme2-3p3 {
-		compatible = "regulator-fixed";
-
-		regulator-name = "VREG_NVME2_3P3";
+		regulator-name = "VREG_NVME_3P3";
 		regulator-min-microvolt = <3300000>;
 		regulator-max-microvolt = <3300000>;
 
@@ -697,7 +681,7 @@ &pcie3 {
 	pinctrl-0 = <&pcie3_default>;
 	pinctrl-names = "default";
 
-	vddpe-3v3-supply = <&vreg_nvme2_3p3>;
+	vddpe-3v3-supply = <&vreg_nvme_3p3>;
 
 	status = "okay";
 };
@@ -768,7 +752,7 @@ &pcie5_port0 {
 };
 
 &pcie6a {
-	vddpe-3v3-supply = <&vreg_nvme1_3p3>;
+	vddpe-3v3-supply = <&vreg_nvme_3p3>;
 
 	pinctrl-0 = <&pcie6a_default>;
 	pinctrl-names = "default";

-- 
2.53.0

