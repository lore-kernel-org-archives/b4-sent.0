From: David Heidelberg <david@ixit.cz>
Date: Mon, 30 Nov 2026 01:13:54 +0100
Subject: [PATCH v8 7/9] arm64: dts: qcom: sdm845-shift-axolotl: Enable
 haptics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-qcom-pmi8998-haptics-v8-7-a64ecd72d3bb@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2069; i=david@ixit.cz;
 h=from:subject:message-id; bh=6Fjr6BFnAzDZPNQiRQ1NRP0cA5nt0+sIf38ObxjBhQo=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDL/F98Xp8Md+mJH8yu/PebV32I575kvSWbzTV
 EjDEeUf6P2JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCawy/xQAKCRBgAj/E00kg
 cgRFD/97v0bW43fDf2KOUYi+r8DZK5EmD+nOIeHfEazYlvFxZWpnn8IUbjVKgpntCbPOzyrFVPi
 SBa6eVUyRMWdSYCY71llGAFWBr15xFQynTsXve9pKimPvQXGT3ndge8jfGjIB1eflW7nLpg1YKZ
 yunKPjYYExJS83blzDhHd6Ru5FYMisVbcTFl7iUBEaufikhZ3KhPeJNEB/9L7HWJGKjJFcpVGnA
 rBUmVMBSkqsad7Wh+ZiYRI5pTGJ9/uKx68w6/Ljk1aoIWJaQNDyFbcwl8tdzxCesROVdZMMeurM
 VFoKZC0scBmmWyWjczTrTIMiVpMH3So6GOHovYF6bHyKHFAsH6JvyPyDsX+FBeHfgjs9vdBfVQq
 sLEzaamdlGOZc1w9hKhJmb7k3JQLOgfURDVCKXe3mx3p7si/B8kT3i/Cu1n/UP0WTwVcKONXXty
 qB4kMyuqH7PeIEvo6dEsfp3Ny8iaIH0v5k6xoGWpzuMcGN4nbg4h0Y1bajX5EvrLREUxcq/nq8C
 a6yqUsT4wpLvLSCd2ZxVLYC5O3+L68loN03BKLfXplO+uwE1NGpzNh6xDSD7e6MOrF1koXMBmP1
 FsKjBHByGPxL8xWSo7ZBshXikQlL6gNhZ0B1lFTPtVAnrl4dU+/b/eJ+kG99PJPXdd7YoC/91Ec
 4N2Hx1HfBaxB5NA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SHIFT6mq inherits the haptics configuration of the QRD, it uses an
LRA resonating at 230 Hz, a 4345 us period (4347 us rounded down to the
5 us step of the RATE_CFG registers), driven with up to 1392 mV (the
vendor's 1400 mV rounded down to the 116 mV step of VMAX).

The vendor driver uses the quarter wave detection with a calibration
period of 4 cycles and the direct mode. It drives the LRA with a square
wave, the QRD does not override the default of the vendor driver.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts b/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts
index 1b0eaeafbd517..c15b01a5767d0 100644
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
@@ -600,16 +601,28 @@ pinconf {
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
+	qcom,play-mode = <QCOM_HAPTICS_PLAY_MODE_DIRECT>;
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

