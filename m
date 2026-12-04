From: Peter LaDow <pladow@gmail.com>
Date: Fri, 04 Dec 2026 07:15:11 -0800
Subject: [PATCH v6 2/4] dt-bindings: leds: ti,lp5860: Document I2C
 interface
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-add-i2c-support-for-lp5860-v6-2-08ab1f8f4039@gmail.com>
References: <20261204-add-i2c-support-for-lp5860-v6-0-08ab1f8f4039@gmail.com>
In-Reply-To: <20261204-add-i2c-support-for-lp5860-v6-0-08ab1f8f4039@gmail.com>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Steffen Trumtrar <kernel@pengutronix.de>, Nam Tran <trannamatk@gmail.com>, 
 Steffen Trumtrar <s.trumtrar@pengutronix.de>
Cc: Peter LaDow <pladow@gmail.com>, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796397313; l=2126;
 i=pladow@gmail.com; s=20261120; h=from:subject:message-id;
 bh=nhl0yiIpk80GPlaTFEtGHDcuWUZeZYqEaeOWGU9ccIU=;
 b=PE5N7Y8E9tLpNCM8Uzo0Xz7TTam6YzaYCIQUYpKE1VBTFKgUZNxH9LR+v34aCiort9xtzPeGI
 ocgQ3caW8KrAf+uX5QDw1bAYYBqNYtUtiJkcVGSO4BkSIF9BqIQChf7
X-Developer-Key: i=pladow@gmail.com; a=ed25519;
 pk=GEdL9uXOAV0PnykeFpXX87oqKs0/Ac0qAUc4Oow7WN4=
X-Endpoint-Received: by B4 Relay for pladow@gmail.com/20261120 with auth_id=1585
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the I2C 7-bit page-zero base address convention (0x40, 0x44,
0x48, or 0x4c) and add an I2C example node to the TI LP5860 binding.

Signed-off-by: Peter LaDow <pladow@gmail.com>
---
 .../devicetree/bindings/leds/leds-lp5860.yaml      | 44 ++++++++++++++++++++++
 1 file changed, 44 insertions(+)

diff --git a/Documentation/devicetree/bindings/leds/leds-lp5860.yaml b/Documentation/devicetree/bindings/leds/leds-lp5860.yaml
index 710fec3738ed..a7bc59304a44 100644
--- a/Documentation/devicetree/bindings/leds/leds-lp5860.yaml
+++ b/Documentation/devicetree/bindings/leds/leds-lp5860.yaml
@@ -26,6 +26,11 @@ properties:
 
   reg:
     maxItems: 1
+    description: |
+      For SPI, the chip select number.
+      For I2C, the 7-bit page-zero base address (0x40, 0x44, 0x48, or 0x4c)
+      selected by ADDR1 and ADDR0. The device consumes four consecutive 7-bit
+      addresses (base through base + 3) to access its 10-bit register space.
 
   '#address-cells':
     const: 1
@@ -116,3 +121,42 @@ examples:
             };
         };
     };
+
+  - |
+    #include <dt-bindings/gpio/gpio.h>
+    #include <dt-bindings/leds/common.h>
+
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        led-controller@40 {
+            compatible = "ti,lp5860";
+            reg = <0x40>;
+            enable-gpios = <&gpio1 1 GPIO_ACTIVE_HIGH>;
+            #address-cells = <1>;
+            #size-cells = <0>;
+
+            multi-led@0 {
+                #address-cells = <1>;
+                #size-cells = <0>;
+                reg = <0x0>;
+                color = <LED_COLOR_ID_RGB>;
+
+                led@0 {
+                    reg = <0x0>;
+                    color = <LED_COLOR_ID_RED>;
+                };
+
+                led@1 {
+                    reg = <0x1>;
+                    color = <LED_COLOR_ID_GREEN>;
+                };
+
+                led@2 {
+                    reg = <0x2>;
+                    color = <LED_COLOR_ID_BLUE>;
+                };
+            };
+        };
+    };

-- 
2.43.0

