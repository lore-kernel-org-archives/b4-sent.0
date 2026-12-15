From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Tue, 15 Dec 2026 18:16:05 +0100
Subject: [PATCH v2 6/6] arm64: dts: qcom: sm8550-xiaomi-ishtar: Drop the
 splash region comment
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-upstream-ishtar-dts-fixes-v2-6-a5883c2ebbc4@gmail.com>
References: <20261215-upstream-ishtar-dts-fixes-v2-0-a5883c2ebbc4@gmail.com>
In-Reply-To: <20261215-upstream-ishtar-dts-fixes-v2-0-a5883c2ebbc4@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797355004; l=901;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=zsUI76GxnlbHZgCbg5EcR3ciQj71W6RS91GkwvJNtIk=;
 b=+0t4jAKlcjp8mkvj7cPmi98AvQbnC22zX6lO1Oyr/imt5U/Z+HRj1X21o53jYzKM4331bZmLH
 PzvBZ1ha82BDa3bZjgxgxYpZZOkYSPcU3ZuLcWEen2J74iaChSKqBpb
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Drop a comment that asks for the splash memory region to be named
"splash_region", which its node name is not and does not need to be.

Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
 arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts | 4 ----
 1 file changed, 4 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
index 75d72cd1ff60..36c90ac86b6a 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
@@ -122,10 +122,6 @@ dump_display_mem: dump-display-region@a4a80000 {
 			no-map;
 		};
 
-		/*
-		 * The bootloader will only keep display hardware enabled
-		 * if this memory region is named exactly 'splash_region'
-		 */
 		splash-region@b8000000 {
 			reg = <0x0 0xb8000000 0x0 0x2b00000>;
 			no-map;

-- 
2.56.1

