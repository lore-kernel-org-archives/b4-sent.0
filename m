From: Miao Tianzhong <3514767322@qq.com>
Date: Fri, 11 Dec 2026 13:54:27 +0800
Subject: [PATCH 1/2] dt-bindings: iio: adc: add NXP PCF8591
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-iio-pcf8591-v1-v1-1-916dc73e6190@qq.com>
References: <20261211-iio-pcf8591-v1-v1-0-916dc73e6190@qq.com>
In-Reply-To: <20261211-iio-pcf8591-v1-v1-0-916dc73e6190@qq.com>
To: Jonathan Cameron <jic23@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Guenter Roeck <linux@roeck-us.net>, Aurelien Jarno <aurelien@aurel32.net>, 
 Maxwell Doose <maxwell@maxwelld.cc>, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796968485; l=2000;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=Da9TN5ZVHTlGRwnwo02A1FN23+tvN6HhwBPGPSJyaL0=;
 b=h9ujYaFs/gLzarMRd+15UMrzeyNyRWPqqgRgXgLLjkPu0bpcjTB6T6SZMEwzxnahEA55CihAr
 zwfFntvSEaqAFRI7ZvOGbDidagMUn1X4zemIyXIFkti2aHofxDOKPps
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a devicetree binding for the NXP PCF8591 8-bit A/D and D/A
converter. The optional vdd-supply describes the supply voltage of the
chip, and the optional vref-supply the reference voltage used for the
A/D and D/A conversion.

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 .../devicetree/bindings/iio/adc/nxp,pcf8591.yaml   | 52 ++++++++++++++++++++++
 1 file changed, 52 insertions(+)

diff --git a/Documentation/devicetree/bindings/iio/adc/nxp,pcf8591.yaml b/Documentation/devicetree/bindings/iio/adc/nxp,pcf8591.yaml
new file mode 100644
index 000000000000..488d2f55012e
--- /dev/null
+++ b/Documentation/devicetree/bindings/iio/adc/nxp,pcf8591.yaml
@@ -0,0 +1,52 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/iio/adc/nxp,pcf8591.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: NXP PCF8591 8-bit A/D and D/A converter
+
+maintainers:
+  - Miao Tianzhong <3514767322@qq.com>
+
+description: |
+  The PCF8591 is an 8-bit A/D and D/A converter with four analog inputs and
+  one analog output, controlled over I2C. The analog inputs can be used as
+  single-ended or differential inputs.
+
+properties:
+  compatible:
+    const: nxp,pcf8591
+
+  reg:
+    maxItems: 1
+
+  vdd-supply:
+    description: |
+      Supply voltage for the chip. When present, the driver enables it
+      during probe.
+
+  vref-supply:
+    description: |
+      Reference voltage for the A/D and D/A conversion. When present, the
+      driver reports the scale for the exposed channels.
+
+required:
+  - compatible
+  - reg
+
+additionalProperties: false
+
+examples:
+  - |
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        adc@48 {
+            compatible = "nxp,pcf8591";
+            reg = <0x48>;
+            vdd-supply = <&vcc_3v3>;
+            vref-supply = <&vcc_3v3>;
+        };
+    };

-- 
2.56.1

