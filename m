From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Fri, 01 Jan 2027 22:04:56 +0000
Subject: [PATCH v7 1/2] dt-bindings: watchdog: gpio: Describe reset-enable
 GPIOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-gpio-wdt-enable-gpios-v7-1-9c1e3c7b6673@wizle.tech>
References: <20270101-gpio-wdt-enable-gpios-v7-0-9c1e3c7b6673@wizle.tech>
In-Reply-To: <20270101-gpio-wdt-enable-gpios-v7-0-9c1e3c7b6673@wizle.tech>
To: Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Robert Marko <robert.marko@sartura.hr>
Cc: linux-watchdog@vger.kernel.org, devicetree@vger.kernel.org, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798841164; l=1664;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=3OD80hD+h7PfdOVbOLKxtMcCWHLUm/kiU5oPLkMyuiE=;
 b=xqyN4p51lipSzdGMQuJ4jfL/f8P9Pyk0iT66WAf5SxaqXrZiBC78pAbx6btW39C8nQibFrJ03
 HsvjKckX6SRBF9vCrrhohBVUlOCLoZ2PqaTnlo7acFH+JC+BAQtVr+w
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some boards gate the reset output of a GPIO-fed watchdog with GPIOs: it
resets the system only while those lines are asserted. The TPV706 on
the TP-Link SG2218 switch needs two active-low lines.

Describe them as reset-enable-gpios. They have to stay deasserted until
the watchdog is fed, so a gpio-hog cannot drive them.

Reviewed-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml b/Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml
index ae85f1b39206f..20e85121e022c 100644
--- a/Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml
+++ b/Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml
@@ -18,6 +18,13 @@ properties:
     description: gpio connection to WDT reset pin
     maxItems: 1
 
+  reset-enable-gpios:
+    description:
+      GPIOs that gate the reset output of the watchdog. It resets the system
+      only while all of them are asserted.
+    minItems: 1
+    maxItems: 2
+
   hw_algo:
     description: The algorithm used by the driver.
     oneOf:
@@ -73,6 +80,8 @@ examples:
     watchdog {
         compatible = "linux,wdt-gpio";
         gpios = <&gpio3 9 GPIO_ACTIVE_LOW>;
+        reset-enable-gpios = <&gpio3 10 GPIO_ACTIVE_LOW>,
+                             <&gpio3 11 GPIO_ACTIVE_LOW>;
         hw_algo = "toggle";
         hw_margin_ms = <100000>;
         hw-min-interval-ms = <1600>;

-- 
2.47.3

