From: Liu Yufei <lyf98405@gmail.com>
Date: Mon, 28 Dec 2026 17:01:03 +0800
Subject: [PATCH 1/2] dt-bindings: i2c: Add HiSilicon Hi3516CV610 I2C
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-b4-hi3516cv610-i2c-v1-1-73099003ab35@gmail.com>
References: <20261228-b4-hi3516cv610-i2c-v1-0-73099003ab35@gmail.com>
In-Reply-To: <20261228-b4-hi3516cv610-i2c-v1-0-73099003ab35@gmail.com>
To: Andi Shyti <andi.shyti@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-i2c@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Liu Yufei <lyf98405@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798448463; l=1814;
 i=lyf98405@gmail.com; s=20261028; h=from:subject:message-id;
 bh=GQB4me/j133/+4EubEPCbDKV9Qz30foaIGi+T64twc8=;
 b=fS/Ifqaf8WvtFaQD8vlDHqHRtiIZZGxo8ujYPzy6DuG6lyS8l4cLpLCuvzCPIa+uQ1M3Gwz15
 cRXahTBwhpHApuEwv2o6iJu69SIfpR7y7N3zRopcnubMXCSYRvM5eUo
X-Developer-Key: i=lyf98405@gmail.com; a=ed25519;
 pk=lc+pS6pGKgsSIrWd9Plh5gs4dnZRQT6qkyv+hvAy7hs=
X-Endpoint-Received: by B4 Relay for lyf98405@gmail.com/20261028 with auth_id=1873
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Devicetree binding schema for the HiSilicon Hi3516CV610 I2C controller.

Signed-off-by: Liu Yufei <lyf98405@gmail.com>
---
 .../bindings/i2c/hisilicon,hi3516cv610-i2c.yaml    | 58 ++++++++++++++++++++++
 1 file changed, 58 insertions(+)

diff --git a/Documentation/devicetree/bindings/i2c/hisilicon,hi3516cv610-i2c.yaml b/Documentation/devicetree/bindings/i2c/hisilicon,hi3516cv610-i2c.yaml
new file mode 100644
index 000000000..f5a705031
--- /dev/null
+++ b/Documentation/devicetree/bindings/i2c/hisilicon,hi3516cv610-i2c.yaml
@@ -0,0 +1,58 @@
+# SPDX-License-Identifier: GPL-2.0-only OR BSD-2-Clause
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/i2c/hisilicon,hi3516cv610-i2c.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: HiSilicon Hi3516CV610 I2C controller
+
+maintainers:
+  - Liu Yufei <lyf98405@gmail.com>
+
+allOf:
+  - $ref: /schemas/i2c/i2c-controller.yaml#
+
+properties:
+  compatible:
+    const: hisilicon,hi3516cv610-i2c
+
+  reg:
+    maxItems: 1
+
+  interrupts:
+    maxItems: 1
+
+  clocks:
+    maxItems: 1
+
+  clock-frequency:
+    default: 100000
+    maximum: 400000
+
+  resets:
+    maxItems: 1
+
+required:
+  - compatible
+  - reg
+  - interrupts
+  - clocks
+  - resets
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+    #include <dt-bindings/interrupt-controller/irq.h>
+
+    i2c@11060000 {
+        compatible = "hisilicon,hi3516cv610-i2c";
+        reg = <0x11060000 0x1000>;
+        interrupts = <GIC_SPI 15 IRQ_TYPE_LEVEL_HIGH>;
+        clocks = <&crg 22>;
+        resets = <&crg 16>;
+        clock-frequency = <400000>;
+        #address-cells = <1>;
+        #size-cells = <0>;
+    };

-- 
2.53.0

