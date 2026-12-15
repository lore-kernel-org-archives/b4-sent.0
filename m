From: Haipeng Lin <jimmie.lin@gmail.com>
Date: Mon, 14 Dec 2026 19:15:50 -0500
Subject: [PATCH v2 1/2] dt-bindings: iio: accel: add the Bosch BMA530 and
 BMA580
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-bma530-v2-1-b309a8948973@gmail.com>
References: <20261214-b4-bma530-v2-0-b309a8948973@gmail.com>
In-Reply-To: <20261214-b4-bma530-v2-0-b309a8948973@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797293771; l=2852;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=O/wAonU+xfNBaMVnlTgtEtF96tpbgBphLWeKdymK1Xw=;
 b=rEU6mS9QiM+AEfBo04eb1cR/RWVDZulhjMA5Z7Iuosg93ixltyzCcWp0BTbNo64V7B/0dmdbM
 mcEmKR5j4lYCLZP9FmYLoP9PMiVA7corR+q/Bv9FDlExldOXKGcGkDN
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The BMA5 family with BMA530/BMA580 are 16-bit triaxial accelerometers
with I2C, I3C and SPI interfaces.

Add MAINTAINERS entry for dt-binding.

Signed-off-by: Haipeng Lin <jimmie.lin@gmail.com>
---
 .../bindings/iio/accel/bosch,bma530.yaml           | 66 ++++++++++++++++++++++
 MAINTAINERS                                        |  6 ++
 2 files changed, 72 insertions(+)

diff --git a/Documentation/devicetree/bindings/iio/accel/bosch,bma530.yaml b/Documentation/devicetree/bindings/iio/accel/bosch,bma530.yaml
new file mode 100644
index 000000000000..df92d6a8be4b
--- /dev/null
+++ b/Documentation/devicetree/bindings/iio/accel/bosch,bma530.yaml
@@ -0,0 +1,66 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/iio/accel/bosch,bma530.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Bosch BMA530 and BMA580 Triaxial Acceleration Sensors
+
+maintainers:
+  - Haipeng Lin <jimmie.lin@gmail.com>
+
+description: |
+  BMA5 family of 16-bit triaxial accelerometers with I2C, I3C, and SPI
+  interfaces.
+
+  Specifications about the sensor can be found at:
+    https://www.bosch-sensortec.com/media/boschsensortec/downloads/datasheets/bst-bma530-ds000.pdf
+    https://www.bosch-sensortec.com/media/boschsensortec/downloads/datasheets/bst-bma580-ds000.pdf
+
+properties:
+  compatible:
+    enum:
+      - bosch,bma530
+      - bosch,bma580
+
+  reg:
+    maxItems: 1
+
+  interrupts:
+    minItems: 1
+    maxItems: 2
+
+  interrupt-names:
+    minItems: 1
+    items:
+      - enum: [INT1, INT2]
+      - const: INT2
+
+  vdd-supply: true
+
+  mount-matrix:
+    description: an optional 3x3 mounting rotation matrix.
+
+required:
+  - compatible
+  - reg
+  - vdd-supply
+
+additionalProperties: false
+
+examples:
+  - |
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        accelerometer@18 {
+            compatible = "bosch,bma530";
+            reg = <0x18>;
+            vdd-supply = <&vdd>;
+            mount-matrix = "-1", "0", "0",
+                           "0", "1", "0",
+                           "0", "0", "1";
+        };
+    };
+...
diff --git a/MAINTAINERS b/MAINTAINERS
index d748974b429f..cf03b19a0a71 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -4987,6 +4987,12 @@ S:	Maintained
 F:	Documentation/devicetree/bindings/iio/accel/bosch,bma400.yaml
 F:	drivers/iio/accel/bma400*
 
+BOSCH SENSORTEC BMA530/BMA580 ACCELEROMETER IIO DRIVER
+M:	Haipeng Lin <jimmie.lin@gmail.com>
+L:	linux-iio@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/iio/accel/bosch,bma530.yaml
+
 BOSCH SENSORTEC BMI270 IMU IIO DRIVER
 M:	Alex Lanzano <lanzano.alex@gmail.com>
 L:	linux-iio@vger.kernel.org

-- 
2.56.1

