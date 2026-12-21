From: Rodrigo Alencar <rodrigo.alencar@analog.com>
Date: Mon, 21 Dec 2026 10:15:56 +0000
Subject: [PATCH v2 01/11] dt-bindings: iio: frequency: add adi,admv1355
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-admv1355-driver-v2-1-c8e081967204@analog.com>
References: <20261221-admv1355-driver-v2-0-c8e081967204@analog.com>
In-Reply-To: <20261221-admv1355-driver-v2-0-c8e081967204@analog.com>
To: George Mois <george.mois@analog.com>, linux-iio@vger.kernel.org, 
 linux@analog.com, devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org
Cc: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797848167; l=7331;
 i=rodrigo.alencar@analog.com; s=default; h=from:subject:message-id;
 bh=1Ykg+Vbg1uq3ZqK2cK/IBPPHduUyEJM34GEExDNjfZE=;
 b=1VSD48i/LGdb65zUBwD/Xp7mE/U42Bcp0ikbyLq500pvr1EXcAECntaw56Io2F1Mdw8PRQb4H
 tQ9iB5k5lPkAaU03bJ6pHvvza1pf0k7tpfJBFSLYwAESwM5PqI7UxJO
X-Developer-Key: i=rodrigo.alencar@analog.com; a=ed25519;
 pk=ULeHbgU/OYh/PG/4anHDfLgldFItQHAhOktYRVLMFRo=
X-Endpoint-Received: by B4 Relay for rodrigo.alencar@analog.com/default with auth_id=561
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the devicetree binding for the Analog Devices ADMV1355, a 17.7 GHz
to 55 GHz wideband microwave upconverter. It integrates an LO chain with
a x2 multiplier (8.85 GHz to 27.5 GHz LO input), an I/Q mixer fed by
baseband, complex IF or IF hybrid inputs, and two switchable RF output
chains. It is configured over a 3-wire or 4-wire SPI.

The LO input can be described as a clock. The clock is optional, as the
LO source is not always a clock provider: it can be a synthesizer
modeled by another subsystem, an external instrument, or external
hardware that hops the LO frequency and selects the matching filter
settings through the ADD_F balls. The device needs six supplies, and has
optional reset and chip enable GPIOs. Up to four devices can share a
chip select, selected by the CHIP_ADD0 and CHIP_ADD1 balls, which is
described by the standard spi-device-addr property.

The mixer input in use depends on how the board is wired, so it is
selected by the required adi,input-mode property. The baseband
common-mode voltage property only applies to the baseband input.

Co-developed-by: George Mois <george.mois@analog.com>
Signed-off-by: George Mois <george.mois@analog.com>
Signed-off-by: Rodrigo Alencar <rodrigo.alencar@analog.com>
---
 .../bindings/iio/frequency/adi,admv1355.yaml       | 162 +++++++++++++++++++++
 MAINTAINERS                                        |   6 +
 2 files changed, 168 insertions(+)

