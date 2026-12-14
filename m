From: Devon Openheim <devopenm@proton.me>
Date: Mon, 14 Dec 2026 18:33:14 +0100
Subject: [PATCH] arm64: dts: qcom: msm8937: add interconnect nodes and wire
 MDP5 bandwidth
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-msm8937-interconnect-v1-1-dddef293b601@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBBFr0Jm7ZhSaqtexbhoyyg1YSAdJCaEu
 9vq8r38/zYQyokErs0GmdYkaeIC7aGBOHh+Eqa+MGilbatbg6OM50vnMPFCOU7MFBdUJxOMdbb
 vrIJynTM90ueXvd3/LO/wKtPaqovghTBkz3GoanVHgzk6rB72/Qtn2OvDmAAAAA==
X-Change-ID: 20261214-msm8937-interconnect-054b4676d360
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797269594; l=2326;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=/R5apBnvvK5JIL/c9rB9nDb2P7FI2T+ENSrxVuoB4pM=;
 b=9+RKcDI063y5mOc8sRkUzvFo505i6WcMnJr5WL7qecK8ljkogWRy2PtHZM6MH8WESg+IfeFCt
 JO5iNMpAB5MD/3gSwpwHeyS7gSFvUs2C4AXbajt1svHDyoTqzvhKYYe
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the MSM8937 BIMC, PCNOC, and SNOC (including snoc_mm) interconnect
provider nodes and wire the MDP5 display controller mdp0-mem
interconnect path so display bandwidth voting can scale BIMC/SNOC.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 arch/arm64/boot/dts/qcom/msm8937.dtsi | 27 +++++++++++++++++++++++++++
 1 file changed, 27 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8937.dtsi b/arch/arm64/boot/dts/qcom/msm8937.dtsi
index 7de6447de..7d8339d4a 100644
--- a/arch/arm64/boot/dts/qcom/msm8937.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8937.dtsi
@@ -6,6 +6,7 @@
 #include <dt-bindings/clock/qcom,dsi-phy-28nm.h>
 #include <dt-bindings/clock/qcom,gcc-msm8917.h>
 #include <dt-bindings/clock/qcom,rpmcc.h>
+#include <dt-bindings/interconnect/qcom,msm8937.h>
 #include <dt-bindings/interrupt-controller/arm-gic.h>
 #include <dt-bindings/power/qcom-rpmpd.h>
 #include <dt-bindings/thermal/thermal.h>
@@ -659,6 +660,12 @@ rng@e3000 {
 			clock-names = "core";
 		};
 
+		bimc: interconnect@400000 {
+			compatible = "qcom,msm8937-bimc";
+			reg = <0x00400000 0x62000>;
+			#interconnect-cells = <1>;
+		};
+
 		tsens: thermal-sensor@4a9000 {
 			compatible = "qcom,msm8937-tsens", "qcom,tsens-v1";
 			reg = <0x004a9000 0x1000>,
@@ -700,6 +707,23 @@ restart@4ab000 {
 			reg = <0x004ab000 0x4>;
 		};
 
+		pcnoc: interconnect@500000 {
+			compatible = "qcom,msm8937-pcnoc";
+			reg = <0x00500000 0x14000>;
+			#interconnect-cells = <1>;
+		};
+
+		snoc: interconnect@580000 {
+			compatible = "qcom,msm8937-snoc";
+			reg = <0x00580000 0x17000>;
+			#interconnect-cells = <1>;
+
+			snoc_mm: interconnect-snoc {
+				compatible = "qcom,msm8937-snoc-mm";
+				#interconnect-cells = <1>;
+			};
+		};
+
 		tlmm: pinctrl@1000000 {
 			compatible = "qcom,msm8917-pinctrl";
 			reg = <0x01000000 0x300000>;
@@ -1074,6 +1098,9 @@ mdp: display-controller@1a01000 {
 
 				iommus = <&apps_iommu 0x15>;
 
+				interconnects = <&snoc_mm MAS_MDP &bimc SLV_EBI>;
+				interconnect-names = "mdp0-mem";
+
 				ports {
 					#address-cells = <1>;
 					#size-cells = <0>;

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261214-msm8937-interconnect-054b4676d360

Best regards,
--  
Devon Openheim <devopenm@proton.me>

