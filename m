From: David Heidelberg <david@ixit.cz>
Date: Fri, 25 Dec 2026 20:28:56 +0100
Subject: [PATCH v2 4/4] arm64: dts: qcom: pmi8998: Add DCIN plugin
 interrupt to the charger
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-smbx-dcin-v2-4-fc07f2c9d1ab@ixit.cz>
References: <20261225-smbx-dcin-v2-0-fc07f2c9d1ab@ixit.cz>
In-Reply-To: <20261225-smbx-dcin-v2-0-fc07f2c9d1ab@ixit.cz>
To: Casey Connolly <casey.connolly@linaro.org>, 
 Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1367; i=david@ixit.cz;
 h=from:subject:message-id; bh=DYRzzNODB46rAK/Cw5BUHZnjMBd5GIhehrvvpEp7DT0=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrLsP43fcnouEhoj4M377VFtMjbdd6IeJpFQhHw
 j3h/ImTu4yJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCay7D+AAKCRBgAj/E00kg
 cnhMEACVsz7yPO1+5i2Oh5JkkOYUmfgzSCmVpYo0WMM91jsEjfwDQXNzFAKH5Z20giEqVqZygYq
 4hhn9UhgUisHflzCIQ6uV9NPW0XqiStqJxl6ZiOeRj47jqQex8dHojEpXPS2vdwePXhGmhWfs7H
 A9Sf1LFfa53TlXt00ySavrMSEI2wJj9ieltGNigZzubuUPr8h0n02Yz9RRsloXj3dEdp6eMlYgA
 7BwWX2vZ4oGoADy5qxs/acK6nVZD3ecJ0zX8uLCJqitcg+MK7dzna2rlmUhQHpi1sPbOvDS6q0L
 NYCqAsOGol4COWu4uWqFOqIfy/9x/Ox1NeBEpdp9oHHBza63dj43xdtkd2U0mJ7wOknGH7v15ix
 RxgMcD3lu+pSzEq5lUbVDGR6942u5fbGrwDlKgkqvXLghq/rzUu6hISGW7HX7U3VBu2p7f6nusV
 AFHWRjgypSVqD4rpJ0xpjZU0YOpdXlix6nj8x6jDGu40hdlyyGVMbP+MFvR0a1uNwMGVziznqvK
 qEIXnBDJ/uNCEgmsdD3qoQsTgVitn4pxmsBkAKrJp5ntbH9IsN0drvK9TvR6zYA/k4lydX2W/h1
 6fsDWF+4TXOv9GuVt0V/o6aF7qG7DA3wTcA4RTcA1a0B/zWzxYt3ygxm0wq8SgM7VDHCpQZD51b
 Ln7FiRZi8TQwq7g==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the DCIN plug-in interrupt so the charger driver can react to
supplies on the DCIN input, such as a wireless power receiver.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/pmi8998.dtsi | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/pmi8998.dtsi b/arch/arm64/boot/dts/qcom/pmi8998.dtsi
index c2e09179b1770..c08568af0e30d 100644
--- a/arch/arm64/boot/dts/qcom/pmi8998.dtsi
+++ b/arch/arm64/boot/dts/qcom/pmi8998.dtsi
@@ -12,22 +12,24 @@ pmi8998_lsid0: pmic@2 {
 		pmi8998_charger: charger@1000 {
 			compatible = "qcom,pmi8998-charger";
 			reg = <0x1000>;
 
 			interrupts = <0x2 0x13 0x4 IRQ_TYPE_EDGE_BOTH>,
 				     <0x2 0x12 0x2 IRQ_TYPE_EDGE_BOTH>,
 				     <0x2 0x16 0x1 IRQ_TYPE_EDGE_RISING>,
 				     <0x2 0x13 0x6 IRQ_TYPE_EDGE_RISING>,
-				     <0x2 0x10 0x1 IRQ_TYPE_EDGE_RISING>;
+				     <0x2 0x10 0x1 IRQ_TYPE_EDGE_RISING>,
+				     <0x2 0x14 0x4 IRQ_TYPE_EDGE_BOTH>;
 			interrupt-names = "usb-plugin",
 					  "bat-ov",
 					  "wdog-bark",
 					  "usbin-icl-change",
-					  "chg-state-change";
+					  "chg-state-change",
+					  "dcin-plugin";
 
 			io-channels = <&pmi8998_rradc 3>,
 				      <&pmi8998_rradc 4>;
 			io-channel-names = "usbin_i", "usbin_v";
 
 			status = "disabled";
 		};
 

-- 
2.55.0

