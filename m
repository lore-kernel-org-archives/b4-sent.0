From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Tue, 15 Dec 2026 18:16:02 +0100
Subject: [PATCH v2 3/6] arm64: dts: qcom: sm8550-xiaomi-ishtar: Supply
 PM8010 LDO6 from BOB1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-upstream-ishtar-dts-fixes-v2-3-a5883c2ebbc4@gmail.com>
References: <20261215-upstream-ishtar-dts-fixes-v2-0-a5883c2ebbc4@gmail.com>
In-Reply-To: <20261215-upstream-ishtar-dts-fixes-v2-0-a5883c2ebbc4@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797355004; l=1138;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=INCd0g+jQiooe7PozOA9SKieehM5kLpEiLIjA5Sqf1I=;
 b=8AD35RQzhdKq9KRhxmfQFFVKB8avrZcsr4jjfg6yOrJbTjVCzgUIKt60v327AuV8oCFM63nNt
 nX0/IC+PtwECn/RuAPPNOLqYuA6uX+lwRp3fM42gK7kLWI2G+BY8Ie6
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

LDO6 of the PM8010 at "m" is a PLDO that this board runs at 3.2 V, but
its vdd-l6 input points at vreg_s6g_1p8, a 1.8 V rail that cannot feed
it. The other SM8550 boards take the input of a PM8010 LDO6 at 3.2 V
from BOB1 (and of one at 1.8 V from S6G). Do the same.

Fixes: d8c28a57051b ("arm64: dts: qcom: Add Xiaomi 13 Ultra")
Reviewed-by: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
 arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
index 700fec8ae629..79b438b40e87 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
@@ -534,7 +534,7 @@ regulators-6 {
 		vdd-l1-l2-supply = <&vreg_s4g_1p3>;
 		vdd-l3-l4-supply = <&vreg_bob2>;
 		vdd-l5-supply = <&vreg_s6g_1p8>;
-		vdd-l6-supply = <&vreg_s6g_1p8>;
+		vdd-l6-supply = <&vreg_bob1>;
 		vdd-l7-supply = <&vreg_bob1>;
 
 		vreg_l1m_1p056: ldo1 {

-- 
2.56.1

