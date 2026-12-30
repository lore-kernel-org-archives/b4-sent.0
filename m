From: Miao Tianzhong <3514767322@qq.com>
Date: Wed, 30 Dec 2026 10:38:34 +0800
Subject: [PATCH v5 1/3] dt-bindings: iio: adc: add NXP PCF8591
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-iio-pcf8591-v1-v5-1-e28a37bc427b@qq.com>
References: <20261230-iio-pcf8591-v1-v5-0-e28a37bc427b@qq.com>
In-Reply-To: <20261230-iio-pcf8591-v1-v5-0-e28a37bc427b@qq.com>
To: Jonathan Cameron <jic23@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor.dooley@microchip.com>, 
 Guenter Roeck <linux@roeck-us.net>, Aurelien Jarno <aurelien@aurel32.net>, 
 Maxwell Doose <maxwell@maxwelld.cc>, Joshua Crofts <crofts@kernel.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798598317; l=2381;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=XZXDY+FrTaRk8PBbnfmV3ucQKiuchnJzQhfm/wiwdJ0=;
 b=UO58GxAt/j1a7UnA8yGQXWtKo8omGlJL/ZoGiBb1D4HY0+T4l49+5KOnhdWS5FyrcVkn1WYdy
 FjHq6QUoxgZC4nrY3bjBmxauNr7FbLSiTzlY1vGsUjCH/A8noBJsQ+B
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PCF8591 is an 8-bit A/D and D/A converter with four analog inputs
(single-ended or differential), one analog output, VDD and VREF supplies,
and an optional external clock input.

Acked-by: Conor Dooley <conor.dooley@microchip.com>
Reviewed-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 .../devicetree/bindings/iio/adc/nxp,pcf8591.yaml   | 63 ++++++++++++++++++++++
 1 file changed, 63 insertions(+)

diff --git a/Documentation/devicetree/bindings/iio/adc/nxp,pcf8591.yaml b/Documentation/devicetree/bindings/iio/adc/nxp,pcf8591.yaml
new file mode 100644
index 000000000000..fa4b3a4ccd8e
--- /dev/null
+++ b/Documentation/devicetree/bindings/iio/adc/nxp,pcf8591.yaml
@@ -0,0 +1,63 @@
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
+description:
+  The PCF8591 is an 8-bit A/D and D/A converter with four analog inputs
+  and one analog output, controlled over I2C. The analog inputs can be
+  used as single-ended or differential inputs.
+
+properties:
+  compatible:
+    const: nxp,pcf8591
+
+  reg:
+    maxItems: 1
+
+  clocks:
+    description:
+      External clock connected to the OSC pin. It is only used when the
+      EXT pin is tied high.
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
+    description:
+      Channels 0 to 3 are the single-ended inputs AIN0 to AIN3, channels
+      4 to 7 the differential inputs (AIN0-AIN1, AIN0-AIN3, AIN1-AIN3 and
+      AIN2-AIN3) and channel 8 is the analog output.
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
2.98.0

