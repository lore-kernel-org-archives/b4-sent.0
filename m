From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Tue, 15 Dec 2026 18:16:00 +0100
Subject: [PATCH v2 1/6] arm64: dts: qcom: sm8550-xiaomi-ishtar: Drop the
 overlapping AOP image region
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-upstream-ishtar-dts-fixes-v2-1-a5883c2ebbc4@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797355004; l=1143;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=Q9OiehRwiSFZglCbltL05lDxJcenyheKQC+U0OtZngw=;
 b=QZfmiSm2Hmljz4+kV/bZqXhnQlVlU+e5V+M0vHut49fIHF8XSBmLM6md3srqk8wqtXm0XlIjb
 nH3e1KEDmXqBI7u/TorSMPCaaw5H6dIkozr53abtoFL2TVMu5cc0BTv
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AOP image carveout at 0x81c00000 lies inside the xbl-dt-log-merged
region (0x81a00000-0x81c60000) that sm8550.dtsi already reserves, and
the kernel reports "OF: reserved mem: OVERLAP DETECTED!" at every boot.
Drop the duplicate; the memory stays reserved.

Fixes: d8c28a57051b ("arm64: dts: qcom: Add Xiaomi 13 Ultra")
Reviewed-by: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
 arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts | 5 -----
 1 file changed, 5 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
index 29260a2145d7..52aca77b494a 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
@@ -107,11 +107,6 @@ xbl_ramdump_mem: xbl-ramdump-region@81200000 {
 			no-map;
 		};
 
-		aop_image_mem: aop-image-region@81c00000 {
-			reg = <0x0 0x81c00000 0x0 0x60000>;
-			no-map;
-		};
-
 		dump_display_mem: dump-display-region@a4a80000 {
 			reg = <0x0 0xa4a80000 0x0 0x800>;
 			no-map;

-- 
2.56.1

