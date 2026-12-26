From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Sat, 26 Dec 2026 11:39:20 +0100
Subject: [PATCH 1/2] dt-bindings: media: i2c: Add SK Hynix Hi-1337
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-hi1337-v1-1-0304832682ab@dxdmail.cc>
References: <20261226-hi1337-v1-0-0304832682ab@dxdmail.cc>
In-Reply-To: <20261226-hi1337-v1-0-0304832682ab@dxdmail.cc>
To: Nizat Mikayilli <nacht@dxdmail.cc>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>
Cc: Venkat Yadlapati <venkat.yadlapati@yahoo.com>, 
 linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798281562; l=3666;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=4V/jukTGZkyG/brvTM8zFF5wb1bE7TK59BRIrI7jses=;
 b=RIXFw9TaFCOP17z5OFx+lamrFX8AcVn4apJbnMhQxHcu+ox59axKApTUxzAHt7hXVHfpBZ0PV
 oExHb+l6WROCuV19tbcRo1CjXTX7A8IyWzqIZkLfl5jE7xjCxIAo5ZK
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the binding for the SK Hynix Hi-1337, a 13 MP image sensor with a
4-lane MIPI CSI-2 output.

It is not compatible with the Hi-846, the registers are different. The
Hi-846 also has a shutdown pin and a two-lane mode. Neither is known for
the Hi-1337, so it gets its own file.

The Hi-1336 has the same control registers, but another chip ID and other
register values, so it is not compatible either.

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
 .../bindings/media/i2c/hynix,hi1337.yaml           | 100 +++++++++++++++++++++
 MAINTAINERS                                        |   5 ++
 2 files changed, 105 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/i2c/hynix,hi1337.yaml b/Documentation/devicetree/bindings/media/i2c/hynix,hi1337.yaml
new file mode 100644
index 000000000000..32597d06a7ed
--- /dev/null
+++ b/Documentation/devicetree/bindings/media/i2c/hynix,hi1337.yaml
@@ -0,0 +1,100 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/media/i2c/hynix,hi1337.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: SK Hynix Hi-1337 Image Sensor
+
+maintainers:
+  - Nizat Mikayilli <nacht@dxdmail.cc>
+
+description:
+  SK Hynix Hi-1337 is a 13 MP RAW10 image sensor with a 4-lane MIPI CSI-2 D-PHY
+  output.
+
+allOf:
+  - $ref: /schemas/media/video-interface-devices.yaml#
+
+properties:
+  compatible:
+    const: hynix,hi1337
+
+  reg:
+    maxItems: 1
+
+  clocks:
+    maxItems: 1
+
+  reset-gpios:
+    description: Active low reset.
+    maxItems: 1
+
+  vdda-supply:
+    description: Analogue supply.
+
+  vddd-supply:
+    description: Digital core supply.
+
+  vddio-supply:
+    description: Digital I/O supply.
+
+  port:
+    $ref: /schemas/graph.yaml#/$defs/port-base
+    additionalProperties: false
+
+    properties:
+      endpoint:
+        $ref: /schemas/media/video-interfaces.yaml#
+        unevaluatedProperties: false
+
+        properties:
+          data-lanes:
+            items:
+              - const: 1
+              - const: 2
+              - const: 3
+              - const: 4
+
+        required:
+          - link-frequencies
+
+    required:
+      - endpoint
+
+required:
+  - compatible
+  - reg
+  - clocks
+  - vdda-supply
+  - vddd-supply
+  - vddio-supply
+  - port
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/gpio/gpio.h>
+
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        camera@21 {
+            compatible = "hynix,hi1337";
+            reg = <0x21>;
+            clocks = <&camera_mclk 0>;
+            reset-gpios = <&gpio1 10 GPIO_ACTIVE_LOW>;
+            vdda-supply = <&vreg_cam_vdda>;
+            vddd-supply = <&vreg_1p1>;
+            vddio-supply = <&vreg_1p8>;
+
+            port {
+                endpoint {
+                    link-frequencies = /bits/ 64 <704000000>;
+                    remote-endpoint = <&mipi_csi2_ep>;
+                };
+            };
+        };
+    };
diff --git a/MAINTAINERS b/MAINTAINERS
index ba4249428e52..906af05a3e9a 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -12441,6 +12441,11 @@ L:	linux-kernel@vger.kernel.org
 S:	Maintained
 F:	arch/x86/kernel/cpu/hygon.c
 
+HYNIX HI1337 SENSOR DRIVER
+M:	Nizat Mikayilli <nacht@dxdmail.cc>
+S:	Maintained
+F:	Documentation/devicetree/bindings/media/i2c/hynix,hi1337.yaml
+
 HYNIX HI556 SENSOR DRIVER
 M:	Sakari Ailus <sakari.ailus@linux.intel.com>
 L:	linux-media@vger.kernel.org

-- 
2.56.1

