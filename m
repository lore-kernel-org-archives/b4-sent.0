From: Patrick Fischer <admin@tsv-stahl-riesa.de>
Date: Sun, 29 Nov 2026 19:54:48 +0100
Subject: [PATCH RFC 1/2] dt-bindings: input: touchscreen: Add Maxim
 MAX11936
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-upstream-touch-max11936-v1-1-6f98b121b56b@tsv-stahl-riesa.de>
References: <20261129-upstream-touch-max11936-v1-0-6f98b121b56b@tsv-stahl-riesa.de>
In-Reply-To: <20261129-upstream-touch-max11936-v1-0-6f98b121b56b@tsv-stahl-riesa.de>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Henrik Rydberg <rydberg@bitmath.org>, 
 Svyatoslav Ryhel <clamor95@gmail.com>, linux-input@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Patrick Fischer <admin@tsv-stahl-riesa.de>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795978495; l=3472;
 i=admin@tsv-stahl-riesa.de; s=20261020; h=from:subject:message-id;
 bh=ADLJ5PSSkY+h3L4iVigQjK6IE8cNIPqfF3FuVxS0dH0=;
 b=C8v1vQCtjx4eRjaxiOxJwlyb0zmD/b1VVRr8VBKAM9H+l21yeqq45PCA5LUXm49V6gmVSJgXL
 vSyeD5QqNRxACrWY87hxSA/auAEj0wL9BxHgL7F+b933ju05ZyA8Xqb
X-Developer-Key: i=admin@tsv-stahl-riesa.de; a=ed25519;
 pk=D+v6EloYcEY9PIUHFyTM5sqcGIU/fIXzLUdkR8vjAtk=
X-Endpoint-Received: by B4 Relay for admin@tsv-stahl-riesa.de/20261020 with auth_id=1251
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MAX11936 is a capacitive touchscreen controller on SPI from Maxim's
SmartTouch family, found in the NVIDIA Tegra Note 7. It scans the panel,
delivers raw frames instead of touch coordinates and holds its interrupt
line low while a frame is ready.

There is no public datasheet. The part number comes from the version
string of the vendor's Android daemon ("Maxim 11936"). The panel geometry
(40 drive x 24 sense lines) and the tuning of the evaluation are fixed for
the one panel known with this controller, and nothing in them is a choice
of the board. The driver therefore keeps them as match data of the
compatible instead of DT properties.

Signed-off-by: Patrick Fischer <admin@tsv-stahl-riesa.de>
---
Questions on the binding:
- Is "maxim,max11936" acceptable as compatible without a datasheet or a
  product page?
- The supplies are named avdd and dvdd after their use on the board; I
  have no pin names. Fine?
- If another panel with this controller shows up, would it get its own
  compatible (e.g. a board compatible in front of "maxim,max11936")?

Tool use (see Documentation/process/generated-content.rst): Claude Code
wrote this binding; I reviewed it.
---
 .../bindings/input/touchscreen/maxim,max11936.yaml | 73 ++++++++++++++++++++++
 1 file changed, 73 insertions(+)

diff --git a/Documentation/devicetree/bindings/input/touchscreen/maxim,max11936.yaml b/Documentation/devicetree/bindings/input/touchscreen/maxim,max11936.yaml
new file mode 100644
index 000000000000..2cb7088950d8
--- /dev/null
+++ b/Documentation/devicetree/bindings/input/touchscreen/maxim,max11936.yaml
@@ -0,0 +1,73 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/input/touchscreen/maxim,max11936.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Maxim MAX11936 touchscreen controller
+
+maintainers:
+  - Patrick Fischer <admin@tsv-stahl-riesa.de>
+
+description:
+  Capacitive touchscreen controller on SPI from Maxim's SmartTouch family,
+  as used in the NVIDIA Tegra Note 7. The controller scans the panel and
+  delivers raw frames; it holds its interrupt line low while a frame is
+  ready.
+
+properties:
+  compatible:
+    const: maxim,max11936
+
+  reg:
+    maxItems: 1
+
+  interrupts:
+    maxItems: 1
+    description:
+      Level triggered; the controller holds the line active until the frame
+      has been read.
+
+  reset-gpios:
+    maxItems: 1
+
+  avdd-supply:
+    description: Analog supply
+
+  dvdd-supply:
+    description: Digital supply
+
+required:
+  - compatible
+  - reg
+  - interrupts
+  - reset-gpios
+  - avdd-supply
+  - dvdd-supply
+
+allOf:
+  - $ref: touchscreen.yaml#
+  - $ref: /schemas/spi/spi-peripheral-props.yaml#
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/gpio/gpio.h>
+    #include <dt-bindings/interrupt-controller/irq.h>
+
+    spi {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        touchscreen@0 {
+            compatible = "maxim,max11936";
+            reg = <0>;
+            spi-max-frequency = <12000000>;
+            interrupt-parent = <&gpio>;
+            interrupts = <82 IRQ_TYPE_LEVEL_LOW>;
+            reset-gpios = <&gpio 84 GPIO_ACTIVE_LOW>;
+            avdd-supply = <&avdd_ts>;
+            dvdd-supply = <&dvdd_lcd>;
+        };
+    };

-- 
2.56.1

