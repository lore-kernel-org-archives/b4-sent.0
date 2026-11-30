From: David Heidelberg <david@ixit.cz>
Date: Mon, 30 Nov 2026 01:13:52 +0100
Subject: [PATCH v8 5/9] arm64: dts: qcom: sdm845-oneplus: Enable haptics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-qcom-pmi8998-haptics-v8-5-a64ecd72d3bb@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1983; i=david@ixit.cz;
 h=from:subject:message-id; bh=YCm+setULJuvaMgzZWTiENuhZnJtfCIo8ZvJ4Fe3L0Y=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDL/FLpnAbw+5ASuM2MupU7E04d8JkVNuB/EDj
 iPBiqVgPUqJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCawy/xQAKCRBgAj/E00kg
 cjrmEACTH3WalxFSeXNbLWiUA3auPlXiOuHUS7H4I+16qDcByDkMTRsrjPlyIz/nEz1EzgTf09K
 yZsWzgxxj1SqI4jqfeN1a5glGr7EHdIWgYAzFHxZ4YL3RZcAuFtDXfz87hZHC2ZE9ZN6gMbHVbI
 GG6mWnCYFqoxw7EYMdNHFF+i/R8vwKmYy9dWujZoi+kl/rblhntgvGwqTUD4KVJeK6Ae+wk1Fp3
 pPLhOafG0FEX+lIi+Q8lC2r/Rb2JUo1UZ/XqRRPr4XwiWjxnzg5XyA3EY4r+If1jwthb6g/dz89
 8QWwQlBwsNQx+KLXS4pgJkYq4/VqK7S7vVo9Pt9JukCqVhjxhC4c4C/48EEyKSCA9dXV6bVjoO1
 FLgq6rNQjlYpiZJ4OVjDs55+ycYReeRQd4rfXHn2AGhk3qk/tM/eHjhiJCQjtp7b5plygO4twUi
 81YAKQFCtCc8qZbzyuXU1rrUYK+F8fevK25H8ApYztd4PtWufRAZuMRUOhyYkUU7seU/JKRi1iT
 wJwGJhM1BD3ALYMEYKJYr28GW6Ap6aSDHkbDBi4xZdbT8/3yittomAyQ5dNQ+KuL0GsDoGdbcH1
 soqYJ2gbsVjO6BlN+JfTEus0Nu/dsplFqVHlAZNoUUirbXaSdxHSN9iy2ewlLsnAzJB415dxHQp
 w5J5HjEQiyPFi9A==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OnePlus 6 and 6T use an LRA resonating at 235 Hz, a 4255 us period,
driven with up to 2088 mV as in the vendor device tree.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi | 16 ++++++++++++++++
 1 file changed, 16 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi
index 1df09da3c4d71..1aa1b754de3a4 100644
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
@@ -660,16 +661,31 @@ led-1 {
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
+	qcom,play-mode = <QCOM_HAPTICS_PLAY_MODE_BUFFER>;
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

