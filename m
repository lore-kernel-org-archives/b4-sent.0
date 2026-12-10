From: Miao Tianzhong <3514767322@qq.com>
Date: Thu, 10 Dec 2026 20:24:22 +0800
Subject: [PATCH 2/2] dt-bindings: hwmon: add NXP PCF8591
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-hwmon-pcf8591-v1-v1-2-c68a0f3b769b@qq.com>
References: <20261210-hwmon-pcf8591-v1-v1-0-c68a0f3b769b@qq.com>
In-Reply-To: <20261210-hwmon-pcf8591-v1-v1-0-c68a0f3b769b@qq.com>
To: Guenter Roeck <linux@roeck-us.net>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Aurelien Jarno <aurelien@aurel32.net>, 
 linux-hwmon@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796905610; l=1438;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=Cl5bFF7ygoneXlXLak/GNv3O+GK+0r93fgiaVYgWZoI=;
 b=MYwBunWEK9iJpi7KAWPKPUJsDzCnOWmRUNX/Ro0Ix9qrXZayIV7ScxHgicS3BfTbngy9RnxAQ
 RQ1f0oDR9G3ALP9ykvqoakDvtQbCFVa4zKZ6PeHRnaldZAI2LjREltc
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a devicetree binding for the NXP PCF8591 8-bit A/D and D/A
converter, so that boards can instantiate the device from their
devicetree.

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 .../devicetree/bindings/hwmon/nxp,pcf8591.yaml     | 39 ++++++++++++++++++++++
 1 file changed, 39 insertions(+)

diff --git a/Documentation/devicetree/bindings/hwmon/nxp,pcf8591.yaml b/Documentation/devicetree/bindings/hwmon/nxp,pcf8591.yaml
new file mode 100644
index 000000000000..b7bff64695fe
--- /dev/null
+++ b/Documentation/devicetree/bindings/hwmon/nxp,pcf8591.yaml
@@ -0,0 +1,39 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/hwmon/nxp,pcf8591.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: NXP PCF8591 8-bit A/D and D/A converter
+
+maintainers:
+  - Guenter Roeck <linux@roeck-us.net>
+
+description: |
+  The PCF8591 is an 8-bit A/D and D/A converter with four analog inputs
+  and one analog output, controlled over I2C.
+
+properties:
+  compatible:
+    const: nxp,pcf8591
+
+  reg:
+    maxItems: 1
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
+        };
+    };

-- 
2.56.1

