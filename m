From: David Heidelberg <david@ixit.cz>
Date: Mon, 30 Nov 2026 01:13:53 +0100
Subject: [PATCH v8 6/9] arm64: dts: qcom: sdm845-xiaomi-beryllium: Enable
 haptics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-qcom-pmi8998-haptics-v8-6-a64ecd72d3bb@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1949; i=david@ixit.cz;
 h=from:subject:message-id; bh=TEtvhECtI/ftrvDfB3vOH+4dFr19QBGFmXFUa//0G1E=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDL/FMXesPtk4xkrEe2Ch4o6P5uLfeotZJwtjX
 5Xyq5A7ueSJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCawy/xQAKCRBgAj/E00kg
 cm/nD/400BVm4/teD94Bo6O2+T5Dva6Jl5RxIXXdr7YPd4w0fzr2w4dbSvEUz0bg+F30usy83XO
 wJgTbsUQ+FI2B4m7M2oYLGZHrazRldowfBfynZ2ePtRQ8WnVFMl1RI2vBN2ziGhWnwwEuWA92x4
 wbSqmTPgDh7CMGloHAsBgRx+n29gfxvUaMUFt2zat11SyonM1U1p+Kwcq0sLy4pIB118toCI+DL
 lYNG2lQ4L+bZZJyFlGKwi5McvybKQsQiATwrhIhPMo6tHxm7gax7K/LY6kaNVlInOGl2oYbrXYI
 fAORVuRdC2FjZPimN38rWkJxueWoBuXPhWHCdfWGtRu9h+DQB3WtrbZThHoDEb8M7USsYhprT3e
 L1DDCZ+7tshx/BZiV7bNcHEopPj7/eHQQUgSeqJ8eVhSNfPsMStjq6eMVdIurI3UzEU0xO2VnHU
 a17wufnyvL1SMtusJCkNs0dbSDVImV26DnZiXw0Aq2A2vkhlS6KJyF95n5bxwVQUNp5xGDFntLz
 NiIH4WiGQvQlOseGhcY3mG8hZp8C3DyHYZwz6dRjJ8Tjxg6pnu8mL6Gc2Ri+vfVQp+/G3lKQC7X
 3ZHr4arWkFwIIsFWSFrY1D5trjI5OQbkAEo2JcdqscvvhCbauPr+FiYRjluHpoLyx1Ohq6Fax2V
 kuZMlPuNBdTG4kg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Poco F1 uses an LRA resonating at 205 Hz, a 4875 us period rounded
to the 5 us step of the RATE_CFG registers, driven with up to 2784 mV,
the vendor's 2812 mV rounded down to the 116 mV step of VMAX.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 .../arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi
index d57851b0b9419..0b9940027caf7 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi
@@ -1,13 +1,14 @@
 // SPDX-License-Identifier: GPL-2.0
 
 /dts-v1/;
 
 #include <dt-bindings/arm/qcom,ids.h>
+#include <dt-bindings/input/qcom,haptics.h>
 #include <dt-bindings/leds/common.h>
 #include <dt-bindings/pinctrl/qcom,pmic-gpio.h>
 #include <dt-bindings/regulator/qcom,rpmh-regulator.h>
 #include <dt-bindings/sound/qcom,q6afe.h>
 #include <dt-bindings/sound/qcom,q6asm.h>
 #include "sdm845.dtsi"
 #include "sdm845-wcd9340.dtsi"
 #include "pm8998.dtsi"
@@ -413,16 +414,28 @@ led-1 {
 		color = <LED_COLOR_ID_YELLOW>;
 		led-sources = <2>;
 		led-max-microamp = <500000>;
 		flash-max-microamp = <1500000>;
 		flash-max-timeout-us = <1280000>;
 	};
 };
 
+&pmi8998_haptics {
+	qcom,lra-period-us = <4875>;
+	qcom,vmax-microvolt = <2784000>;
+	qcom,lra-auto-res-mode = <QCOM_LRA_AUTO_RES_MODE_QWD>;
+	qcom,lra-res-cal-period = <4>;
+	qcom,play-mode = <QCOM_HAPTICS_PLAY_MODE_BUFFER>;
+	qcom,wave-shape = <QCOM_HAPTICS_WAVE_SHAPE_SINE>;
+	qcom,lra-high-z = <QCOM_HAPTICS_LRA_HIGH_Z_OPT1>;
+
+	status = "okay";
+};
+
 &pm8998_resin {
 	linux,code = <KEY_VOLUMEDOWN>;
 	status = "okay";
 };
 
 /* QUAT I2S Uses 1 I2S SD Line for audio on TAS2559/60 amplifiers */
 &q6afedai {
 	dai@22 {

-- 
2.55.0

