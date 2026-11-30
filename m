From: Xianwei Zhao <xianwei.zhao@amlogic.com>
Date: Mon, 30 Nov 2026 07:09:12 +0000
Subject: [PATCH] arm64: dts: amlogic: a9: Add power domain controller node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-a9-pm-dts-v1-1-3ba98d179174@amlogic.com>
X-B4-Tracking: v=1; b=H4sIABchDWsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQ2MD3URL3YJc3ZSSYl1DC+NkoEiKuXFikhJQfUFRalpmBdis6NjaWgB
 XbToPWwAAAA==
X-Change-ID: 20261130-a9-pm-dts-183c130d73ab
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xianwei Zhao <xianwei.zhao@amlogic.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796022554; l=1562;
 i=xianwei.zhao@amlogic.com; s=20251216; h=from:subject:message-id;
 bh=DHLAUPC3CREGDlG36Z6qWzctUUwjjZtkG2ijRUWwGj8=;
 b=wjtLkVFMKhu6G4r8cZyLpVX6Vsuo5eklEFeMQQmvioCCnMuboO41Vfc/WczbTozCMADau5KRy
 b9hPsuqh/yqARVSw118LVvtQ5n0+H/pNZtKM0kgNqOP8cWKO7+dk3wU
X-Developer-Key: i=xianwei.zhao@amlogic.com; a=ed25519;
 pk=dWwxtWCxC6FHRurOmxEtr34SuBYU+WJowV/ZmRJ7H+k=
X-Endpoint-Received: by B4 Relay for xianwei.zhao@amlogic.com/20251216 with auth_id=578
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add power domain controller node for Amlogic A9 SoC.

Reviewed-by: Neil Armstrong <neil.armstrong@linaro.org>
Signed-off-by: Xianwei Zhao <xianwei.zhao@amlogic.com>
---
This is the DTS patch from the previously submitted series.
https://lore.kernel.org/all/20260722-a9-pm-v1-0-1fe20a44bf2d@amlogic.com/
the driver and DT bindings have already been merged,
I am submitting this patch separately. This is a resend with
no changes to the original patch.
---
 arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi b/arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi
index 91f4cf319b0d..78ecf139b5c2 100644
--- a/arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi
+++ b/arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi
@@ -7,6 +7,7 @@
 #include <dt-bindings/interrupt-controller/arm-gic.h>
 #include <dt-bindings/gpio/gpio.h>
 #include <dt-bindings/pinctrl/amlogic,pinctrl.h>
+#include <dt-bindings/power/amlogic,a9-pwrc.h>
 
 / {
 	interrupt-parent = <&gic>;
@@ -72,6 +73,15 @@ cpu7: cpu@700 {
 		};
 	};
 
+	sm: secure-monitor {
+		compatible = "amlogic,meson-gxbb-sm";
+
+		pwrc: power-controller {
+			compatible = "amlogic,a9-pwrc";
+			#power-domain-cells = <1>;
+		};
+	};
+
 	timer {
 		compatible = "arm,armv8-timer";
 		interrupts = <GIC_PPI 13 IRQ_TYPE_LEVEL_LOW>,

---
base-commit: 807a34cf91c1d91f2beb3cacef9eaa98bd56d172
change-id: 20261130-a9-pm-dts-183c130d73ab

Best regards,
-- 
Xianwei Zhao <xianwei.zhao@amlogic.com>

