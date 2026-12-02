From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Wed, 02 Dec 2026 14:49:21 +0100
Subject: [PATCH 2/2] ARM: dts: qcom: msm8974: Use pronto-v1 for the WCNSS
 remoteproc
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-pronto-v1-send-v1-2-dff86afc652f@atlr-engineering.com>
References: <20261202-pronto-v1-send-v1-0-dff86afc652f@atlr-engineering.com>
In-Reply-To: <20261202-pronto-v1-send-v1-0-dff86afc652f@atlr-engineering.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, 
 Val Packett <val@packett.cool>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Luca Weiss <luca@lucaweiss.eu>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 Luca Weiss <luca.weiss@fairphone.com>, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796219360; l=1332;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=T6QC90bpAtkxE1RmGfxTZyihCKMoZnAq9BBsDsWeWxM=;
 b=8Nr25EYHxxezf47FhENGQubUPm80XNIvN8g2qZNZCh9GPM7SVtHHT0GtVBt/3LHpQKKYeeApz
 jCsI7+ed7qxAsBDsOMIRKqCU+0duTf1nwj/5mPHP+G/3FCQXIuSwSZf
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The pronto-v2 data asks VDD_MX for a fixed 1.2875 V, the msm8916 value.
msm8974 boards cap pm8841_s1 at 1.05 V, so the vote fails with
"s1: unsupportable voltage range: 1287500-1050000uV".

The downstream msm8974 kernel asks 0.95-1.15 V, which is the pronto-v1
data. The two entries differ in nothing else. Changing the pronto-v2 data
instead would break older msm8916 DTs, which give it a real MX regulator.

Fixes: c7c0edecfba8 ("ARM: dts: msm8974: Introduce the wcnss remoteproc node")
Reported-by: Luca Weiss <luca@lucaweiss.eu>
Closes: https://github.com/msm8974-mainline/linux/issues/15
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
 arch/arm/boot/dts/qcom/qcom-msm8974.dtsi | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm/boot/dts/qcom/qcom-msm8974.dtsi b/arch/arm/boot/dts/qcom/qcom-msm8974.dtsi
index f300de74c47d..240e92a8618b 100644
--- a/arch/arm/boot/dts/qcom/qcom-msm8974.dtsi
+++ b/arch/arm/boot/dts/qcom/qcom-msm8974.dtsi
@@ -766,7 +766,7 @@ rng@f9bff000 {
 		};
 
 		pronto: remoteproc@fb204000 {
-			compatible = "qcom,pronto-v2-pil", "qcom,pronto";
+			compatible = "qcom,pronto-v1-pil", "qcom,pronto";
 			reg = <0xfb204000 0x2000>, <0xfb202000 0x1000>, <0xfb21b000 0x3000>;
 			reg-names = "ccu", "dxe", "pmu";
 

-- 
2.43.0

