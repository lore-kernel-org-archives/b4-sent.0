From: David Heidelberg <david@ixit.cz>
Date: Mon, 07 Dec 2026 00:12:57 +0100
Subject: [PATCH v9 06/10] arm64: dts: qcom: sdm845-xiaomi-beryllium: Enable
 haptics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-pmi8998-haptics-v9-6-96f5d7ab4ee9@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1896; i=david@ixit.cz;
 h=from:subject:message-id; bh=R2dsWjB3/B0uENtNhz01mnS0yG+zjKYYs1eh43Sz87c=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrFev2GZfqPvs4hb+PRZXUh08Iv6PEFMZMI7mak
 gfKK7k0XjuJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxXr9gAKCRBgAj/E00kg
 csUYD/kByYncuMb6V0VJe1vuOxC0gZN6IrwkYL9ZGHHu5w7gdgRQLHhegMEWIC7Nf4qKdKcHNjV
 NdsYo11j8pWjeUwGNeZjCiEsPDEMtDkrWbL+tr8mFILfaYestI30aoOoBmn26j3mxkCv5M+5gE9
 Zb8a106WQtlX87dDqGFUaz8SbYV1tG5ZQHAUrIw3dU3+3k7NA2p0VUVPT0AqIQ5GP6pZ1+M0os1
 WP17kQ7MgsTlpsKHI9FS4R8svUIkxoXXZ+rrJ9VTCkHm1fDvLO2S+/ZzNLkwr8U9G/O5xtAsjkF
 yu9rdboi7AS8vK17hVNCbMNN662T6WsXN0NJZOLYRTE77twC1Oma8CQ2h1UuYXtPFzaR76rtG8w
 SvdsotsgmmZbDxCvaYxOJiYFfl1EL7eT12FPFcJmLsvFVQuHEjbwZggdA1oeimC8JXfQCApG/Nm
 lSBfvgReRgqm/XOKKLg+PjQIZISkk9Z0LbpVL4K8GbSKJZyPvf9/RiSDbpKlbgR3U1z3+uiYduh
 hQalsq+YgNWKKQowX2yqw+FtA4IcMiNR+kzjhYSa5M7Nr8W7roVGxs3epxiIZ3PSrxw1d+wXMjM
 uSes+1qtvnQBuGeOg9TlmLuTj9A9ackpfmKRKd0SrH7pidYieGQCvF+CsTMJPcm8VHFcTlbA03P
 k9fnBuEG+D0+9LQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Poco F1 uses an LRA resonating at 205 Hz, a 4875 us period rounded
to the 5 us step of the RATE_CFG registers, driven with up to 2784 mV,
the vendor's 2812 mV rounded down to the 116 mV step of VMAX.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi | 12 ++++++++++++
 1 file changed, 12 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi
index d57851b0b9419..8fce91e0ba668 100644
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
@@ -413,16 +414,27 @@ led-1 {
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

