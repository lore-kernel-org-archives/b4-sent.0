From: David Heidelberg <david@ixit.cz>
Date: Mon, 07 Dec 2026 00:12:55 +0100
Subject: [PATCH v9 04/10] arm64: dts: qcom: pmi8998: Add haptics node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-pmi8998-haptics-v9-4-96f5d7ab4ee9@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1273; i=david@ixit.cz;
 h=from:subject:message-id; bh=Qj4+OSP3bzlv8AV76FVoHBTKZnRgkVKgDZV3yq9CqtM=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrFev2sL/Fr8iDWDQt7/CP5I2xqHgpeDd2pNUmM
 GFPDdLeFAeJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxXr9gAKCRBgAj/E00kg
 ckSjD/9FExlvlXNAlVVHZYvRHIr64JVOyzIGFmX4vefVEkvo5tY95PVvdi+efbQiNUQmma9oPrK
 Tb/eX8dRMI/iDsQ8eSkqtvV9hC2PeR2vLY3kvwl7m0RbyAeHcf9fMs8BBxrSjxn4nVrIlfRaT5X
 +gfRhS2HgCFg9Gf4/m+wHLRzxMwiEWHAD16QNIx613rog33GMh/gWHYNKDWRicNf4vhLeU2JyNt
 9T2VfA65gtGneuWjVO0gyf6tkoSVrL7d5gBHrPcel3NJcHV6q/lNnnHoyX00chbRoS/zOyWTxVC
 2tqNjLDUX5jWthC6lAJlTCOU0IS9imqJymAgsArAPIqXJ323a7+RMn/+AtD2Kfn9WJvIhBhAhRs
 iT6HCWQRQ0ZR6S79FaazMurDDfiVmxGpTtBfwI4CVSOe85BcsIlkJPSRFZQhHEHuT28VkgU4hKd
 7wRrMfqn4xnfN67Sz0yIY42N/0ro1ZAtjQhFHEFfp8I8FsMVDHhVTbgGH3O9QbitrqUliYSSsOg
 ENCQuE+acsqrVhBaF7p6jQo8TXuZ0bn2NIoFHYaat6Jd+tR6kWDbin5+KbYgO0MjUjSNqHi/ZSV
 /NDfYjG7jEJexNeLoum+ekrt7jgmGr/95nVThwPS6ikf5D1zTUAxGY7cdeD/0eIBPywEnHrpepZ
 vtolaCcb/LqjSdA==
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
index cd3f0790fd420..05d3a56ac3f9c 100644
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
+			interrupts = <0x3 0xc0 0x0 IRQ_TYPE_EDGE_RISING>,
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

