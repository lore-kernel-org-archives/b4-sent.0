From: David Heidelberg <david@ixit.cz>
Date: Mon, 30 Nov 2026 01:13:51 +0100
Subject: [PATCH v8 4/9] arm64: dts: qcom: pmi8998: Add haptics node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-qcom-pmi8998-haptics-v8-4-a64ecd72d3bb@ixit.cz>
References: <20261130-qcom-pmi8998-haptics-v8-0-a64ecd72d3bb@ixit.cz>
In-Reply-To: <20261130-qcom-pmi8998-haptics-v8-0-a64ecd72d3bb@ixit.cz>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 David Heidelberg <david@ixit.cz>
Cc: David Collins <david.collins@oss.qualcomm.com>, 
 Subbaraman Narayanamurthy <subbaraman.narayanamurthy@oss.qualcomm.com>, 
 Kamal Wadhwa <kamal.wadhwa@oss.qualcomm.com>, 
 Fenglin Wu <fenglin.wu@oss.qualcomm.com>, 
 Casey Connolly <casey@connolly.tech>, linux-arm-msm@vger.kernel.org, 
 linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1271; i=david@ixit.cz;
 h=from:subject:message-id; bh=7hfRM1i2W3CWdkenbG0Yl/RbZumEJEW2Ng29gaA6d7E=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDL/FuFEuv/fuFr5PMFY0a6BlmF/HcF6tMDfbg
 cPi3ueOjJ+JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCawy/xQAKCRBgAj/E00kg
 cgXyD/0cIn6g2zTR/ctWPIH2jWZgVj43Q0eekZRJ0NgMZh5AzjaWw6fLDmioZbNAXmZAvuV8Tim
 jm8wXBe7SG5pFROBAWDGJUqdwpLsypqLUKTY9td0cpe8ps1Pfm25pHt6Dn8J4wj1CPYApSLH5qI
 ZIYXadmw5KBLiEkk/W8D0L6/IxZ5XOi2YBpdn4ltfcVNQ5DzoLcl+SorOa4p2lxoIecdlaf6VsC
 L9xt2Y0U5FopugfXO13y4vWYiwiFKPIaGdJ7qeTYykHt/CxKJdVkD164Pjfg7+xZqdoPzjzeQfV
 6sP5f52YbLhDw26W/Kb6cTV4ntD2YKye8ZMZHa7aNT8mOMLIkN1uC4lzOqQ2O17hTSkRdq5dWEr
 2L4NE2GlG/Rf36n0hV6fnToLkqBXXoBBmhEEQzxyQjIlsekvAwWVurh14340CvU7Ix3AgX/Xn08
 vXlwxQ1iiJD1T1ckZVq20v1zQd14iViuI5o6Btj1mmW5kI3D5PSumcUmw9Q4xAReKy68CoFKOCc
 dWCdc1WJXDsI13uPagej280FkMhsYXoN2Dji7o6mD/ytYNbwFvur5xBE7SdBDYG5KQDIVW6CxYK
 LPGb0ijJkfqV1cO+1RbCV0QjmoZVjlc4pgWdC/iTbNkfZ2zUnDfbCtrN2psb1NSERf0fgF+IBrg
 03tIn1Uju8HnDDQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the haptics module of the PMI8998 PMIC. It stays disabled until a
board configures its actuator.

Co-developed-by: Casey Connolly <casey@connolly.tech>
Signed-off-by: Casey Connolly <casey@connolly.tech>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/pmi8998.dtsi | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/pmi8998.dtsi b/arch/arm64/boot/dts/qcom/pmi8998.dtsi
index cd3f0790fd420..5489602843119 100644
--- a/arch/arm64/boot/dts/qcom/pmi8998.dtsi
+++ b/arch/arm64/boot/dts/qcom/pmi8998.dtsi
@@ -73,16 +73,27 @@ pmi8998_lpg: pwm {
 
 			#address-cells = <1>;
 			#size-cells = <0>;
 			#pwm-cells = <2>;
 
 			status = "disabled";
 		};
 
+		pmi8998_haptics: haptics@c000 {
+			compatible = "qcom,pmi8998-haptics";
+			reg = <0xc000>;
+
+			interrupts = <0x3 0xc0 0x0 IRQ_TYPE_EDGE_BOTH>,
+				     <0x3 0xc0 0x1 IRQ_TYPE_EDGE_BOTH>;
+			interrupt-names = "short", "play";
+
+			status = "disabled";
+		};
+
 		pmi8998_flash: led-controller@d300 {
 			compatible = "qcom,pmi8998-flash-led", "qcom,spmi-flash-led";
 			reg = <0xd300>;
 			status = "disabled";
 		};
 
 		pmi8998_wled: leds@d800 {
 			compatible = "qcom,pmi8998-wled";

-- 
2.55.0

