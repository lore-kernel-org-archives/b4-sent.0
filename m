From: David Heidelberg <david@ixit.cz>
Date: Wed, 09 Dec 2026 02:15:54 +0100
Subject: [PATCH 05/10] arm64: dts: qcom: pm660: Add fuel gauge node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-qcom-ported-fuel-gauge-v1-5-44e9c345ec53@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2325; i=david@ixit.cz;
 h=from:subject:message-id; bh=Gjdf/ahJltQSh9Rvf3VCITOToa9h8agUCfPQlfIAQzc=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGKvSuzC+ibbt+c6sc9LbNty08TuidRyo5brGx
 TaLTOgHDV6JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxir0gAKCRBgAj/E00kg
 chtREACHUFRVYuZ85dWWEVSEauaqAzagdXycrIpvTGswnSn/LpVIABm5Kg7MBt2JPgJZJrgNHGz
 N4JBZu3OnXPi8SYyydL/HFR9HVkGjwTtphA4TB8vMt8vXqUmVgRbDsE64Mn21RTkUVOVRUymPSp
 Y+Mukn61TI9mSp8DFgoyaXqVTLDr0TImw/ho+C12rfz6RpKtHY/g+TBZDUeQZxufUEVGE+7Bblj
 DbXEAzfwAAatO022eB7U4WcXG+2TFBa8oakB+96exZVacB2MfVCDJc2b4Mqanbn0UA8pCCQLsza
 rgTtWAh0toK6zCJMlKbYWk4WwdWRk8XUbgFfitSBWAb1efwWvPyjAX6fvlSrUobs9L/xaILRB3X
 IfX8JgK1c1dqjVV6BfMRI5eCrUoV2uWSScK32xbLWMgLJsQ+ArD54EJIjR8BcH78kn6Q8KFfR8Q
 inYqUfrNyk9FkdRTD/BgFx9rhF8jC7/MzWH1m0rwFQhA+btvEfzUsIEWloOMW4EoD+omH6pt0mr
 BUhU5NTI1l1U/irN73CJvfj+erpsmhqU8x9QfTL3gwREjO4WxvEhl8YRrp5K0c/d0VFY1oa5FWZ
 lcm90JUwXuy5OLt/2FgYv89diXgEqrTygnoKTWa9/4NGy16HAaCf3IXf9G6V51lY72hZ0NE11y9
 oqVRX35sCM6N7zQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the full Gen3 fuel gauge node (fuel-gauge@4000) to PM660 including
BATT_SOC, BATT_INFO, and MEM_IF register regions, all 16 hardware
interrupts, and the RRADC batt-id and die-temp IIO channels.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/pm660.dtsi | 37 +++++++++++++++++++++++++++++++++++++
 1 file changed, 37 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/pm660.dtsi b/arch/arm64/boot/dts/qcom/pm660.dtsi
index ef448a87fb26b..e132c2be367da 100644
--- a/arch/arm64/boot/dts/qcom/pm660.dtsi
+++ b/arch/arm64/boot/dts/qcom/pm660.dtsi
@@ -204,16 +204,53 @@ channel@83 {
 			channel@85 {
 				reg = <ADC5_VCOIN>;
 				qcom,decimation = <1024>;
 				qcom,pre-scaling = <1 3>;
 				label = "vcoin";
 			};
 		};
 
+		pm660_fg: fuel-gauge@4000 {
+			compatible = "qcom,pm660-fg";
+			reg = <0x4000>, <0x4100>, <0x4400>;
+			reg-names = "batt-soc", "batt-info", "mem-if";
+
+			interrupts = <0x0 0x40 0x0 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x40 0x1 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x40 0x2 IRQ_TYPE_EDGE_RISING>,
+				     <0x0 0x40 0x3 IRQ_TYPE_EDGE_RISING>,
+				     <0x0 0x40 0x4 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x40 0x5 IRQ_TYPE_EDGE_RISING>,
+				     <0x0 0x40 0x6 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x40 0x7 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x41 0x0 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x41 0x1 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x41 0x2 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x41 0x3 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x41 0x6 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x44 0x0 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x44 0x1 IRQ_TYPE_EDGE_BOTH>,
+				     <0x0 0x44 0x2 IRQ_TYPE_EDGE_BOTH>;
+			interrupt-names = "soc-update", "soc-ready",
+					  "bsoc-delta", "msoc-delta",
+					  "msoc-low", "msoc-empty",
+					  "msoc-high", "msoc-full",
+					  "vbatt-pred-delta", "vbatt-low",
+					  "esr-delta", "batt-missing",
+					  "batt-temp-delta",
+					  "ima-rdy", "mem-xcp", "dma-grant";
+
+			io-channels = <&pm660_rradc 0>,
+				      <&pm660_rradc 7>;
+			io-channel-names = "batt-id", "die-temp";
+
+			status = "disabled";
+		};
+
 		pm660_rradc: adc@4500 {
 			compatible = "qcom,pm660-rradc";
 			reg = <0x4500>;
 			#io-channel-cells = <1>;
 
 			status = "disabled";
 		};
 

-- 
2.55.0

