From: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
Date: Mon, 14 Dec 2026 20:08:12 +0100
Subject: [PATCH] arm64: dts: qcom: x1-asus-zenbook-a14: Enable the IR flash
 LED
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-a14-ir-led-v1-1-4ad85c24edcb@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAJs+IGsC/x2MywqAIBAAfyX23IKKJfUr0cHHVgthoRCB+O9Jp
 2EOMwUyJaYMc1cg0cOZr9hE9h34w8adkENzUEKNUkmNTqNt4IQnBTTCeTJqGkyQ0Jo70cbv/1v
 WWj+yAAcCXwAAAA==
X-Change-ID: 20261214-b4-a14-ir-led-70bce72957d1
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797275291; l=1671;
 i=serdeliuk@yahoo.com; s=20240326; h=from:subject:message-id;
 bh=dfDiK0Umz1W3yp21hgAAt4pGLc+XTfbtEaonAftyNOw=;
 b=QM30XZqNGVskTqt10A567FWEZ0cXbXHMm98+kw7fDr9SS6U9vgqO72IvRXteaIIP61ccpTZCy
 cYEg/v6oOEaCOjEAqXssuQK5dlXwqHUmSTAnRNcGczlGS7o/MvQogsE
X-Developer-Key: i=serdeliuk@yahoo.com; a=ed25519;
 pk=aWyveUE11qfDOOlRIFayXukrNn39BvZ9k9uq94dAsgY=
X-Endpoint-Received: by B4 Relay for serdeliuk@yahoo.com/20240326 with auth_id=147
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Zenbook A14 has an IR LED next to the IR camera. It is connected to
the flash controller of the PM8550. Enable it.

The LED needs channels 1 and 4 together. With only one of them it does
not light.

The flash current limit is 700 mA, same as in Windows.

Signed-off-by: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
---
Tested on my UX3407QA (x1p42100). With the LED at 250 mA the image from
the IR camera is much brighter. I did not test the flash at 700 mA,
which is the value Windows uses.

The UX3407RA uses the same dtsi, but I do not have one, so it is not
tested there.
---
 arch/arm64/boot/dts/qcom/x1-asus-zenbook-a14.dtsi | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/x1-asus-zenbook-a14.dtsi b/arch/arm64/boot/dts/qcom/x1-asus-zenbook-a14.dtsi
index ceda30b1f2545f652e1625b6128d2fff6aa19545..93376a08934a3175bcbfea8f325d30f062be7469 100644
--- a/arch/arm64/boot/dts/qcom/x1-asus-zenbook-a14.dtsi
+++ b/arch/arm64/boot/dts/qcom/x1-asus-zenbook-a14.dtsi
@@ -1118,6 +1118,19 @@ &pcie6a_port0 {
 	wake-gpios = <&tlmm 154 GPIO_ACTIVE_LOW>;
 };
 
+&pm8550_flash {
+	status = "okay";
+
+	ir_led: led-0 {
+		function = LED_FUNCTION_FLASH;
+		color = <LED_COLOR_ID_IR>;
+		led-sources = <1>, <4>;
+		led-max-microamp = <250000>;
+		flash-max-microamp = <700000>;
+		flash-max-timeout-us = <1280000>;
+	};
+};
+
 &pm8550_gpios {
 	rtmr0_default: rtmr0-reset-n-active-state {
 		pins = "gpio10";

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261214-b4-a14-ir-led-70bce72957d1

Best regards,
-- 
Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>

