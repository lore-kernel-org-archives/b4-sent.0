From: Miao Tianzhong <3514767322@qq.com>
Date: Fri, 11 Dec 2026 23:21:56 +0800
Subject: [PATCH v2 1/3] dt-bindings: iio: adc: add NXP PCF8591
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-iio-pcf8591-v1-v2-1-803462724b7a@qq.com>
References: <20261211-iio-pcf8591-v1-v2-0-803462724b7a@qq.com>
In-Reply-To: <20261211-iio-pcf8591-v1-v2-0-803462724b7a@qq.com>
To: Jonathan Cameron <jic23@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Guenter Roeck <linux@roeck-us.net>, Aurelien Jarno <aurelien@aurel32.net>, 
 Maxwell Doose <maxwell@maxwelld.cc>, Joshua Crofts <crofts@kernel.org>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797002519; l=2093;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=FgMExR+RDsGKHYTchXsNI/2zWUSgu0DWsJbVVhqmnQ4=;
 b=Hu1LxVmVKM1IWAx1tJwc/LluBpUJVnBQee6AYJ8FN6thDLTm8M0w7fLn1/Cq+/xGlE7vHTGJ0
 1vV5DB0yPeqDEc9DWddZbhRyhbG9arKEbwxGlKfHnLVqxApyLOSSRu9
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a devicetree binding for the NXP PCF8591 8-bit A/D and D/A
converter. VDD and VREF are required by the hardware, so describe them
as required supplies. The optional external clock input and the IIO
channel cells are documented as well.

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 .../devicetree/bindings/iio/adc/nxp,pcf8591.yaml   | 59 ++++++++++++++++++++++
 1 file changed, 59 insertions(+)

diff --git a/Documentation/devicetree/bindings/iio/adc/nxp,pcf8591.yaml b/Documentation/devicetree/bindings/iio/adc/nxp,pcf8591.yaml
new file mode 100644
index 000000000000..d7aa44361800
--- /dev/null
+++ b/Documentation/devicetree/bindings/iio/adc/nxp,pcf8591.yaml
@@ -0,0 +1,59 @@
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
+  clocks:
+    description: |
+      External clock connected to the OSC pin. It is only used when the EXT
+      pin is tied high.
+    maxItems: 1
+
+  vdd-supply:
+    description: Supply voltage (VDD).
+
+  vref-supply:
+    description: Reference voltage (VREF) for the A/D and D/A conversion.
+
+  "#io-channel-cells":
+    const: 1
+
+required:
+  - compatible
+  - reg
+  - vdd-supply
+  - vref-supply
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

