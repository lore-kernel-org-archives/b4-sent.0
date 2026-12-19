From: Bruce Tsao <bruce.tsao@analog.com>
Date: Sun, 20 Dec 2026 01:20:05 +0800
Subject: [PATCH v2 1/4] dt-bindings: iio: dac: adi,ad5758: add AD5413
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ad5413-upstream-v2-1-d4ec64d1431c@analog.com>
References: <20261220-ad5413-upstream-v2-0-d4ec64d1431c@analog.com>
In-Reply-To: <20261220-ad5413-upstream-v2-0-d4ec64d1431c@analog.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-iio@vger.kernel.org, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux@analog.com, 
 Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797700872; l=5696;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=rsv+3C0qjLydfufkMtLodWuluM060Ppf6Owe55XAhKw=;
 b=Zw6vaBzF4h8vYhpEMoeMmlY4Ow/rho5kNUlxQfUY6KY3t5/QclzF6bEvX4FXfFKvWQ+0oGwiy
 ClWwXvaxVw+Ap6/Iu/o4rSc8jNqIlRziT+fzs3b5wS5ok7LtbdTTscW
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AD5413 is a single-channel, 14-bit current and voltage output DAC.
It shares the register map and the SPI protocol of the AD5758, but has
no dc-to-dc converter, offers a single range per output function
(+/-10.5 V or 0 mA to 24 mA) and has the SPI CRC enabled after reset.
Document it in the AD5758 binding instead of in a binding of its own.

As adi,dc-dc-mode and the range properties do not apply to the AD5413,
its output function is selected with adi,ch-func. The property is used
at the top level, as adi,ad74115 does for its single channel, with the
CH_FUNC_VOLTAGE_OUTPUT and CH_FUNC_CURRENT_OUTPUT values that
adi,ad5710r and adi,max22007 use per channel. This follows the
discussion of v1 [1]; comments from the devicetree maintainers on this
choice are welcome.

Also describe the pins the binding did not cover so far and that both
devices have: the FAULT output as an interrupt, the LDAC input as a
GPIO and an external reference on REFIN as a supply. The supplies are
named after the AVDD1, AVDD2, AVSS and VLOGIC pins; they are required
for the AD5413 and optional for the AD5758.

Link: https://lore.kernel.org/r/20261128235457.525425a5@jic23-hlaptop [1]
Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 .../devicetree/bindings/iio/dac/adi,ad5758.yaml    | 104 ++++++++++++++++++++-
 1 file changed, 100 insertions(+), 4 deletions(-)

diff --git a/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml b/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml
index a0f2649129e0..c4c7e5da4f97 100644
--- a/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml
+++ b/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml
@@ -4,20 +4,61 @@
 $id: http://devicetree.org/schemas/iio/dac/adi,ad5758.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: Analog Devices AD5758 DAC
+title: Analog Devices AD5758 and AD5413 DACs
 
 maintainers:
   - Michael Hennerich <Michael.Hennerich@analog.com>
 
+description:
+  Single-channel current and voltage output DACs with an SPI interface. The
+  AD5758 is a 16-bit device with an integrated dc-to-dc converter. The AD5413
+  is a 14-bit device without the dc-to-dc converter; its output function is
+  selected with adi,ch-func.
+
 properties:
   compatible:
-    const: adi,ad5758
+    enum:
+      - adi,ad5413
+      - adi,ad5758
 
   reg:
     maxItems: 1
 
   spi-cpha: true
 
+  interrupts:
+    description: FAULT pin, active low.
+    maxItems: 1
+
+  ldac-gpios:
+    description: GPIO connected to the LDAC pin, active low.
+    maxItems: 1
+
+  avdd1-supply:
+    description: Positive analog supply on the AVDD1 pin.
+
+  avdd2-supply:
+    description: Positive low voltage analog supply on the AVDD2 pin.
+
+  avss-supply:
+    description: Negative analog supply on the AVSS pin.
+
+  vlogic-supply:
+    description: Digital supply on the VLOGIC pin.
+
+  refin-supply:
+    description:
+      External 2.5 V reference connected to the REFIN pin. If not present, the
+      internal reference is used, with REFOUT connected to REFIN.
+
+  adi,ch-func:
+    $ref: /schemas/types.yaml#/definitions/uint32
+    enum: [1, 2]
+    description:
+      Channel output function. The values are defined in
+      <dt-bindings/iio/addac/adi,ad74413r.h>. Use CH_FUNC_VOLTAGE_OUTPUT (1)
+      for voltage output or CH_FUNC_CURRENT_OUTPUT (2) for current output.
+
   adi,dc-dc-mode:
     $ref: /schemas/types.yaml#/definitions/uint32
     enum: [1, 2, 3]
@@ -96,20 +137,49 @@ required:
   - compatible
   - reg
   - spi-cpha
-  - adi,dc-dc-mode
 
 allOf:
   - $ref: /schemas/spi/spi-peripheral-props.yaml#
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: adi,ad5413
+    then:
+      properties:
+        adi,dc-dc-mode: false
+        adi,dc-dc-ilim-microamp: false
+        adi,range-microvolt: false
+        adi,range-microamp: false
+      required:
+        - avdd1-supply
+        - avdd2-supply
+        - avss-supply
+        - vlogic-supply
+        - adi,ch-func
+    else:
+      properties:
+        adi,ch-func: false
+      required:
+        - adi,dc-dc-mode
   - if:
       properties:
         adi,dc-dc-mode:
           enum: [1, 3]
+      required:
+        - adi,dc-dc-mode
     then:
       properties:
         adi,range-microvolt: false
       required:
         - adi,range-microamp
-    else:
+  - if:
+      properties:
+        adi,dc-dc-mode:
+          const: 2
+      required:
+        - adi,dc-dc-mode
+    then:
       properties:
         adi,range-microamp: false
       required:
@@ -137,4 +207,30 @@ examples:
             adi,slew-time-us = <125000>;
         };
     };
+  - |
+    #include <dt-bindings/gpio/gpio.h>
+    #include <dt-bindings/iio/addac/adi,ad74413r.h>
+    #include <dt-bindings/interrupt-controller/irq.h>
+
+    spi {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        dac@0 {
+            compatible = "adi,ad5413";
+            reg = <0>;
+            avdd1-supply = <&avdd1>;
+            avdd2-supply = <&avdd2>;
+            avss-supply = <&avss>;
+            vlogic-supply = <&vlogic>;
+            interrupt-parent = <&gpio>;
+            interrupts = <23 IRQ_TYPE_LEVEL_LOW>;
+            ldac-gpios = <&gpio 24 GPIO_ACTIVE_LOW>;
+            reset-gpios = <&gpio 22 GPIO_ACTIVE_LOW>;
+            spi-cpha;
+            spi-max-frequency = <1000000>;
+            adi,ch-func = <CH_FUNC_VOLTAGE_OUTPUT>;
+            adi,slew-time-us = <125000>;
+        };
+    };
 ...

-- 
2.53.0

