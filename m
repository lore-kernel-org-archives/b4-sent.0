From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Fri, 11 Dec 2026 14:48:51 +0000
Subject: [PATCH 1/2] dt-bindings: watchdog: gpio: Describe enable GPIOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-gpio-wdt-enable-gpios-v1-1-6b5ff55f5b0d@wizle.tech>
References: <20261211-gpio-wdt-enable-gpios-v1-0-6b5ff55f5b0d@wizle.tech>
In-Reply-To: <20261211-gpio-wdt-enable-gpios-v1-0-6b5ff55f5b0d@wizle.tech>
To: Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Robert Marko <robert.marko@sartura.hr>
Cc: linux-watchdog@vger.kernel.org, devicetree@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797000539; l=1255;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=UdQPodfwyzHrCkvJXWsjSSzHePninp56CjueawdciwE=;
 b=ID2K/sxACt4Jly04X6xAc5QT4g/fDdAH0UBi04bzwcrJg3P6M6Y/MCkzKN1x9orWUSCnS64N0
 VM8sa/zm2kSA5zIpnBe1LQ72Jw3fQd9Qc6+0KeSCZCcUP+XOsEYMN4h
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some boards gate the reset output of a GPIO-fed watchdog with GPIOs: it
resets the system only while those lines are asserted. The TPV706 on
the TP-Link SG2218 switch needs two active-low lines.

Describe them as enable-gpios. They have to stay deasserted until the
watchdog is fed, so a gpio-hog cannot drive them.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml b/Documentation/devicetree/bindings/watchdog/linux,wdt-gpio.yaml
index ae85f1b39206..d5975e973ada 100644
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

-- 
2.39.5

