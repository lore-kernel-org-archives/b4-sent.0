From: David Heidelberg <david@ixit.cz>
Date: Mon, 07 Dec 2026 00:12:59 +0100
Subject: [PATCH v9 08/10] arm64: dts: qcom: pm660: Add haptics node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-pmi8998-haptics-v9-8-96f5d7ab4ee9@ixit.cz>
References: <20261207-qcom-pmi8998-haptics-v9-0-96f5d7ab4ee9@ixit.cz>
In-Reply-To: <20261207-qcom-pmi8998-haptics-v9-0-96f5d7ab4ee9@ixit.cz>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 David Heidelberg <david@ixit.cz>
Cc: Subbaraman Narayanamurthy <subbaraman.narayanamurthy@oss.qualcomm.com>, 
 Kamal Wadhwa <kamal.wadhwa@oss.qualcomm.com>, 
 Fenglin Wu <fenglin.wu@oss.qualcomm.com>, 
 Casey Connolly <casey@connolly.tech>, linux-arm-msm@vger.kernel.org, 
 linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, Andrey Derkach <gabin278@gmail.com>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1120; i=david@ixit.cz;
 h=from:subject:message-id; bh=p7SdrScr4t+bXSTFBThYLfzvu62MnoHJnx+IfCvmfGw=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrFev2KBCnWlkM88HT5vJ1seeKKCTSBYvt3pUJR
 0b+FmJZpbWJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxXr9gAKCRBgAj/E00kg
 clUJEACXOHYhubZWd6KHDhKAWA/AMsElYbSq3qYHb2ja4Z36A06fEwkHbnzgIwB5Lxmev9qda7y
 LCtoxCtLLWfmvT+ZSjJCNHXja2Y377PMLzXgaiGMpHXzQL9RBdV24Ue/0QpKsIOcp/nb/oe/+Tg
 yvusWFIGhJDFIuGBzwbEo8GAlnmmBfeHNdpWuXwLDUZ7j8JGamqWXdlcuIHUlRpZxyc9eVkltop
 QVWo7CF216P+rT3K5JzKcQgjc0ocv9RSoXdioPwT4jHVl+5tb5/AkTdqQskZh8sk5m/G4/CAfrH
 z8V4Uarnx9NdPsPM7tqGc9+EZ5Ccvzp9+LcvxLdUvuNAZWfawDVmg2YsF/FX3Y7t8+lZvL3bIXw
 e022fgPYUutP3UFjuBi2vg32+GOR8MLsNykGTLScn87O69hW/r4ZNpHzyA+mnlOW0M4Xk2rE/hj
 o6vzB96Ci88SgxNDgC6dpuGLLAvnUpROF6zLvFsOgG5avBdwf758aQyL7z051lpmZDJxszBpIWB
 /Oy+0wT2XVyJ7cyOxrrcmaTmcdEQbzUlcHb7prRVHQSrFKxbyzP5uFE9iRtOfF16IbqK3K9g2Op
 IaVLfH3ODmrp6iz6SmcHSSiLnUNjdwWKc/ECFFHYu/506gsJ85y6B73ZMHLX6nFeimu47aLRvRO
 GGNhHnomRf2U2zg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the haptics module of the PM660 PMIC at 0xc000 on USID 1. It stays
disabled until a board configures its actuator.

Tested-by: Andrey Derkach <gabin278@gmail.com> # on PM660 (Lenovo S5 Pro, ERM)
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/pm660.dtsi | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/pm660.dtsi b/arch/arm64/boot/dts/qcom/pm660.dtsi
index 156b2ddff0dcb..38cad38ef0bb3 100644
--- a/arch/arm64/boot/dts/qcom/pm660.dtsi
+++ b/arch/arm64/boot/dts/qcom/pm660.dtsi
@@ -220,10 +220,21 @@ pmic@1 {
 		compatible = "qcom,pm660", "qcom,spmi-pmic";
 		reg = <0x1 SPMI_USID>;
 		#address-cells = <1>;
 		#size-cells = <0>;
 
 		pm660_spmi_regulators: regulators {
 			compatible = "qcom,pm660-regulators";
 		};
+
+		pm660_haptics: haptics@c000 {
+			compatible = "qcom,pm660-haptics";
+			reg = <0xc000>;
+
+			interrupts = <0x1 0xc0 0x0 IRQ_TYPE_EDGE_RISING>,
+				     <0x1 0xc0 0x1 IRQ_TYPE_EDGE_BOTH>;
+			interrupt-names = "short", "play";
+
+			status = "disabled";
+		};
 	};
 };

-- 
2.55.0

