From: Devon Openheim <devopenm@proton.me>
Date: Tue, 22 Dec 2026 14:54:57 +0100
Subject: [PATCH v3 4/4] arm64: dts: qcom: pmi8950: Add flash LED node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-pmi8950-flash-led-v3-4-c7502f8772c5@proton.me>
References: <20261222-pmi8950-flash-led-v3-0-c7502f8772c5@proton.me>
In-Reply-To: <20261222-pmi8950-flash-led-v3-0-c7502f8772c5@proton.me>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Fenglin Wu <quic_fenglinw@quicinc.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797947713; l=981;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=Jk+DxcAN7+kQl7nRCEhuM2cdTXkvHzCU4QGg1h0ErkU=;
 b=NLJqs1TwrCD3CU0gOw/Z94jjiY6njgl2WCoxJrwxuWM9LiXmZaMBPNyfMKvVHPtjhEUUq1HA3
 LKEPMMsvvLlCn2VujKB2g93P8GVle35d4Nxy/ppp0jsyYy1rC/3uDxO
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the PMI8950 2-channel SPMI flash LED controller node at 0xd300 on
USID 3 (pmic@3), disabled by default for board devicetrees to enable
and describe their physical LED channels.

Reviewed-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 arch/arm64/boot/dts/qcom/pmi8950.dtsi | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/pmi8950.dtsi b/arch/arm64/boot/dts/qcom/pmi8950.dtsi
index 5bd91a5cd..d5d974ce2 100644
--- a/arch/arm64/boot/dts/qcom/pmi8950.dtsi
+++ b/arch/arm64/boot/dts/qcom/pmi8950.dtsi
@@ -116,6 +116,13 @@ pmi8950_pwm: pwm {
 			status = "disabled";
 		};
 
+		pmi8950_flash: led-controller@d300 {
+			compatible = "qcom,pmi8950-flash-led", "qcom,spmi-flash-led";
+			reg = <0xd300>;
+
+			status = "disabled";
+		};
+
 		pmi8950_wled: leds@d800 {
 			compatible = "qcom,pmi8950-wled";
 			reg = <0xd800>, <0xd900>;

-- 
2.56.1

