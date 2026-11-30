From: David Heidelberg <david@ixit.cz>
Date: Mon, 30 Nov 2026 01:13:56 +0100
Subject: [PATCH v8 9/9] arm64: dts: qcom: sdm660-xiaomi-lavender: Enable
 haptics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-qcom-pmi8998-haptics-v8-9-a64ecd72d3bb@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1826; i=david@ixit.cz;
 h=from:subject:message-id; bh=/0ACrjVri3GtWcZnRonAPW3rv+LrjXMbfgqlcmRgPXo=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDL/GEgZlpkDR8W46GZ56UKn3eyf7WYonMpnWs
 sVxybYFICOJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCawy/xgAKCRBgAj/E00kg
 cjlwD/0cJ2i9/OccpbL2MNcR8/XhysGGB2jslmbYjnAiWOwCFF369d8A7G5zYVrIYVa4pEa0EVY
 Yv+meihlJqs2qPOzK8tAEvn7zwQJrECHMRjmQ+Myo+hVktefQpQRJaLB47mRkeJuF+ZjTYe7eJ5
 uQ84HkP7lk6Lte+248liHC10x14lHfUlYJ/MoxBNhdhuBx+dms+00NMdGOkLjcaSjCeOCscHnFT
 Tg3lkc2xHCFu8/EGhC5VdmO2Ow0yucBh7t+lFatE2YDN5AyZk6Uw0XQgCu4uJEKi23RCFFl3R2L
 tPpprnLrDAgwTF0B8x/ZYc1zPIDyrZZja/jqB13pns65kibRhF6bVZTCvCf2HnIBcFEGcszMpSM
 Uvnt5CutauJabrSqJGi4+HlWn1PUdYnTT6WfNF1E6Xf+jHHh/r/o/GbcQbFSXYBShOvuTZhWkq0
 8yOy1CM/19u+2RZMuYblmMDLJOMWQC6NA2H607W8MupmZMi26GHoemS/b3ZQ42ig0lLRYbH/OTb
 aKTm+Atcav6rN56dhlqBXLcIEQmen8Ch3f901BGm2E7Go+D+BzbvfzD0NNifLhiDduzhu+dAqYW
 /R4O1wakNCy7clVnsZXH9h0yyDnxmXRnntJLIh/QebfQ5vH3wMj8dcOzcvX//gofJFqlz69+SAU
 +t+z4y9qbtvVjQA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Xiaomi Redmi Note 7 (lavender) uses an ERM vibrator driven by the
PM660 haptics module with up to 3132 mV (the vendor's 3200 mV rounded
down to the 116 mV step of VMAX) in direct mode and a 6665 us sample play
rate (the vendor's 6667 us rounded down to the 5 us step of RATE_CFG).

The downstream lavender-base.dtsi also sets qcom,lra-resonance-sig-shape,
which the vendor qti-haptics driver ignores for ERM actuators.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm660-xiaomi-lavender.dts | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm660-xiaomi-lavender.dts b/arch/arm64/boot/dts/qcom/sdm660-xiaomi-lavender.dts
index a9926ad6c6f9f..81d1289c98642 100644
--- a/arch/arm64/boot/dts/qcom/sdm660-xiaomi-lavender.dts
+++ b/arch/arm64/boot/dts/qcom/sdm660-xiaomi-lavender.dts
@@ -6,16 +6,17 @@
 
 /dts-v1/;
 
 #include "sdm660.dtsi"
 #include "pm660.dtsi"
 #include "pm660l.dtsi"
 #include <dt-bindings/input/input.h>
 #include <dt-bindings/input/gpio-keys.h>
+#include <dt-bindings/input/qcom,haptics.h>
 
 / {
 	model = "Xiaomi Redmi Note 7";
 	compatible = "xiaomi,lavender", "qcom,sdm660";
 	chassis-type = "handset";
 
 	aliases {
 		serial0 = &blsp1_uart2;
@@ -88,16 +89,26 @@ extcon_usb: extcon-usb {
 		id-gpios = <&tlmm 58 GPIO_ACTIVE_HIGH>;
 	};
 };
 
 &blsp1_uart2 {
 	status = "okay";
 };
 
+&pm660_haptics {
+	qcom,actuator-type = <QCOM_HAPTICS_ACTUATOR_ERM>;
+	qcom,vmax-microvolt = <3132000>;
+	qcom,play-mode = <QCOM_HAPTICS_PLAY_MODE_DIRECT>;
+	qcom,play-rate-us = <6665>;
+	qcom,brake-pattern = <0x3 0x3 0x0 0x0>;
+
+	status = "okay";
+};
+
 &pon_pwrkey {
 	status = "okay";
 };
 
 &pon_resin {
 	status = "okay";
 
 	linux,code = <KEY_VOLUMEDOWN>;

-- 
2.55.0

