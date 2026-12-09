From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Wed, 09 Dec 2026 19:15:49 +0100
Subject: [PATCH 4/5] arm64: dts: qcom: sm8550-xiaomi-ishtar: Correct the
 sleep clock frequency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-upstream-ishtar-dts-fixes-v1-4-361388b8e19c@gmail.com>
References: <20261209-upstream-ishtar-dts-fixes-v1-0-361388b8e19c@gmail.com>
In-Reply-To: <20261209-upstream-ishtar-dts-fixes-v1-0-361388b8e19c@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796840151; l=899;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=UFVaLxYUGrRj8bKaGvQkxD3FI+2Ib5s1XdtEINXxREA=;
 b=pHg2n/JnobuJPvDjG/YEiqjFa2/pZlEkMjF6J3Www/CoXZL+6TJgQSbyOY53zbKDHanF5wsiD
 7Csc1xeo2rxBaGhnvZkLMPi70uvTEXNPXqt1nY9UsZ3qJp7958vb8xX
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The sleep clock on SM8550 runs at 32.764 kHz, as corrected for the
other SM8550 boards in commit e59334a088c3 ("arm64: dts: qcom: sm8550:
correct sleep clock frequency"). Use the same value here.

Fixes: d8c28a57051b ("arm64: dts: qcom: Add Xiaomi 13 Ultra")
Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
 arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
index 79b438b40e87..7c9d80a39be8 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
@@ -728,7 +728,7 @@ &remoteproc_adsp {
 };
 
 &sleep_clk {
-	clock-frequency = <32000>;
+	clock-frequency = <32764>;
 };
 
 &tlmm {

-- 
2.56.1

