From: Marco Mattiolo <marco.mattiolo@runbox.com>
Date: Fri, 04 Dec 2026 23:13:15 +0100
Subject: [PATCH 4/5] arm64: dts: qcom: sdm845-google: Group touchscreen
 pins, add mode-switch pin
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-crosshatch_touchscreen-v1-4-9f76ff10eab1@runbox.com>
References: <20261204-crosshatch_touchscreen-v1-0-9f76ff10eab1@runbox.com>
In-Reply-To: <20261204-crosshatch_touchscreen-v1-0-9f76ff10eab1@runbox.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@runbox.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2500;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=7Zh16EX6IKG/RfC4tQBk0tOGibpoVrISsS/Bd2/vAkk=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrEzr/qn7G6LlAFDVBYUFfn0r+7s7WlLBWLfuXX
 7N0QZTRF4SJAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCaxM6/wAKCRBzj5cqntfF
 x4lDD/wJJY9FNQyt9dbhq8VC8iYTImRKyVgWynyLtUxZuZSiM75PMx7uq1wjM/sz0YCoP04e+Wo
 cTTpHTWe5AridfB1jC85q3R9TCNr/gn67iw2cBtZ4488J5Pxb2TO7G7hivUbelmPnozgAM7v+1a
 Br7wE2xC1DmWaIrBIr974ZMuXAtZ1UbyV2NROWzqwEm/jTWPJniiFu/ADCxNxNnUMzNKEna0iPT
 fe7WqiwuNUy6GO8NaoHSqekyfGRm9fAfNakN1x4vqvUrwdVp21I+bVeG3B+4O13T0AwdgVFSgjm
 xTK0Sfrzs3ebe2OwxljwuZJsv60rBPSfoAJyHZaayBkfw90K9nRpXT9nDanz9k5PgWxf5jgc5u1
 O36spHBMYwY9xj58+4JHd0W7D/aHt4VUsVhTzhNcnz1qTugRDPVNXAeU9cKeTtPS+9/D01/ln1y
 atGzoG0gDgKijD8MbTWrZvBtIc4wCJhLaQQ2MefAtoUQlnDFOrMfnf0BWqn/xHoLKoqp1aBEHxB
 5pwSxGwj9ynMGkAU6LQO7kaR4srdSRd0rJaYVhGVWq7m2fkIIA1EQQhF3jfmM2Kl12nGEi5isBD
 2AotWrbcRXL2H7QujY4xozDcxCGL8Y4843aceOVsfpITwXfkMv18VNkQc6EtjxkeO+EFv4TvcqN
 aE0GaVAE9/AN9fQ==
X-Developer-Key: i=marco.mattiolo@runbox.com; a=openpgp;
 fpr=1AD0BEE8E4221961E6DC3531738F972A9ED7C5C7
X-Endpoint-Received: by B4 Relay for marco.mattiolo@runbox.com/default with auth_id=1746
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Pixel 3 and Pixel 3 XL use different touchscreen controllers on the same
pins: reset on gpio99, interrupt on gpio125, and the AP/SLPI I2C bus
switch on gpio136. Move the reset and interrupt pin configuration into a
single touchscreen-default-state, add the switch pin to it, and use the
grouped state on blueline.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@runbox.com>
---
 .../arm64/boot/dts/qcom/sdm845-google-blueline.dts | 19 ++++++++++++-
 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi | 31 ++++++++++++++--------
 2 files changed, 38 insertions(+), 12 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts b/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
index a000c75494f1..a412d2e93850 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
@@ -26,7 +26,24 @@ &i2c2 {
 
 	status = "okay";
 
-	/* ST,FTS @ 49 */
+	touchscreen@49 {
+		compatible = "st,stmfts5";
+		reg = <0x49>;
+
+		pinctrl-0 = <&touchscreen_default>;
+		pinctrl-names = "default";
+
+		interrupts-extended = <&tlmm 125 IRQ_TYPE_LEVEL_LOW>;
+
+		mode-switch-gpios = <&tlmm 136 GPIO_ACTIVE_HIGH>;
+		reset-gpios = <&tlmm 99 GPIO_ACTIVE_LOW>;
+
+		avdd-supply = <&vreg_l19a_3p3>;
+		vdd-supply = <&vreg_l14a_1p8>;
+
+		touchscreen-size-x = <1080>;
+		touchscreen-size-y = <2160>;
+	};
 };
 
 &mdss_dsi0 {
diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
index 3c9656b88b69..a706efec1b10 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
@@ -523,18 +523,27 @@ firmware-pins {
 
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
+
+		irq-pins {
+			pins = "gpio125";
+			function = "gpio";
+			drive-strength = <2>;
+			bias-disable;
+		};
 
-	touchscreen_pins: ts-pins-gpio-state {
-		pins = "gpio125";
-		function = "gpio";
-		drive-strength = <2>;
-		bias-disable;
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

