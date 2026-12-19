From: Demeter Barna <me@fromdisposition.org>
Date: Sat, 19 Dec 2026 18:40:19 +0000
Subject: [PATCH] arm64: dts: qcom: sm8350: Add OPP table for the UFS host
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-sm8350-ufs-opp-v1-1-e8de36cd6d95@fromdisposition.org>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQrCMBBA4auEWTuQHw3Vq4iLNE50BJuQMaVQe
 vdGXX6L91YQqkwCF7VCpZmF89RhDgriM0wPQr53g9XWG2vOKO/BnTS2JJhLQX90KVoafKQAPSq
 VEi+/4fX2t7TxRfHzvcC27Ts4PddyAAAA
X-Change-ID: 20261219-sm8350-ufs-opp-643fc2e86cea
To: Bjorn Andersson <andersson@kernel.org>
Cc: Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797705626; l=2823;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=B4pPkhcp6p7ZtbRZ0H0FbxFNVeOwR/N3GomW9M3qzAo=;
 b=dAnpXt98mocOenTTca48RCebGyg4uGguTRbIYRBCrSKWuN+ylpGEYkqmdkWbAWpAyLF0S6FCb
 UA21aHtKotiDH8agJ7AI4dx5iW+VfY82Mh+aCcGQGySqfd6PPnyTaUn
X-Developer-Key: i=me@fromdisposition.org; a=ed25519;
 pk=S0QFlGq1BQEaAtPPdAH8YKEOXMeRuSkTgctXuvtU+1Y=
X-Endpoint-Received: by B4 Relay for me@fromdisposition.org/20261012 with auth_id=1163
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The UFS host scales its core and UniPro clocks between 75 and 300 MHz,
but requests no CX performance level, so at 300 MHz it relies on
another device holding CX at nominal. Replace freq-table-hz with an OPP
table that ties each rate to the CX level it needs, as sm8550 does with
the same clock rates.

The levels follow Qualcomm's downstream clock driver for this SoC
(gcc-lahaina): 75 MHz at low SVS, 150 MHz at SVS, 300 MHz at nominal.

Signed-off-by: Demeter Barna <me@fromdisposition.org>
---
Tested on the Razer Edge 5G (board DTS under review): before, the UFS
host had no performance-state request in pm_genpd_summary at any rate;
with this change it requests nom at 300 MHz and low_svs at 75 MHz, and
nothing while its clocks are gated. No UFS errors. Other SM8350 boards
were not tested.
---
 arch/arm64/boot/dts/qcom/sm8350.dtsi | 50 +++++++++++++++++++++++++++++-------
 1 file changed, 41 insertions(+), 9 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8350.dtsi b/arch/arm64/boot/dts/qcom/sm8350.dtsi
index a4ef0cd7f..0ad586b45 100644
--- a/arch/arm64/boot/dts/qcom/sm8350.dtsi
+++ b/arch/arm64/boot/dts/qcom/sm8350.dtsi
@@ -2126,18 +2126,50 @@ &mc_virt SLAVE_EBI1 QCOM_ICC_TAG_ALWAYS>,
 					<&gem_noc MASTER_APPSS_PROC QCOM_ICC_TAG_ALWAYS
 					 &config_noc SLAVE_UFS_MEM_CFG QCOM_ICC_TAG_ALWAYS>;
 			interconnect-names = "ufs-ddr", "cpu-ufs";
-			freq-table-hz =
-				<75000000 300000000>,
-				<0 0>,
-				<0 0>,
-				<75000000 300000000>,
-				<0 0>,
-				<0 0>,
-				<0 0>,
-				<0 0>;
+			operating-points-v2 = <&ufs_opp_table>;
 			qcom,ice = <&ice>;
 
 			status = "disabled";
+
+			ufs_opp_table: opp-table {
+				compatible = "operating-points-v2";
+
+				opp-75000000 {
+					opp-hz = /bits/ 64 <75000000>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <75000000>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>;
+					required-opps = <&rpmhpd_opp_low_svs>;
+				};
+
+				opp-150000000 {
+					opp-hz = /bits/ 64 <150000000>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <150000000>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>;
+					required-opps = <&rpmhpd_opp_svs>;
+				};
+
+				opp-300000000 {
+					opp-hz = /bits/ 64 <300000000>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <300000000>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>,
+						 /bits/ 64 <0>;
+					required-opps = <&rpmhpd_opp_nom>;
+				};
+			};
 		};
 
 		ufs_mem_phy: phy@1d87000 {

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261219-sm8350-ufs-opp-643fc2e86cea

Best regards,
--  
Demeter Barna <me@fromdisposition.org>

