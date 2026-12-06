From: David Heidelberg <david@ixit.cz>
Date: Mon, 07 Dec 2026 00:12:58 +0100
Subject: [PATCH v9 07/10] arm64: dts: qcom: sdm845-shift-axolotl: Enable
 haptics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-pmi8998-haptics-v9-7-96f5d7ab4ee9@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1994; i=david@ixit.cz;
 h=from:subject:message-id; bh=pjMavDNVWZWPrNButMsBcyeO2WXvR9BxhCVlfS+8/Rc=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrFev2NyWM6yJhkvE0cvq0+fk7YKk+TcuuOE1vU
 acsO1sIwP6JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxXr9gAKCRBgAj/E00kg
 ckgqD/9G2YFBtofAKBXuNXOsSQfrZH0wP3cU42yogS8D2dm/+B9kKxAM34GF2ORaghrpdDS5LwX
 Foxcy2gF4cm4klsxKGbze9wmoO/gMHS9xusFaVn2bDrNO2/yOfpSamJExacTkScFMnv6xEhjFu7
 2cvH+YycMgwSa3IRETsym7471SckOaxMCpViNUyR5vrL3oCdyrKNKeVgeVSeqRcv/IQEB6eUywB
 klVhoCgwTqgA9dEfY6jyB8/6uB5l0toUSJlQdeSfm0EYeVukqd32kohZs3JveY5zlORtn+42ZUB
 OvrAC/hF4nDPFuB8vvawJdUj96erSukvUvIWtjVxZxjRRON655enicQKOZDp0aN1QbTqtnEoKHt
 6oNL4Ewr8YYWVJj9sges0A/KwXksqiBviKmJ4jLcSWVFzO4RmpBuo1JoWF4HkSiP65FsS28ZFkc
 4FzEN3tUY9FDKDEVe0ytWq4upHxIBJ+4zBNUIOszdmV0PMZmCZmJlWY4kXBK+17JnCbNVWJRnqP
 QxgpP7oDw7eI9xsxC7donCIOTt1M5zKBlX6ah0QNhA4Yg4oAfVB42Nlkp5IXQAJdfgF7ITObpjx
 v9vu0aMp0eCL+kiZ9q3ezwS7QttyU/JF8Jg+bVlzS1TsDyGnlstzRJ2avk8O7Ma6D6dUkph4o/b
 GLhC2S/QpaYvD/g==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SHIFT6mq inherits the haptics configuration of the QRD, it uses an
LRA resonating at 230 Hz, a 4345 us period (4347 us rounded down to the
5 us step of the RATE_CFG registers), driven with up to 1392 mV (the
vendor's 1400 mV rounded down to the 116 mV step of VMAX).

The vendor driver uses quarter-wave detection with a calibration period
of 4 cycles and drives the LRA with a square wave, as the QRD does not
override the default of the vendor driver.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts | 12 ++++++++++++
 1 file changed, 12 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts b/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts
index 1b0eaeafbd517..bf8906128c27a 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts
@@ -4,16 +4,17 @@
  * Copyright (c) 2022, Casey Connolly <casey.connolly@linaro.org>
  * Copyright (c) 2022, Dylan Van Assche <me@dylanvanassche.be>
  */
 
 /dts-v1/;
 
 #include <dt-bindings/arm/qcom,ids.h>
 #include <dt-bindings/gpio/gpio.h>
+#include <dt-bindings/input/qcom,haptics.h>
 #include <dt-bindings/leds/common.h>
 #include <dt-bindings/regulator/qcom,rpmh-regulator.h>
 #include "sdm845.dtsi"
 #include "pm8998.dtsi"
 #include "pmi8998.dtsi"
 
 / {
 	model = "SHIFT SHIFT6mq";
@@ -600,16 +601,27 @@ pinconf {
 };
 
 &pmi8998_charger {
 	monitored-battery = <&battery>;
 
 	status = "okay";
 };
 
+&pmi8998_haptics {
+	qcom,lra-period-us = <4345>;
+	qcom,vmax-microvolt = <1392000>;
+	qcom,lra-auto-res-mode = <QCOM_LRA_AUTO_RES_MODE_QWD>;
+	qcom,lra-res-cal-period = <4>;
+	qcom,wave-shape = <QCOM_HAPTICS_WAVE_SHAPE_SQUARE>;
+	qcom,lra-high-z = <QCOM_HAPTICS_LRA_HIGH_Z_OPT1>;
+
+	status = "okay";
+};
+
 &pm8998_resin {
 	linux,code = <KEY_VOLUMEDOWN>;
 	status = "okay";
 };
 
 &pmi8998_lpg {
 	status = "okay";
 

-- 
2.55.0

