From: George Moussalem <george.moussalem@outlook.com>
Date: Tue, 08 Dec 2026 08:59:00 +0400
Subject: [PATCH v2 2/2] arm64: dts: qcom: ipq5018: swap labels for mdio0
 and mdio1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-ipq5018-mdio-swap-v2-2-04e695bff013@outlook.com>
References: <20261208-ipq5018-mdio-swap-v2-0-04e695bff013@outlook.com>
In-Reply-To: <20261208-ipq5018-mdio-swap-v2-0-04e695bff013@outlook.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 George Moussalem <george.moussalem@outlook.com>, 
 Jie Luo <jie.luo@oss.qualcomm.com>
Cc: =?utf-8?q?Dav=C3=AD=C3=B0_Steinn_Geirsson?= <david@dsg.is>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796705946; l=1417;
 i=george.moussalem@outlook.com; s=20250321; h=from:subject:message-id;
 bh=iu/RwYo8Sehw57hDUVlzNg5YS9V4XbN8dVunTjZeB4I=;
 b=V5MZY/ag5ZqvppPfGaBStRHful9wdb57CsuDq+Jy5XZlf1Otu1lFsIbKeipEqrZVrmbhT4ZO/
 z1/Y8Fk680ZDM/NwIT0oaBffcQ7giwnG28QGOdYghJUXvt9q/WeenWo
X-Developer-Key: i=george.moussalem@outlook.com; a=ed25519;
 pk=/PuRTSI9iYiHwcc6Nrde8qF4ZDhJBlUgpHdhsIjnqIk=
X-Endpoint-Received: by B4 Relay for george.moussalem@outlook.com/20250321 with auth_id=364
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Match the labels for the MDIO controllers with the clock definitions as
per the actual hardware datasheet.

Signed-off-by: George Moussalem <george.moussalem@outlook.com>
---
 arch/arm64/boot/dts/qcom/ipq5018-rdp432-c2.dts | 2 +-
 arch/arm64/boot/dts/qcom/ipq5018.dtsi          | 4 ++--
 2 files changed, 3 insertions(+), 3 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/ipq5018-rdp432-c2.dts b/arch/arm64/boot/dts/qcom/ipq5018-rdp432-c2.dts
index 1c1006ec50ca..e31e9bd2e346 100644
--- a/arch/arm64/boot/dts/qcom/ipq5018-rdp432-c2.dts
+++ b/arch/arm64/boot/dts/qcom/ipq5018-rdp432-c2.dts
@@ -30,7 +30,7 @@ &blsp1_uart1 {
 	status = "okay";
 };
 
-&mdio1 {
+&mdio0 {
 	clock-frequency = <6250000>;
 
 	status = "okay";
diff --git a/arch/arm64/boot/dts/qcom/ipq5018.dtsi b/arch/arm64/boot/dts/qcom/ipq5018.dtsi
index 9e97208a4350..73e84f0cf7c8 100644
--- a/arch/arm64/boot/dts/qcom/ipq5018.dtsi
+++ b/arch/arm64/boot/dts/qcom/ipq5018.dtsi
@@ -213,7 +213,7 @@ pcie0_phy: phy@86000 {
 			status = "disabled";
 		};
 
-		mdio0: mdio@88000 {
+		mdio1: mdio@88000 {
 			compatible = "qcom,ipq5018-mdio";
 			reg = <0x00088000 0x64>,
 			      <0x019475c4 0x4>;
@@ -235,7 +235,7 @@ ge_phy: ethernet-phy@7 {
 			};
 		};
 
-		mdio1: mdio@90000 {
+		mdio0: mdio@90000 {
 			compatible = "qcom,ipq5018-mdio";
 			reg = <0x00090000 0x64>;
 			#address-cells = <1>;

-- 
2.53.0

