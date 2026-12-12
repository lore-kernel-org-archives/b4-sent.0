From: NanamiKite <nanami@yosoro.hk>
Date: Sat, 12 Dec 2026 21:26:35 +0800
Subject: [PATCH v2 1/2] dt-bindings: iio: imu: Add QST QMI8658C
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-qmi8658-v2-v2-1-05e7dc8d1a7d@yosoro.hk>
References: <20261212-qmi8658-v2-v2-0-05e7dc8d1a7d@yosoro.hk>
In-Reply-To: <20261212-qmi8658-v2-v2-0-05e7dc8d1a7d@yosoro.hk>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, NanamiKite <nanami@yosoro.hk>
Cc: =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797082011; l=2813;
 i=nanami@yosoro.hk; h=from:subject:message-id;
 bh=kUSlLuYYSwcX7zjz/bphzUZU8GMei6q1S6UflJOcPQA=;
 b=nXQhVsjp1aQRiAwzq2U2A/vJv4JrrK6cQCjpjlg72d0F6EQkPajUTxB1mRQvsBx/eYmYHIsns
 7FHqlyyijjbAxFLImHFivx3K/XUZYMlG7el+QNiHULwTdVSdUsQ+JDm
X-Developer-Key: i=nanami@yosoro.hk; a=ed25519;
 pk=547Q2jsqEWm9bjQGtAn/OBVUeMr6sXvlFoaDP8VMPnc=
X-Endpoint-Received: by B4 Relay for nanami@yosoro.hk/default with auth_id=1742
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add DT binding documentation for the QST QMI8658C 6-axis IMU over I2C.

Signed-off-by: NanamiKite <nanami@yosoro.hk>
---
 .../bindings/iio/imu/qstcorp,qmi8658c.yaml         | 71 ++++++++++++++++++++++
 MAINTAINERS                                        |  5 ++
 2 files changed, 76 insertions(+)

diff --git a/Documentation/devicetree/bindings/iio/imu/qstcorp,qmi8658c.yaml b/Documentation/devicetree/bindings/iio/imu/qstcorp,qmi8658c.yaml
new file mode 100644
index 000000000..69d4c5e0c
--- /dev/null
+++ b/Documentation/devicetree/bindings/iio/imu/qstcorp,qmi8658c.yaml
@@ -0,0 +1,71 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/iio/imu/qstcorp,qmi8658c.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: QST QMI8658C 6-Axis Inertial Measurement Unit
+
+maintainers:
+  - NanamiKite <nanami@yosoro.hk>
+
+description:
+  QST QMI8658C is a 6-axis inertial measurement unit integrating a 3-axis
+  accelerometer, a 3-axis gyroscope, and an internal temperature sensor,
+  connected via an I2C bus.
+  https://www.qstcorp.com/upload/pdf/202210/13-52-27%20QMI8658C%20Datasheet%20Rev%20A%20%281%29.pdf
+
+properties:
+  compatible:
+    const: qstcorp,qmi8658c
+
+  reg:
+    maxItems: 1
+
+  vdd-supply: true
+  vddio-supply: true
+
+  interrupts:
+    minItems: 1
+    maxItems: 2
+
+  interrupt-names:
+    minItems: 1
+    maxItems: 2
+    items:
+      enum:
+        - int1
+        - int2
+
+  mount-matrix: true
+
+required:
+  - compatible
+  - reg
+  - vdd-supply
+  - vddio-supply
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/irq.h>
+
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        imu@6a {
+            compatible = "qstcorp,qmi8658c";
+            reg = <0x6a>;
+            vdd-supply = <&vdd_3v3>;
+            vddio-supply = <&vddio_1v8>;
+            interrupt-parent = <&gpio0>;
+            interrupts = <4 IRQ_TYPE_EDGE_RISING>;
+            interrupt-names = "int1";
+            mount-matrix = "1", "0", "0",
+                           "0", "1", "0",
+                           "0", "0", "1";
+        };
+    };
+...
diff --git a/MAINTAINERS b/MAINTAINERS
index ee1adff49..99edbd648 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -23143,6 +23143,11 @@ S:	Maintained
 F:	Documentation/devicetree/bindings/iio/magnetometer/qstcorp,qmc6308.yaml
 F:	drivers/iio/magnetometer/qmc6308.c
 
+QST QMI8658C 6-AXIS IMU DRIVER
+M:	NanamiKite <nanami@yosoro.hk>
+S:	Maintained
+F:	Documentation/devicetree/bindings/iio/imu/qstcorp,qmi8658c.yaml
+
 QT1010 MEDIA DRIVER
 L:	linux-media@vger.kernel.org
 S:	Orphan

-- 
2.56.1

