From: George Moussalem <george.moussalem@outlook.com>
Date: Tue, 08 Dec 2026 08:58:59 +0400
Subject: [PATCH v2 1/2] arm64: dts: qcom: ipq5018: fix clock assignments of
 the MDIO controllers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261208-ipq5018-mdio-swap-v2-1-04e695bff013@outlook.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796705946; l=1726;
 i=george.moussalem@outlook.com; s=20250321; h=from:subject:message-id;
 bh=lgkfBQfsAt/pLtvBtpZr8Oc5zn98MdDtLtdn0m4vRLU=;
 b=mT2b5fRRy2KGVxz9fHcOYuqtfI+fCrox3wFEa+LZu2FpjAn3lxHvtzC85RIcZFvy6QQLdZMGd
 FOz0Q55RmsSCvPhBEeq4XLyrlwegJhNwTFqcbQ6DRBsUASNnNh+rd60
X-Developer-Key: i=george.moussalem@outlook.com; a=ed25519;
 pk=/PuRTSI9iYiHwcc6Nrde8qF4ZDhJBlUgpHdhsIjnqIk=
X-Endpoint-Received: by B4 Relay for george.moussalem@outlook.com/20250321 with auth_id=364
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The clock assignments for the MDIO0 and MDIO1 controllers are swapped on
IPQ5018. Fix this by swapping the assignments.

Fixes: 1e2261a669a9 ("arm64: dts: qcom: ipq5018: Add MDIO buses")
Signed-off-by: Davíð Steinn Geirsson <david@dsg.is>
Signed-off-by: George Moussalem <george.moussalem@outlook.com>
---

This was discovered by Davið Steinn Geirsson:

ipq5018.dtsi enables mdio0 and leaves mdio1 disabled. On a board that
does not enable mdio1, clk_disable_unused() gates 0x58014 and the
controller at 0x88000 stops responding. Its registers then read back a
stale bus value, so MDIO reads return garbage instead of failing.

Observed on a Ubiquiti UniFi 6 Pro, which has the internal GE PHY on
mdio0 and nothing on mdio1:
- Gating 0x58004 leaves the 0x88000 controller working and every
0x90000 register reads 0xffff. Gating 0x58014 does the reverse.
---
 arch/arm64/boot/dts/qcom/ipq5018.dtsi | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/ipq5018.dtsi b/arch/arm64/boot/dts/qcom/ipq5018.dtsi
index 9f7dec08b63b..9e97208a4350 100644
--- a/arch/arm64/boot/dts/qcom/ipq5018.dtsi
+++ b/arch/arm64/boot/dts/qcom/ipq5018.dtsi
@@ -220,7 +220,7 @@ mdio0: mdio@88000 {
 			#address-cells = <1>;
 			#size-cells = <0>;
 
-			clocks = <&gcc GCC_MDIO0_AHB_CLK>;
+			clocks = <&gcc GCC_MDIO1_AHB_CLK>;
 			clock-names = "gcc_mdio_ahb_clk";
 			clock-frequency = <6250000>;
 
@@ -243,7 +243,7 @@ mdio1: mdio@90000 {
 			pinctrl-0 = <&mdio_pins>;
 			pinctrl-names = "default";
 
-			clocks = <&gcc GCC_MDIO1_AHB_CLK>;
+			clocks = <&gcc GCC_MDIO0_AHB_CLK>;
 			clock-names = "gcc_mdio_ahb_clk";
 
 			status = "disabled";

-- 
2.53.0

