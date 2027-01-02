From: Demeter Barna <me@fromdisposition.org>
Date: Sat, 02 Jan 2027 18:24:45 +0000
Subject: [PATCH v2] arm64: dts: qcom: sm8350: Add OPP table for the UFS
 host
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-sm8350-ufs-opp-v2-1-0e753b6ac923@fromdisposition.org>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WOwQqDMBBEf0X23BQTa9Ce/I/iwSYb3YImZFVax
 H9vtOceH8y8mQ0YIyHDPdsg4kpMfkqgLhmYoZt6FGQTg8qVlkrWgseqKHOxOBY+BKFvhTMKK22
 wg1QKER29T+Gj/TEvzxea+bAciYF49vFzLq7yyP2Vr1JIgZXFQhurbV02LvrREgfPNKenVx97a
 Pd9/wIolAAyyAAAAA==
X-Change-ID: 20261219-sm8350-ufs-opp-643fc2e86cea
To: Bjorn Andersson <andersson@kernel.org>
Cc: Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798914292; l=2988;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=/+qn+03YGK5phs6jbjdeey4Xv8upPTz33TRzqr3yQIw=;
 b=zODQd+nMSE58uE2Eq9KXTLpB/wSom1H+4IQsLDLm+j74LVm65SUakTlGe5BRYxGSZ5+MkaTMN
 qLAo1gwY4VoDWsrVaOwRX1RTqvY9nGqm6bNBwZaCHJaLZxhF3d8HyER
X-Developer-Key: i=me@fromdisposition.org; a=ed25519;
 pk=S0QFlGq1BQEaAtPPdAH8YKEOXMeRuSkTgctXuvtU+1Y=
X-Endpoint-Received: by B4 Relay for me@fromdisposition.org/20261012 with auth_id=1163
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The UFS host scales its clocks between 75 and 300 MHz but requests no
CX performance level for either rate, so it relies on other devices to
keep CX high enough.

Replace freq-table-hz with an OPP table that sets the CX level for each
rate. The levels come from Qualcomm's downstream clock driver. Add
required-opps to the node so that the vote is dropped on unbind.

Signed-off-by: Demeter Barna <me@fromdisposition.org>
---
Changes in v2:
- Add required-opps on the UFS host node.
- Link to v1: https://patch.msgid.link/20261219-sm8350-ufs-opp-v1-1-e8de36cd6d95@fromdisposition.org

Tested on the Razer Edge 5G: the vote is 64 at 75 MHz, 128 at 150 MHz,
256 at 300 MHz and 0 while suspended. After unbind it is 0; with v1 it
stayed at 64.
---
 arch/arm64/boot/dts/qcom/sm8350.dtsi | 51 +++++++++++++++++++++++++++++-------
 1 file changed, 42 insertions(+), 9 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8350.dtsi b/arch/arm64/boot/dts/qcom/sm8350.dtsi
index a4ef0cd7f..d66f6fe3e 100644
--- a/arch/arm64/boot/dts/qcom/sm8350.dtsi
+++ b/arch/arm64/boot/dts/qcom/sm8350.dtsi
@@ -2099,6 +2099,7 @@ ufs_mem_hc: ufshc@1d84000 {
 			reset-names = "rst";
 
 			power-domains = <&gcc UFS_PHY_GDSC>;
+			required-opps = <&rpmhpd_opp_nom>;
 
 			iommus = <&apps_smmu 0xe0 0x0>;
 			dma-coherent;
@@ -2126,18 +2127,50 @@ &mc_virt SLAVE_EBI1 QCOM_ICC_TAG_ALWAYS>,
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
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20261219-sm8350-ufs-opp-643fc2e86cea

Best regards,
--  
Demeter Barna <me@fromdisposition.org>

