From: David Heidelberg <david@ixit.cz>
Date: Mon, 07 Dec 2026 00:13:00 +0100
Subject: [PATCH v9 09/10] arm64: dts: qcom: sdm660-xiaomi-lavender: Enable
 haptics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-pmi8998-haptics-v9-9-96f5d7ab4ee9@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1810; i=david@ixit.cz;
 h=from:subject:message-id; bh=2PDwloorJXLSpRr4S5CsiixynVUiHFMGH7Kspn+1idQ=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrFev2NXAHN53nEACTrjHUwLulbU219hbkppHYq
 cm0d3zrZw2JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxXr9gAKCRBgAj/E00kg
 cuvYEADBEHo4Obwx3csKBxXIJ0mC4+DuXFbEN/27gtXygvWytO6pO83BiNT1WAi60mB2voy+HLr
 ZsvpimUJvibAr2wxFynNrs7O+JcEKHj0PyEiXW2hOFiJ7nwBrNI/AiDdIo6XIn34XTm2sdPnhZ+
 249c8/jBknHWp88SguISQ+QhJgm1QHa6t+GKbboVHpGLfBw1mSKjhH7AE3Kdtg9dSQ7ENQKUJyc
 6o+jpHnX2wlSRJLE2UZz5qDkwqNHVOZ1v37Jy6ca1SmJ+JVrqFqOs3eUa0gNX/EyPjdv6zh6+yn
 wwEiHAOitsPHO6MZ8Fru0FT9zGsueOAlzVRYU0whYVnn6EZnlIgfrw/C1PJ9IXosQ8+MUm0tZDJ
 aYLnCAquSM3Qu4xKN1/VLQLvfMqJNhtaNIa8tvMFoWf+qL6Xi6z0JQIqdGryU99gYQFHmc9AMsY
 RTn0bOG0ayhcu97lHSfJOrlnUzWI4obFewsSM+aYORh0dqzUKPbuRkSfvRlpb0/8XVY3vJn4GBq
 6dcJiw8tD7764wa3u55w3cCsKzPfVUQmVk+jYZmYl3GJP4Hm4ve+8MWY1KNg9WrPMbYVqfAULWT
 XuDNWBpEqzGkKw/pOeJHBRpyH/FSATLwac7VkLhXstWjPC00pHpuvkZ1R5sSA8RP8MEWEYHJQo0
 n6KN7ihZxdEd/xg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Xiaomi Redmi Note 7 (lavender) uses an ERM vibrator driven by the
PM660 haptics module with up to 3132 mV (the vendor's 3200 mV rounded
down to the 116 mV step of VMAX) and a 6665 us drive period (the vendor's
6667 us rounded down to the 5 us step of RATE_CFG).

The downstream lavender-base.dtsi also sets qcom,lra-resonance-sig-shape,
which the vendor qti-haptics driver ignores for ERM actuators.

Tested-by: Alexey Minnekhanov <alexeymin@minlexx.ru>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm660-xiaomi-lavender.dts | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm660-xiaomi-lavender.dts b/arch/arm64/boot/dts/qcom/sdm660-xiaomi-lavender.dts
index a9926ad6c6f9f..505c024a32c91 100644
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
@@ -88,16 +89,25 @@ extcon_usb: extcon-usb {
 		id-gpios = <&tlmm 58 GPIO_ACTIVE_HIGH>;
 	};
 };
 
 &blsp1_uart2 {
 	status = "okay";
 };
 
+&pm660_haptics {
+	qcom,actuator-type = <QCOM_HAPTICS_ACTUATOR_ERM>;
+	qcom,vmax-microvolt = <3132000>;
+	qcom,drive-period-us = <6665>;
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

