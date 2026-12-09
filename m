From: David Heidelberg <david@ixit.cz>
Date: Wed, 09 Dec 2026 02:15:53 +0100
Subject: [PATCH 04/10] arm64: dts: qcom: pmi8998: Add fuel gauge node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-qcom-ported-fuel-gauge-v1-4-44e9c345ec53@ixit.cz>
References: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
In-Reply-To: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Richard Acayan <mailingradian@gmail.com>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>, linux-arm-msm@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2490; i=david@ixit.cz;
 h=from:subject:message-id; bh=Ib7F8xYIw3ADEri8a/lOSSMkZokuGlW2JJeGSzUMSA8=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGKvS3+9s+diui06v2iSXi7NwKUsgGX9Hs3L93
 v1sb0t+XN+JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxir0gAKCRBgAj/E00kg
 csVkD/0X9OnadhDy6cLrzTYy1ZjNo+EoGv2/g2cJ0ku3M7iNAkU0E9UYzZHsWEgOtoc9cwslpix
 wjG5FNCjOd/k6Kbq8kPqcQrI9WM7+wFLd5nFDM8NizD7ha3AJlcXLIm+0UCyvRsvla2h5DUl8y3
 XHve37I4qaZ5rQWuIew7JC63e1P5M0j0pTpYR/HktJO2yGC/1cNTTDLDUVLeLRio1g4B58O1FKR
 p2HARCHatd1Dq5LiMKmlpw7j1Kh7HhQrE5+O0tLPACzOZ2xocpY1vF/TceztP9PDClfp5SqLZIs
 ADK4lwGxf50pnoJHyR8uXU1nPPfOUwVdgKncoxcVzJ3HuEUjqhF3To2Ho0UX45vOko4WMjoSzoo
 o0gIeiNCvp5nBKUFWFyirG6XBl/tIuEAAytccm3aU/u5OUu1xqr9TNIF+voI4IBEqm7Fm/DSQI5
 J/6Z+EMDMXnorutMjZ52PvRJEEbkdfzs1mn1DBmVJktjFgrpqAcZkRpLwHWroet6ZgW3xH8pral
 j3u1wG30lGC7y8pipjSYnMRtkn7nAQ3wnrX9wFaqf5vA1FIdy95UUC8tdxa4rNG2/lvEB33Tpi+
 BmQLYUv2BuSWFN4MDJvGTZDP/9KYg49SAERG8YI2XqO+z6RC60TwMeipbFw4Uk/bU0QruA3PiNh
 PKpVdBb+qh8M2Ng==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the full Gen3 fuel gauge node (fuel-gauge@4000) to PMI8998 including
BATT_SOC, BATT_INFO, MEM_IF, and DMA0-DMA2 register regions, all 16
hardware interrupts, and the RRADC batt-id IIO channel.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/pmi8998.dtsi | 38 +++++++++++++++++++++++++++++++++++
 1 file changed, 38 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/pmi8998.dtsi b/arch/arm64/boot/dts/qcom/pmi8998.dtsi
index c2e09179b1770..08002e18e4685 100644
--- a/arch/arm64/boot/dts/qcom/pmi8998.dtsi
+++ b/arch/arm64/boot/dts/qcom/pmi8998.dtsi
@@ -33,16 +33,54 @@ pmi8998_charger: charger@1000 {
 
 		pmi8998_vbus: usb-vbus-regulator@1100 {
 			compatible = "qcom,pmi8998-vbus-reg";
 			reg = <0x1100>;
 
 			status = "disabled";
 		};
 
+		pmi8998_fg: fuel-gauge@4000 {
+			compatible = "qcom,pmi8998-fg";
+			reg = <0x4000>, <0x4100>, <0x4400>,
+			      <0x4800>, <0x4900>, <0x4a00>;
+			reg-names = "batt-soc", "batt-info", "mem-if",
+				    "dma0", "dma1", "dma2";
+
+			interrupts = <0x2 0x40 0x0 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x40 0x1 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x40 0x2 IRQ_TYPE_EDGE_RISING>,
+				     <0x2 0x40 0x3 IRQ_TYPE_EDGE_RISING>,
+				     <0x2 0x40 0x4 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x40 0x5 IRQ_TYPE_EDGE_RISING>,
+				     <0x2 0x40 0x6 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x40 0x7 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x41 0x0 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x41 0x1 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x41 0x2 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x41 0x3 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x41 0x6 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x44 0x0 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x44 0x1 IRQ_TYPE_EDGE_BOTH>,
+				     <0x2 0x44 0x2 IRQ_TYPE_EDGE_RISING>;
+			interrupt-names = "soc-update", "soc-ready",
+					  "bsoc-delta", "msoc-delta",
+					  "msoc-low", "msoc-empty",
+					  "msoc-high", "msoc-full",
+					  "vbatt-pred-delta", "vbatt-low",
+					  "esr-delta", "batt-missing",
+					  "batt-temp-delta",
+					  "ima-rdy", "mem-xcp", "dma-grant";
+
+			io-channels = <&pmi8998_rradc 0>;
+			io-channel-names = "batt-id";
+
+			status = "disabled";
+		};
+
 		pmi8998_gpios: gpio@c000 {
 			compatible = "qcom,pmi8998-gpio", "qcom,spmi-gpio";
 			reg = <0xc000>;
 			gpio-controller;
 			gpio-ranges = <&pmi8998_gpios 0 0 14>;
 			#gpio-cells = <2>;
 			interrupt-controller;
 			#interrupt-cells = <2>;

-- 
2.55.0

