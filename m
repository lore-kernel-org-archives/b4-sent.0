From: Bruce Tsao <bruce.tsao@analog.com>
Date: Thu, 31 Dec 2026 22:45:38 +0800
Subject: [PATCH v3 2/9] dt-bindings: iio: dac: adi,ad5758: add AD5413
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ad5413-upstream-v3-2-cdb880ce3280@analog.com>
References: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
In-Reply-To: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728353; l=6796;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=QxCSA+VTGawPVzjU8qZ5Yuib4o3ObY1WO/n0heuOSsI=;
 b=L8amdfM+xcjdDOCRu9T13amuhvBMt8VREvkQ7WNNdqCeXQwNJyl+jxyCJt7BPOb6ditCDUMIW
 +54bsiNram2AgqSd7XTaABApV2KLOab3FAnMMdo+20UKa6VZNzIJcFO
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
GPIO and an external reference on REFIN as a supply.

The AD5413 needs a negative AVSS for the voltage output; with AVSS tied
to AGND only the current output is supported. Require avss-supply for
the voltage output.

Document the polarity expected for reset-gpios, as the examples differ:
the AD5758 keeps the convention of its driver, with a logical high
level releasing reset, while for the AD5413 the GPIO flag describes the
asserted state.

Link: https://lore.kernel.org/r/20261128235457.525425a5@jic23-hlaptop [1]
Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 .../devicetree/bindings/iio/dac/adi,ad5758.yaml    | 113 +++++++++++++++++++--
 1 file changed, 105 insertions(+), 8 deletions(-)

diff --git a/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml b/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml
index a9b040ac3dee..dbf08e393958 100644
--- a/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml
+++ b/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml
@@ -4,20 +4,36 @@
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
   avdd1-supply:
     description: Positive analog supply on the AVDD1 pin.
 
@@ -32,6 +48,19 @@ properties:
   vlogic-supply:
     description: Digital supply on the VLOGIC pin.
 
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
@@ -93,6 +122,10 @@ properties:
           - const: 22000
 
   reset-gpios:
+    description: |
+      Reset GPIO. For adi,ad5758 this property uses the legacy driver
+      convention, with a logical high level releasing reset. For adi,ad5413
+      the GPIO polarity describes the asserted reset state.
     maxItems: 1
 
   adi,dc-dc-ilim-microamp:
@@ -110,7 +143,6 @@ required:
   - compatible
   - reg
   - spi-cpha
-  - adi,dc-dc-mode
   - avdd1-supply
   - avdd2-supply
   - vlogic-supply
@@ -119,19 +151,36 @@ allOf:
   - $ref: /schemas/spi/spi-peripheral-props.yaml#
   - if:
       properties:
-        adi,dc-dc-mode:
-          enum: [1, 3]
+        compatible:
+          contains:
+            const: adi,ad5413
     then:
       properties:
+        adi,dc-dc-mode: false
+        adi,dc-dc-ilim-microamp: false
         adi,range-microvolt: false
+        adi,range-microamp: false
       required:
-        - adi,range-microamp
+        - adi,ch-func
     else:
       properties:
-        adi,range-microamp: false
+        adi,ch-func: false
       required:
-        - adi,range-microvolt
+        - adi,dc-dc-mode
+  - if:
+      properties:
+        adi,ch-func:
+          const: 1
+      required:
+        - adi,ch-func
+    then:
+      required:
+        - avss-supply
   - if:
+      properties:
+        compatible:
+          contains:
+            const: adi,ad5758
       anyOf:
         - properties:
             adi,dc-dc-mode:
@@ -149,6 +198,28 @@ allOf:
     then:
       required:
         - avss-supply
+  - if:
+      properties:
+        adi,dc-dc-mode:
+          enum: [1, 3]
+      required:
+        - adi,dc-dc-mode
+    then:
+      properties:
+        adi,range-microvolt: false
+      required:
+        - adi,range-microamp
+  - if:
+      properties:
+        adi,dc-dc-mode:
+          const: 2
+      required:
+        - adi,dc-dc-mode
+    then:
+      properties:
+        adi,range-microamp: false
+      required:
+        - adi,range-microvolt
 
 unevaluatedProperties: false
 
@@ -176,4 +247,30 @@ examples:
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

