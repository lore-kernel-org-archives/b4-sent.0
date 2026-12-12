From: Marco Mattiolo <marco.mattiolo@runbox.com>
Date: Sat, 12 Dec 2026 19:23:20 +0100
Subject: [PATCH v2 4/5] arm64: dts: qcom: sdm845-google: Group touchscreen
 pins, add mode-switch pin
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-crosshatch_touchscreen-v2-4-fddfb2c4ab62@runbox.com>
References: <20261212-crosshatch_touchscreen-v2-0-fddfb2c4ab62@runbox.com>
In-Reply-To: <20261212-crosshatch_touchscreen-v2-0-fddfb2c4ab62@runbox.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@runbox.com>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1686;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=ICX8jy1Jmx8CNSg591QpnbW3HjVA0cNbqKOpOROjI+4=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrHZEhVv+fk8D60FH1AtWB6zpjjLvQdUP3MMhpC
 Ul7LtuSMjeJAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCax2RIQAKCRBzj5cqntfF
 x5KcD/9vS61nDsbCIUnGiiI4DNE0mxoUc04SmqA3Zd9KCixld8kBTKqz1E+CA0InmMsogqPn4Y7
 2WM820KcxdwjpDcRPR9PBZJLoNffWWhv2si7Yk0+O32S5whidUWptqec8Sz2XZ/vSTcdzd+ls4P
 Th2HuC+z2BKdydu7ulJ5v1hndv+nBJKoIzXID0Vw239bGmQ91enZw9DVrlL2E466tGP0+gIBX6Y
 YNzG+e6ulwNaok0etesSqGqKzMW86OlW7ikbALiwVEmuHpuYHA3f6gLKNCjGqPYdD8YRItBvtdr
 9VuMcYhrtZRlNp8tHFw41Cj1TljEmSS7vIlFp0SvWsqGQUBSif0toibHsLYpYbNhRuhtWj2by20
 GxtlMA7CgMWEr3krw0RMKq9qsIn4WOo70Vuu4i8Me5qz7W8UDi0il6lZxhxxo+vQrmo5La37bjX
 91EqG1FFARubHwSdrMC0zsXncfZYkPhIuTBXIxDCeLz5BN9x8OrF8jfVr/2sXAq8UKmnRsfw3Pz
 G8z8n1vEqiwv+u0SNrcs6xX1gCkOvjmnMY7boYzFAS4gwjqKGoVEeKiv0KjHXI3obJshP7YL37a
 7ZmrqMWSrZt49/nVCFK12i+NXNsbD94BEMhcJryGsVsq9Gyq3zZbfS6xyi0cGnuNEVbO+0v0A28
 HDSpb8+jCjxM7YQ==
X-Developer-Key: i=marco.mattiolo@runbox.com; a=openpgp;
 fpr=1AD0BEE8E4221961E6DC3531738F972A9ED7C5C7
X-Endpoint-Received: by B4 Relay for marco.mattiolo@runbox.com/default with auth_id=1746
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Pixel 3 and Pixel 3 XL use different touchscreen controllers on the same
pins: reset on gpio99, interrupt on gpio125, and the AP/SLPI I2C bus
switch on gpio136. Move the reset and interrupt pin configuration into a
single touchscreen-default-state, including also the switch pin into it.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@runbox.com>
Reviewed-by: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi | 31 ++++++++++++++--------
 1 file changed, 20 insertions(+), 11 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
index d811f7cf35e48..9a5ff3babc6e4 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
@@ -727,18 +727,27 @@ cam_front_reset_default: cam-front-reset-default-state {
 		bias-disable;
 	};
 
-	touchscreen_reset: ts-reset-state {
-		pins = "gpio99";
-		function = "gpio";
-		drive-strength = <8>;
-		bias-pull-up;
-	};
+	touchscreen_default: touchscreen-default-state {
+		reset-pins {
+			pins = "gpio99";
+			function = "gpio";
+			drive-strength = <8>;
+			bias-pull-up;
+		};
 
-	touchscreen_pins: ts-pins-gpio-state {
-		pins = "gpio125";
-		function = "gpio";
-		drive-strength = <2>;
-		bias-disable;
+		irq-pins {
+			pins = "gpio125";
+			function = "gpio";
+			drive-strength = <2>;
+			bias-disable;
+		};
+
+		switch-pins {
+			pins = "gpio136";
+			function = "gpio";
+			drive-strength = <2>;
+			bias-disable;
+		};
 	};
 };
 

-- 
2.53.0

