From: David Heidelberg <david@ixit.cz>
Date: Mon, 07 Dec 2026 00:12:56 +0100
Subject: [PATCH v9 05/10] arm64: dts: qcom: sdm845-oneplus: Enable haptics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-pmi8998-haptics-v9-5-96f5d7ab4ee9@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1929; i=david@ixit.cz;
 h=from:subject:message-id; bh=KslHDlOCvTvwcJFcF0391H/SkYXslJpT4gtl0a2NIcg=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrFev2ELHWhKuzv5G+0yE7reJh2Vuewtm8DtVnN
 f6nuT9nd1GJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxXr9gAKCRBgAj/E00kg
 cliHEACzi+k1CUrTkZ+1bmlK2tzo5Xt6fkZAtQWgP3lUNidZ9vRT6MVbgmCEkF7J2FeEGpr5/SK
 JKgXTnc1edr0e9UG6f6A93+GrVJFGUM2emXsNb7GthEypw7kIbahIxTq9X270/SKJ29i/2TnnVT
 FqN2Hdy/HSMcOHqSrzVqXdSBzzuh+qoUtVTNqCSYPnp+usji9OoyYK56lOUVDEbvr1cvCY9A3tz
 oye65XlG5HCMWY9f5bjqpJU+UfdlZH611jNp0sDrGyGusKDMJi8nWMSDfmFG/9qDj/O8q4LY61F
 cAx4xU9n72M+LpObb43MX03wfvvK7FcOzQMl8+Y4GkShnFqdcJx1nDeq97YcKjtU1DsLLCHWNyg
 HzoQOWbStmLabF5AvcKAtruSJVdwCDvjLsFNMUJwIZOZzzTKO8BRdevyqYh82FyXaOFC4S66wDn
 kJpWnMefPb2A66n84F0QrRcsAYScqzz0L+/Lskv3+9K0FrvX/kzhl0C/qTSdx2QFGV+BGavD231
 +0+rf0tHhvxngwsxyxTrcbR6NeKD35KCUVxu6jdu6Y7FZWmcvIyxTd3sJIB5/sDGY8qa9Ttd12J
 KvNvUHsoyMbjONGZX+Rn6Rj1WqQO7nwVbFM0REm5ueXDtiGddd7/rRWUfmw98W9WO7CmMmCtw9z
 xGGBfKwd1RWUhtg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OnePlus 6 and 6T use an LRA resonating at 235 Hz, a 4255 us period,
driven with up to 2088 mV as in the vendor device tree.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi
index 1df09da3c4d71..9c3fa18c57af3 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi
@@ -4,16 +4,17 @@
  *
  * Copyright (c) 2020, The Linux Foundation. All rights reserved.
  */
 
 /dts-v1/;
 
 #include <dt-bindings/arm/qcom,ids.h>
 #include <dt-bindings/input/linux-event-codes.h>
+#include <dt-bindings/input/qcom,haptics.h>
 #include <dt-bindings/leds/common.h>
 #include <dt-bindings/regulator/qcom,rpmh-regulator.h>
 #include <dt-bindings/sound/qcom,q6afe.h>
 #include <dt-bindings/sound/qcom,q6asm.h>
 
 #include "sdm845.dtsi"
 #include "sdm845-wcd9340.dtsi"
 #include "pm8998.dtsi"
@@ -660,16 +661,30 @@ led-1 {
 		color = <LED_COLOR_ID_YELLOW>;
 		led-sources = <2>;
 		led-max-microamp = <500000>;
 		flash-max-microamp = <1500000>;
 		flash-max-timeout-us = <1280000>;
 	};
 };
 
+&pmi8998_haptics {
+	qcom,lra-period-us = <4255>;
+	qcom,vmax-microvolt = <2088000>;
+	qcom,lra-auto-res-mode = <QCOM_LRA_AUTO_RES_MODE_ZXD_EOP>;
+	qcom,lra-res-cal-period = <32>;
+	qcom,wave-shape = <QCOM_HAPTICS_WAVE_SHAPE_SINE>;
+	qcom,lra-high-z = <QCOM_HAPTICS_LRA_HIGH_Z_OPT1>;
+	qcom,brake-pattern = <0x3 0x3 0x3 0x3>;
+	qcom,drive-period-min-variation-percent = <5>;
+	qcom,drive-period-max-variation-percent = <5>;
+
+	status = "okay";
+};
+
 &q6afedai {
 	dai@22 {
 		reg = <QUATERNARY_MI2S_RX>;
 		qcom,sd-lines = <1>;
 	};
 
 	dai@23 {
 		reg = <QUATERNARY_MI2S_TX>;

-- 
2.55.0

