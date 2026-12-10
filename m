From: Richard Leitner <richard.leitner@linux.dev>
Date: Thu, 10 Dec 2026 17:15:56 +0100
Subject: [PATCH v2 2/3] dt-bindings: media: i2c: Add
 vision-components,mipi-module-controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-vc-mipi-ctrl-v2-2-3c9b6ee2c497@linux.dev>
References: <20261210-vc-mipi-ctrl-v2-0-3c9b6ee2c497@linux.dev>
In-Reply-To: <20261210-vc-mipi-ctrl-v2-0-3c9b6ee2c497@linux.dev>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Laurent Pinchart <laurent.pinchart@ideasonboard.com>
Cc: Richard Leitner <richard.leitner@linux.dev>, 
 Alexander Stein <alexander.stein@ew.tq-group.com>, 
 Gyula Kelemen <gyula.kelemen@advasolutions.com>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-media@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796919380; l=5637;
 i=richard.leitner@linux.dev; s=20250225; h=from:subject:message-id;
 bh=jCefR2O0lHjWbk8D6fXlDnLTxCEsylzJJa5Rm4D/EZc=;
 b=Xq5VNh0l4TLhdqi9pzmROQT8hQzL6rv+ZsSIUkMsBpUtDuIN2mzkHax0iIbXx8/bXXo+WPxgK
 3vseyJQdWjhDst1TwwvPCqSUUUpEhTCcE5aOlqz1U4Ku68iMMSlTevD
X-Developer-Key: i=richard.leitner@linux.dev; a=ed25519;
 pk=8hZNyyyQFqZ5ruVJsSGBSPIrmJpfDm5HwHU4QVOP1Pk=
X-Endpoint-Received: by B4 Relay for richard.leitner@linux.dev/20250225 with auth_id=350
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Vision Components MIPI camera modules feature an FPGA-based controller
between the module connector and the image sensor. The controller sits
on the host I2C bus and forwards I2C transactions addressed to the
sensor onto a separate, sensor-facing I2C bus. It also provides the
sensor clock, derived from an oscillator on the module, and switches
the on-module sensor supplies.

This binding describes this FPGA-based controller as a single, generic
compatible. All VC MIPI modules use the same controller with the same
register interface regardless of the attached sensor.

This stability "guarantee" is based on information from the vendor and
on about a decade of experience with these modules. Differences
observed so far come from FPGA bitstream revisions that fix bugs. They
do not change the register interface, are not tied to a sensor type and
cannot be distinguished by a sensor-specific compatible.

Should a module ever expose an incompatible interface a more specific
compatible can be added then.

Signed-off-by: Richard Leitner <richard.leitner@linux.dev>
---
 .../vision-components,mipi-module-controller.yaml  | 101 +++++++++++++++++++++
 MAINTAINERS                                        |   7 ++
 2 files changed, 108 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/i2c/vision-components,mipi-module-controller.yaml b/Documentation/devicetree/bindings/media/i2c/vision-components,mipi-module-controller.yaml
new file mode 100644
index 0000000000000..feb40edb2389e
--- /dev/null
+++ b/Documentation/devicetree/bindings/media/i2c/vision-components,mipi-module-controller.yaml
@@ -0,0 +1,101 @@
+# SPDX-License-Identifier: (GPL-2.0 OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/media/i2c/vision-components,mipi-module-controller.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Vision Components MIPI Camera Module Controller
+
+maintainers:
+  - Laurent Pinchart <laurent.pinchart@ideasonboard.com>
+  - Richard Leitner <richard.leitner@linux.dev>
+
+description: |-
+  The VC MIPI camera module controller is an I2C-accessible system controller
+  found on VC MIPI camera modules from Vision Components. It is implemented as
+  an FPGA-based soft core and provides unified register interface capabilities
+  for camera module control and sequencing, along with management of on-board
+  power supplies and clock generation.
+
+  The controller has two I2C interfaces, one towards the host and one towards
+  the sensor. It forwards all I2C transactions addressed to the sensor to the
+  downstream aka tunneled I2C bus. Therefore the sensor can be directly
+  accessed from the host bus. The sensor device is represented by a child node
+  in the device tree and communicates through the normal sensor device driver.
+
+  The controller also offers an optional sensor abstraction interface, which
+  is not what this binding aims for. Instead it describes the direct sensor
+  access through the tunneled I2C bus use-case.
+
+properties:
+  compatible:
+    const: vision-components,mipi-module-controller
+
+  reg:
+    maxItems: 1
+
+  vcc-supply:
+    description: Power supply of the module (3.3V)
+
+  '#clock-cells':
+    const: 0
+
+  clock-frequency:
+    description: Frequency of the sensor clock provided by the module
+
+  i2c-tunnel:
+    $ref: /schemas/i2c/i2c-controller.yaml#
+    description: Tunneled downstream I2C port towards the imaging sensor
+    unevaluatedProperties: false
+
+required:
+  - compatible
+  - reg
+  - vcc-supply
+  - '#clock-cells'
+  - clock-frequency
+  - i2c-tunnel
+
+additionalProperties: false
+
+examples:
+  - |
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        vc_mipi_ctrl: controller@10 {
+            compatible = "vision-components,mipi-module-controller";
+            reg = <0x10>;
+            vcc-supply = <&cam_3v3>;
+
+            #clock-cells = <0>;
+            clock-frequency = <37125000>;
+
+            i2c-tunnel {
+                #address-cells = <1>;
+                #size-cells = <0>;
+
+                vc_mipi_sensor: camera@60 {
+                    compatible = "ovti,ov9281";
+                    reg = <0x60>;
+
+                    clocks = <&vc_mipi_ctrl>;
+
+                    avdd-supply = <&vc_mipi_ctrl>;
+                    dvdd-supply = <&vc_mipi_ctrl>;
+                    dovdd-supply = <&vc_mipi_ctrl>;
+
+                    port {
+                        ov9281_ew_out: endpoint {
+                            remote-endpoint = <&mipi_csi_0_in>;
+                            data-lanes = <1 2>;
+                            link-frequencies = /bits/ 64 <400000000>;
+                        };
+                    };
+                };
+            };
+        };
+    };
+...
+
diff --git a/MAINTAINERS b/MAINTAINERS
index 2f49dfb82fa26..47a3890687744 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -29886,6 +29886,13 @@ S:	Maintained
 F:	Documentation/devicetree/bindings/iio/light/vishay,veml6075.yaml
 F:	drivers/iio/light/veml6075.c
 
+VISION COMPONENTS MIPI MODULE CONTROLLER DRIVER
+M:	Laurent Pinchart <laurent.pinchart@ideasonboard.com>
+M:	Richard Leitner <richard.leitner@linux.dev>
+L:	linux-media@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/media/i2c/vision-components,mipi-module-controller.yaml
+
 VISL VIRTUAL STATELESS DECODER DRIVER
 M:	Daniel Almeida <daniel.almeida@collabora.com>
 L:	linux-media@vger.kernel.org

-- 
2.53.0

