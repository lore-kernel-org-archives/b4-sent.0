From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Fri, 11 Dec 2026 17:18:06 +0000
Subject: [PATCH v2 1/2] dt-bindings: watchdog: gpio: Describe enable GPIOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-gpio-wdt-enable-gpios-v2-1-1062e1611115@wizle.tech>
References: <20261211-gpio-wdt-enable-gpios-v2-0-1062e1611115@wizle.tech>
In-Reply-To: <20261211-gpio-wdt-enable-gpios-v2-0-1062e1611115@wizle.tech>
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Robert Marko <robert.marko@sartura.hr>
Cc: Bartosz Golaszewski <brgl@bgdev.pl>, linux-gpio@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-watchdog@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797009487; l=2781;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=jBQ512czid3QjTRAq9aefRL+Qy2ow3Iea9igclMydYQ=;
 b=sdrBwZgYZ6d3OMTlwacEMNAy64Gjx+UhgpN1fd2rGPTlo031eZCivlkjgW4EG0/m6WWCm3MWO
 d49K+JMMpUVBX5AdTshOoqFixPXEz+/i21gb+e8Eul5Ix5DSNgT2098
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some boards gate the reset output of a GPIO-fed watchdog with GPIOs: it
resets the system only while those lines are asserted. The TPV706 on
the TP-Link SG2218 switch needs two active-low lines.

Describe them as enable-gpios. They have to stay deasserted until the
watchdog is fed, so a gpio-hog cannot drive them.

The common GPIO consumer schema allows a single enable GPIO; allow two
for linux,wdt-gpio, as it allows more reset GPIOs for mmc-pwrseq-simple.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 .../devicetree/bindings/gpio/gpio-consumer-common.yaml | 18 +++++++++++++++++-
 .../devicetree/bindings/watchdog/linux,wdt-gpio.yaml   |  8 ++++++++
 2 files changed, 25 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/gpio/gpio-consumer-common.yaml b/Documentation/devicetree/bindings/gpio/gpio-consumer-common.yaml
index fa0148758b4b..3be0412ed230 100644
--- a/Documentation/devicetree/bindings/gpio/gpio-consumer-common.yaml
+++ b/Documentation/devicetree/bindings/gpio/gpio-consumer-common.yaml
@@ -18,7 +18,6 @@ select: true
 
 properties:
   enable-gpios:
-    maxItems: 1
     description:
       GPIO connected to the enable control pin.
 
@@ -60,5 +59,22 @@ allOf:
       properties:
         reset-gpios:
           maxItems: 1
+  - if:
+      properties:
+        compatible:
+          contains:
+            enum:
+              - linux,wdt-gpio
+      required:
+        - compatible
+    then:
+      properties:
+        enable-gpios:
+          minItems: 1
+          maxItems: 2
+    else:
+      properties:
+        enable-gpios:
+          maxItems: 1
 
 additionalProperties: true
diff --git a/Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml b/Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml
index ae85f1b39206..c56f2f32d2be 100644
--- a/Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml
+++ b/Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml
@@ -18,6 +18,13 @@ properties:
     description: gpio connection to WDT reset pin
     maxItems: 1
 
+  enable-gpios:
+    description:
+      GPIOs that gate the reset output of the watchdog. It resets the system
+      only while all of them are asserted.
+    minItems: 1
+    maxItems: 2
+
   hw_algo:
     description: The algorithm used by the driver.
     oneOf:
@@ -73,6 +80,7 @@ examples:
     watchdog {
         compatible = "linux,wdt-gpio";
         gpios = <&gpio3 9 GPIO_ACTIVE_LOW>;
+        enable-gpios = <&gpio3 10 GPIO_ACTIVE_LOW>, <&gpio3 11 GPIO_ACTIVE_LOW>;
         hw_algo = "toggle";
         hw_margin_ms = <100000>;
         hw-min-interval-ms = <1600>;

-- 
2.39.5