diff --git a/Documentation/devicetree/bindings/iio/frequency/adi,admv1355.yaml b/Documentation/devicetree/bindings/iio/frequency/adi,admv1355.yaml
new file mode 100644
index 000000000000..f30f1ee6974a
--- /dev/null
+++ b/Documentation/devicetree/bindings/iio/frequency/adi,admv1355.yaml
@@ -0,0 +1,162 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+# Copyright 2026 Analog Devices Inc.
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/iio/frequency/adi,admv1355.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Analog Devices ADMV1355 Microwave Upconverter
+
+maintainers:
+  - George Mois <george.mois@analog.com>
+  - Rodrigo Alencar <rodrigo.alencar@analog.com>
+
+description: |
+  The ADMV1355 is a highly integrated microwave upconverter optimized for
+  wideband radio designs operating in the 17.7 GHz to 55 GHz RF range.
+
+  The integrated local oscillator (LO) signal chain accepts LO input
+  signals in the 8.85 GHz to 27.5 GHz range with an internal 2x frequency
+  multiplier, programmable harmonic-reject filter, and I/Q phase-adjust
+  circuitry.
+
+  Three frequency translation mixer modes are supported: baseband I/Q
+  differential input (DC to 12 GHz), complex IF input (1 GHz to 12 GHz),
+  and IF hybrid input (8 GHz to 12 GHz).
+
+  Datasheet:
+    https://www.analog.com/en/products/admv1355.html
+
+properties:
+  compatible:
+    const: adi,admv1355
+
+  reg:
+    maxItems: 1
+
+  spi-max-frequency:
+    maximum: 50000000
+
+  spi-3wire: true
+
+  spi-device-addr:
+    maxItems: 1
+    items:
+      enum: [0, 1, 2, 3]
+    default: 0
+    description:
+      Chip address selected by the CHIP_ADD0 and CHIP_ADD1 balls, allowing up
+      to four devices to share a single SPI chip select. A ball left floating
+      reads as 1 due to its internal pull-up.
+
+  clocks:
+    description:
+      LO input clock. When absent, the LO input is driven by a source that is
+      not described as a clock, such as a synthesizer controlled by another
+      driver, or a test instrument. In frequency hopping systems, external
+      hardware, such as an FPGA, switches the LO frequency and selects the
+      matching filter settings through the ADD_F balls.
+    maxItems: 1
+
+  clock-names:
+    items:
+      - const: lo-input
+
+  dvdd-supply:
+    description: Digital supply (1.8 V).
+
+  vdd-bg-supply:
+    description: Bandgap reference supply (1.8 V).
+
+  vdd-lo-supply:
+    description: LO signal chain supply (1.8 V).
+
+  vdd-mix-supply:
+    description: Mixer supply (1.8 V).
+
+  vdd-vga-supply:
+    description: VGA supply (1.8 V).
+
+  vdd-drv-supply:
+    description: RF driver amplifier supply (3 V).
+
+  adi,input-mode:
+    description: |
+      Mixer input driven by the signal source, as wired on the board.
+      baseband - baseband I/Q differential inputs (DC to 12 GHz).
+      if-complex - complex IF I/Q inputs (1 GHz to 12 GHz).
+      if-hybrid - IF hybrid single-ended input, IF_HYB (8 GHz to 12 GHz).
+    $ref: /schemas/types.yaml#/definitions/string
+    enum: [baseband, if-complex, if-hybrid]
+
+  adi,baseband-vicm-microvolt:
+    description:
+      Common-mode voltage of the baseband I/Q inputs (BB_IP, BB_IN, BB_QP and
+      BB_QN), as set by the source driving them. At 0.5 V or less, the mixer
+      gate bias must be set manually for the given voltage. When absent, the
+      mixer gate bias is set automatically.
+    minimum: 0
+    maximum: 1550000
+
+  reset-gpios:
+    description: GPIO connected to the active-low RST pin.
+    maxItems: 1
+
+  enable-gpios:
+    description:
+      GPIO connected to the active-high CEN (chip enable) pin. CEN must be
+      held low until all supply voltages are stable and RST is deasserted.
+    maxItems: 1
+
+required:
+  - compatible
+  - reg
+  - dvdd-supply
+  - vdd-bg-supply
+  - vdd-lo-supply
+  - vdd-mix-supply
+  - vdd-vga-supply
+  - vdd-drv-supply
+  - adi,input-mode
+
+allOf:
+  - $ref: /schemas/spi/spi-peripheral-props.yaml#
+  - if:
+      not:
+        properties:
+          adi,input-mode:
+            const: baseband
+    then:
+      properties:
+        adi,baseband-vicm-microvolt: false
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/gpio/gpio.h>
+
+    spi {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        mixer@0 {
+            compatible = "adi,admv1355";
+            reg = <0>;
+            spi-max-frequency = <1000000>;
+            spi-device-addr = <0>;
+            clocks = <&lo_input_clk>;
+            clock-names = "lo-input";
+            dvdd-supply = <&vdd_1v8>;
+            vdd-bg-supply = <&vdd_1v8>;
+            vdd-lo-supply = <&vdd_1v8>;
+            vdd-mix-supply = <&vdd_1v8>;
+            vdd-vga-supply = <&vdd_1v8>;
+            vdd-drv-supply = <&vdd_3v0>;
+            reset-gpios = <&gpio0 88 GPIO_ACTIVE_LOW>;
+            enable-gpios = <&gpio0 89 GPIO_ACTIVE_HIGH>;
+            adi,input-mode = "baseband";
+            adi,baseband-vicm-microvolt = <250000>;
+        };
+    };
+...
diff --git a/MAINTAINERS b/MAINTAINERS
index db097828036f..4990c4430bc8 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -1893,6 +1893,12 @@ W:	https://ez.analog.com/linux-software-drivers
 F:	Documentation/devicetree/bindings/iio/frequency/adi,admv1014.yaml
 F:	drivers/iio/frequency/admv1014.c
 
+ANALOG DEVICES INC ADMV1355 DRIVER
+M:	Rodrigo Alencar <rodrigo.alencar@analog.com>
+S:	Supported
+W:	https://ez.analog.com/linux-software-drivers
+F:	Documentation/devicetree/bindings/iio/frequency/adi,admv1355.yaml
+
 ANALOG DEVICES INC ADMV8818 DRIVER
 M:	Antoniu Miclaus <antoniu.miclaus@analog.com>
 S:	Supported

-- 
2.43.0

