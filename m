From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Wed, 09 Dec 2026 20:34:34 +0100
Subject: [PATCH v2 3/6] arm64: dts: qcom: sm8550-samsung-gts9wifi: Add rear
 flash LED
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-gts9wifi-followups-v2-3-c40f0d970149@dxdmail.cc>
References: <20261209-b4-gts9wifi-followups-v2-0-c40f0d970149@dxdmail.cc>
In-Reply-To: <20261209-b4-gts9wifi-followups-v2-0-c40f0d970149@dxdmail.cc>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796844874; l=1587;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=V3w6HVtf8wzq1TsBFJwbLhPU3uhRljifqBobJpdwHRk=;
 b=xVQjJJ3SYqrax7YuVrWxf3N4Us7YKM0llugtw6wN+MV+G9rZEGoF7T5kTLD5dtWbMuulh9rKJ
 QMb0IhwpxGJDInIiBMRGDDew+8aty8x5alKAznaszhI7/xsT2z1L9vZ
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The rear flash is a white LED driven by the first two channels of the
PM8550 flash module. The highest torch level in the vendor kernel is
125 mA, and with two channels the current is set in 10 mA steps, so
limit the torch current to 120 mA. In flash mode the vendor device
tree allows 1.5 A per channel with a 1.28 s timeout. Use that timeout
and 2 A, the most the binding allows for two channels.

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
 arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
index 3832ea0deb46..2027abfaba75 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
@@ -11,6 +11,7 @@
 #include <dt-bindings/gpio/gpio.h>
 #include <dt-bindings/input/input.h>
 #include <dt-bindings/interrupt-controller/irq.h>
+#include <dt-bindings/leds/common.h>
 #include <dt-bindings/pinctrl/qcom,pmic-gpio.h>
 #include <dt-bindings/regulator/qcom,rpmh-regulator.h>
 #include "sm8550.dtsi"
@@ -641,6 +642,19 @@ wifi@0 {
 	};
 };
 
+&pm8550_flash {
+	status = "okay";
+
+	led-0 {
+		function = LED_FUNCTION_FLASH;
+		color = <LED_COLOR_ID_WHITE>;
+		led-sources = <1>, <2>;
+		led-max-microamp = <120000>;
+		flash-max-microamp = <2000000>;
+		flash-max-timeout-us = <1280000>;
+	};
+};
+
 &pm8550_gpios {
 	sdc2_card_det_n: sdc2-card-det-state {
 		pins = "gpio12";

-- 
2.56.1

