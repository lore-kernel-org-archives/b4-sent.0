From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Wed, 09 Dec 2026 19:15:50 +0100
Subject: [PATCH 5/5] arm64: dts: qcom: sm8550-xiaomi-ishtar: Rename the
 VPH_PWR regulator node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-upstream-ishtar-dts-fixes-v1-5-361388b8e19c@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796840151; l=1881;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=ZaV0tP9TZgvOf2Cb4nUU11SMJVFljOKPhGh4BtUQarc=;
 b=HM+pGCBhPTlDsqJ0b3sVS+ec4p26qr8Lpy09TUHWnanece5HumjnI1DW0r+BAPImYpQysuxb9
 ctMt51zf21CDN0x5PSRClz3wx072xoERYmPeOB0Y2mP+f8u6pxNrpWt
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixed regulator nodes are named regulator-*: rename vph-pwr-regulator
and move it into place. Also drop a comment that asks for the splash
memory region to be named "splash_region", which its node name is not
and does not need to be.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
 arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts | 24 ++++++++++-------------
 1 file changed, 10 insertions(+), 14 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
index 7c9d80a39be8..36c90ac86b6a 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
@@ -101,6 +101,16 @@ pmic_glink_sbu: endpoint {
 		};
 	};
 
+	vph_pwr: regulator-vph-pwr {
+		compatible = "regulator-fixed";
+		regulator-name = "vph_pwr";
+		regulator-min-microvolt = <3700000>;
+		regulator-max-microvolt = <3700000>;
+
+		regulator-always-on;
+		regulator-boot-on;
+	};
+
 	reserved-memory {
 		xbl_ramdump_mem: xbl-ramdump-region@81200000 {
 			reg = <0x0 0x81200000 0x0 0x280000>;
@@ -112,10 +122,6 @@ dump_display_mem: dump-display-region@a4a80000 {
 			no-map;
 		};
 
-		/*
-		 * The bootloader will only keep display hardware enabled
-		 * if this memory region is named exactly 'splash_region'
-		 */
 		splash-region@b8000000 {
 			reg = <0x0 0xb8000000 0x0 0x2b00000>;
 			no-map;
@@ -131,16 +137,6 @@ thermal-zones {
 		/delete-node/ pm8010-n-thermal;
 	};
 
-	vph_pwr: vph-pwr-regulator {
-		compatible = "regulator-fixed";
-		regulator-name = "vph_pwr";
-		regulator-min-microvolt = <3700000>;
-		regulator-max-microvolt = <3700000>;
-
-		regulator-always-on;
-		regulator-boot-on;
-	};
-
 	wcn7850-pmu {
 		compatible = "qcom,wcn7850-pmu";
 

-- 
2.56.1

