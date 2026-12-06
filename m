From: David Heidelberg <david@ixit.cz>
Date: Mon, 07 Dec 2026 00:13:01 +0100
Subject: [PATCH v9 10/10] arm64: dts: qcom: sdm630-sony-xperia-nile: Add
 haptics node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-pmi8998-haptics-v9-10-96f5d7ab4ee9@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1631; i=david@ixit.cz;
 h=from:subject:message-id; bh=XnKSGhDZcEfuda4zlBMdZnXPAND+l399HMmSdlPjDSw=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrFev2IdX+lO1aQlUwf9n7KhANAoahoEmstPNUP
 nJBAYyiF0iJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxXr9gAKCRBgAj/E00kg
 clYyD/9EFgRTZra8yPQ6mxReUA3q0kA4nmI32WAPOW1lzPvbYhwXh1neng5u3fkHT5jMzg3j8UD
 NM+/EWt06ZaEo/evZWaKqlRCaJHpQi9KdSmq2EYwJPH/L79hLU+zjuKZ7oIi2eOMnr+r/eulh8J
 /cBeR9NBDW6DafBvHlhsn0tCPNLBM5d1jqSDAso81c794MoUJAWHFIoTePt/tMDMent28Fe1a4G
 IJ7czvSXDqoxsTfOdnuvRiMBOZGj0LFKLqeBgiSIzEbW5OQBt9q6a5fZKCD7Q8AnZuyavWWe75X
 C787VAAEajyXYfimCxQlMxpDWMXa1Qw9nSwaXnmS3ZmuiKwjWuSHI2tDxr1HCrMnwnUOQDcilDX
 p40SXHxKwO/OSvGpCuMqP3ZrTbFSe+cPJ0it7mI56q8cU/46V4ECNIMlDCfkkFyuWQwLNOVOm6K
 DScyURWtFxPXnW8+4lqup5iK5+p5ABTKZkf1uPluZr0SVqRH4d7SESDN4NH15D4s1k1vIwQUGTF
 BNY0CJ3p5LfBe2jowrbR1VCftRfjimvG+ZniFWquumyNhaVWanwA/cvQkr9JzirVaRbfH47CeQo
 W7IGRnWkOq4BMgwUmO6y+TEJak1WikvHJ6J4owxnaprop8L/0rZ2aOhNL5wrwAXinBvWyzv/ofX
 Prg7frTvqsgM1zw==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Alexey Minnekhanov <alexeymin@minlexx.ru>

Describe vibration motor used on sdm630-sony-xperia-nile phones
family, using the newly added pmi8998-haptics driver.

Signed-off-by: Alexey Minnekhanov <alexeymin@minlexx.ru>
---
 arch/arm64/boot/dts/qcom/sdm630-sony-xperia-nile.dtsi | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm630-sony-xperia-nile.dtsi b/arch/arm64/boot/dts/qcom/sdm630-sony-xperia-nile.dtsi
index 40522e237eac8..aadec2e80f7fc 100644
--- a/arch/arm64/boot/dts/qcom/sdm630-sony-xperia-nile.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm630-sony-xperia-nile.dtsi
@@ -5,16 +5,17 @@
  *                     <angelogioacchino.delregno@somainline.org>
  */
 
 #include "pm660.dtsi"
 #include "pm660l.dtsi"
 #include <dt-bindings/gpio/gpio.h>
 #include <dt-bindings/input/input.h>
 #include <dt-bindings/input/gpio-keys.h>
+#include <dt-bindings/input/qcom,haptics.h>
 #include <dt-bindings/leds/common.h>
 
 / {
 	/* required for bootloader to select correct board */
 	qcom,msm-id = <318 0>;
 	qcom,board-id = <8 1>;
 	qcom,pmic-id = <0x1001b 0x101011a 0x00 0x00 0x1001b 0x201011a 0x00 0x00>;
 
@@ -209,16 +210,25 @@ &blsp1_uart2 {
 };
 
 &blsp2_uart1 {
 	status = "okay";
 
 	/* HCI Bluetooth */
 };
 
+&pm660_haptics {
+	qcom,actuator-type = <QCOM_HAPTICS_ACTUATOR_ERM>;
+	qcom,vmax-microvolt = <3016000>;
+	qcom,drive-period-us = <6665>;
+	qcom,brake-pattern = <0x3 0x3 0x0 0x0>;
+
+	status = "okay";
+};
+
 &pm660l_lpg {
 	qcom,power-source = <1>;
 
 	status = "okay";
 
 	multi-led {
 		color = <LED_COLOR_ID_RGB>;
 		function = LED_FUNCTION_STATUS;

-- 
2.55.0

