From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Fri, 25 Dec 2026 11:28:16 +0100
Subject: [PATCH 1/3] arm64: dts: qcom: sm8550-samsung-gts9wifi: Fix DMIC
 clock and pins
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-gts9wifi-microphones-v1-1-eb9857ca21d5@dxdmail.cc>
References: <20261225-gts9wifi-microphones-v1-0-eb9857ca21d5@dxdmail.cc>
In-Reply-To: <20261225-gts9wifi-microphones-v1-0-eb9857ca21d5@dxdmail.cc>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798194504; l=2064;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=0v37jZ8Xy0CA6kRP7BN+TdUg/fUCa+lwzLZYuDhHtVU=;
 b=wi+N0kdm7Bke1FzHvDl3PmdqJAEjHn0AWfpW4NUXrrrUTof+erRNN3fihI/CBy/zLl+kkPu7x
 A7JpL+daMB/BCpSJjOTsddVFX5F39akSJx35hc27iG3SQbfGGvhRX/M
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The vendor kernel records with a 2.4 MHz microphone clock instead of
4.8 MHz and drives the clock pins with 2 mA instead of 8 mA. Use its
values. Recording also worked with the old ones.

The tablet has three microphones, on DMIC1, DMIC3 and DMIC5. Drop the
unused DMIC6 and DMIC7 pins.

Fixes: 095234e83745 ("arm64: dts: qcom: sm8550: Add support for Samsung Galaxy Tab S9 Wi-Fi")
Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
 .../boot/dts/qcom/sm8550-samsung-gts9wifi.dts      | 35 ++++++++++------------
 1 file changed, 15 insertions(+), 20 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
index 4416d481eb76..81914e916080 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
@@ -478,6 +478,18 @@ &dispcc {
 	status = "disabled";
 };
 
+&dmic01_default {
+	clk-pins {
+		drive-strength = <2>;
+	};
+};
+
+&dmic23_default {
+	clk-pins {
+		drive-strength = <2>;
+	};
+};
+
 &gpi_dma1 {
 	status = "okay";
 };
@@ -639,7 +651,7 @@ dmic45_default: dmic45-default-state {
 		clk-pins {
 			pins = "gpio12";
 			function = "dmic3_clk";
-			drive-strength = <8>;
+			drive-strength = <2>;
 			output-high;
 		};
 
@@ -650,29 +662,12 @@ data-pins {
 			input-enable;
 		};
 	};
-
-	dmic67_default: dmic67-default-state {
-		clk-pins {
-			pins = "gpio17";
-			function = "dmic4_clk";
-			drive-strength = <8>;
-			output-high;
-		};
-
-		data-pins {
-			pins = "gpio18";
-			function = "dmic4_data";
-			drive-strength = <8>;
-			input-enable;
-		};
-	};
 };
 
 &lpass_vamacro {
-	pinctrl-0 = <&dmic01_default>, <&dmic23_default>,
-		    <&dmic45_default>, <&dmic67_default>;
+	pinctrl-0 = <&dmic01_default>, <&dmic23_default>, <&dmic45_default>;
 	pinctrl-names = "default";
-	qcom,dmic-sample-rate = <4800000>;
+	qcom,dmic-sample-rate = <2400000>;
 	vdd-micb-supply = <&vreg_l10b_1p8>;
 
 	status = "okay";

-- 
2.56.1

