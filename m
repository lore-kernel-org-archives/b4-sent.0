From: Aurelie Fontaine <aurelie.fontaine@tdk.com>
Date: Mon, 07 Dec 2026 15:17:09 +0100
Subject: [PATCH 1/6] dt-bindings: iio: magnetometer: add TDK-Invensense
 ICT-1531x
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-iio-mag-ict1531x-v1-1-e64942d73e49@tdk.com>
References: <20261207-iio-mag-ict1531x-v1-0-e64942d73e49@tdk.com>
In-Reply-To: <20261207-iio-mag-ict1531x-v1-0-e64942d73e49@tdk.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aurelie Fontaine <aurelie.fontaine@tdk.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796653037; l=2911;
 i=aurelie.fontaine@tdk.com; s=20261207; h=from:subject:message-id;
 bh=sXr6GtEKCW9Lf79j/dNvHzdj4z7sLq/aVo0G3+/icy8=;
 b=o68UfTkBYP5l+xcaPEzoC6pH9v3UjYvUVZSvmEGy8MXotZBVOMHv2ggT7ZhI4P4mtqEi/jupI
 x58s2p+OGW5A/CjqYEMaytd5bA8d6KhaOLd+qm6Ajcu+axYnP86QkOf
X-Developer-Key: i=aurelie.fontaine@tdk.com; a=ed25519;
 pk=pv0WyxZm5hYkO8AL1UtIgOYL7E6rg8MOBfqHD+5ItyM=
X-Endpoint-Received: by B4 Relay for aurelie.fontaine@tdk.com/20261207 with auth_id=1776
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the device tree bindings for TDK Invensense ICT-15318 and ICT-15312
3-axis magnetometer sensors.

Signed-off-by: Aurelie Fontaine <aurelie.fontaine@tdk.com>
---
 .../iio/magnetometer/invensense,ict15318.yaml      | 58 ++++++++++++++++++++++
 MAINTAINERS                                        |  9 ++++
 2 files changed, 67 insertions(+)

diff --git a/Documentation/devicetree/bindings/iio/magnetometer/invensense,ict15318.yaml b/Documentation/devicetree/bindings/iio/magnetometer/invensense,ict15318.yaml
new file mode 100644
index 000000000000..52bd75bd9921
--- /dev/null
+++ b/Documentation/devicetree/bindings/iio/magnetometer/invensense,ict15318.yaml
@@ -0,0 +1,58 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/iio/imu/invensense,ict15318.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: InvenSense ICT-1531x Magnetometer Unit
+
+maintainers:
+  - Aurelie Fontaine <aurelie.fontaine@tdk.com>
+
+description: |
+  High Precision 3-axis TMR magnetometer sensor.
+
+  It has a configurable host interface that supports I3C and I2C serial
+  communication.
+
+  Hardware-based reset coil mechanism reduces and stabilizes offset shift
+  in challenging external magnetic environments, while maintaining the lowest
+  power consumption.
+
+properties:
+  compatible:
+    enum:
+      - invensense,ict15312
+      - invensense,ict15318
+
+  reg:
+    maxItems: 1
+
+  vdd-supply:
+    description: Regulator that provides power to the sensor
+
+  mount-matrix:
+    description: 3x3 mounting rotation matrix.
+
+required:
+  - compatible
+  - reg
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        ict15318@1e {
+            compatible = "invensense,ict15318";
+            reg = <0x1e>;
+            vdd-supply = <&vdd>;
+            mount-matrix = "1", "0", "0",
+                           "0", "1", "0",
+                           "0", "0", "1";
+
+        };
+    };
\ No newline at end of file
diff --git a/MAINTAINERS b/MAINTAINERS
index 02015eaec312..cb392c312ec6 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -13995,6 +13995,15 @@ W:	https://invensense.tdk.com/
 F:	Documentation/devicetree/bindings/iio/imu/invensense,icm45600.yaml
 F:	drivers/iio/imu/inv_icm45600/
 
+INVENSENSE ICT-1531x MAGNETOMETER DRIVER
+M:	Aurelie Fontaine <aurelie.fontaine@tdk.com>
+L:	linux-iio@vger.kernel.org
+S:	Maintained
+W:	https://invensense.tdk.com/
+F:	Documentation/ABI/testing/sysfs-bus-iio-ict1531x
+F:	Documentation/devicetree/bindings/iio/magnetometer/invensense,ict1531x.yaml
+F:	drivers/iio/magnetometer/ict1531x/
+
 INVENSENSE MPU-3050 GYROSCOPE DRIVER
 M:	Linus Walleij <linusw@kernel.org>
 L:	linux-iio@vger.kernel.org

-- 
2.34.1

