From: David Heidelberg <david@ixit.cz>
Date: Mon, 30 Nov 2026 01:13:55 +0100
Subject: [PATCH v8 8/9] arm64: dts: qcom: pm660: Add haptics node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-qcom-pmi8998-haptics-v8-8-a64ecd72d3bb@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1038; i=david@ixit.cz;
 h=from:subject:message-id; bh=aH/7D+12P099xOVYZgC1mCJhDNnZREwK2lnzWQ51/LI=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDL/GkrClYL8taixLZabsLZRzsLEpoGXNhYYIy
 xZRhK2V+t2JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCawy/xgAKCRBgAj/E00kg
 ctiED/4uiDA95t6OhzoIKTnbu5ZH6sVgev6Q64UDcN5650LoO6JYl1rspfV1E6x9lqf3i6VaXiY
 +VhFdst19AFIHAs+xS2mgZxl9RSDZBjUc8x9+xicL/YayuOuSc718DSGciFk/GaPD351P8Hd1tn
 3GmFZL0Er2gpnxvZx6a35q8o1hfbJbVQqMlEO1Er86ByvI/vApMWaiJfe7qffOUPiQa7aSmgqKI
 /ouDPORqI6O0hUhF1EOtVHjmO43v/jbqGac9VZOZDAX2d4rx9AWm5POFmaRisa12S1+LzFaPNJq
 nc5YHN2LKOeZjgyRMq5wwnWYtyjBUKV5l3/FP42mC4Lhx9bLLZ1SN+mggNOsdZRf7WDVQjeOinX
 fFjc6gyBDL1ALXg0Xo03zay4x88UNnZvkDi1c2H0nreV/WGQqmzoQ7/q1dLymFn6pv/w80JFPcJ
 s9WzMg22q8A/Tt2KKnq86TbkA2gUJIt2dSMs/wX/uOib3MVE6d4/3sLWlczdQzf4uHcrUHtz/ou
 5r9HmYZ2ZLHZxq1cnz1VRA4snCmMj7Scn29i26hcmZzRcIszF3FTalIkRp8qBOxofjfv1HLtCx+
 M818sm1j4HTLUk65oZs4WsLdEFCwKPW5f8gfy2IG5W9XQMaADseI/GsSpJQW4QmkN6k8F374gr6
 ipTR+TzrJz/scEg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the haptics module of the PM660 PMIC at 0xc000 on USID 1. It stays
disabled until a board configures its actuator.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/pm660.dtsi | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/pm660.dtsi b/arch/arm64/boot/dts/qcom/pm660.dtsi
index 156b2ddff0dcb..b1fcf39232267 100644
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
+			interrupts = <0x1 0xc0 0x0 IRQ_TYPE_EDGE_BOTH>,
+				     <0x1 0xc0 0x1 IRQ_TYPE_EDGE_BOTH>;
+			interrupt-names = "short", "play";
+
+			status = "disabled";
+		};
 	};
 };

-- 
2.55.0

