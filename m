From: Long Zhao <longzhao@ambarella.com>
Date: Thu, 03 Dec 2026 12:35:15 +0800
Subject: [PATCH v2 1/3] dt-bindings: i2c: add Ambarella IDC controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-cv75-i2c-v2-1-8ed4bb03c85d@ambarella.com>
References: <20261203-cv75-i2c-v2-0-8ed4bb03c85d@ambarella.com>
In-Reply-To: <20261203-cv75-i2c-v2-0-8ed4bb03c85d@ambarella.com>
To: Andi Shyti <andi.shyti@kernel.org>, linux-i2c@vger.kernel.org
Cc: Long Zhao <zl020895@163.com>, linux-kernel@vger.kernel.org, 
 Long Zhao <longzhao@ambarella.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796272537; l=2327;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=JGweAtX3McmNbetRkahmp/uRJHjN7z46DAa9o7s2Qa4=;
 b=Msc+Q1jFQDYlnR1DnB5sTnJYkGe03j4ashUfu0Uu8atilTOGK9C2tA+wpMySwnQbN2nGlxHAf
 ydukrQs3WgTAv0Z6iMBpAMvnzYZIFtNvSg5goEyBxnv8vvFJYkgKAb4
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the Ambarella I2C master used on CV75. The compatible
is ambarella,cv75-i2c. clock-frequency is optional and accepts any
value from 1 kHz to 1 MHz (default 100 kHz).

Signed-off-by: Long Zhao <longzhao@ambarella.com>

---
Cc: Rob Herring <robh@kernel.org>
Cc: Krzysztof Kozlowski <krzk+dt@kernel.org>
Cc: Conor Dooley <conor+dt@kernel.org>
Cc: devicetree@vger.kernel.org
---
 .../bindings/i2c/ambarella,cv75-i2c.yaml           | 62 ++++++++++++++++++++++
 1 file changed, 62 insertions(+)

diff --git a/Documentation/devicetree/bindings/i2c/ambarella,cv75-i2c.yaml b/Documentation/devicetree/bindings/i2c/ambarella,cv75-i2c.yaml
new file mode 100644
index 000000000000..d65befcf8ae3
--- /dev/null
+++ b/Documentation/devicetree/bindings/i2c/ambarella,cv75-i2c.yaml
@@ -0,0 +1,62 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/i2c/ambarella,cv75-i2c.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Ambarella I2C controller
+
+maintainers:
+  - Long Zhao <longzhao@ambarella.com>
+
+description:
+  Ambarella I2C master controller on media SoCs such as the CV75.
+  It supports standard, fast and fast-plus modes up to 1 MHz,
+  7-bit and 10-bit addressing, and repeated start.
+  The controller input clock is the SoC APB clock (gclk_apb from the
+  RCT clock controller on CV75).
+
+allOf:
+  - $ref: /schemas/i2c/i2c-controller.yaml#
+
+properties:
+  compatible:
+    enum:
+      - ambarella,cv75-i2c
+
+  reg:
+    maxItems: 1
+
+  clocks:
+    maxItems: 1
+    description:
+      SoC APB clock that drives the controller (CV75 gclk_apb).
+
+  interrupts:
+    maxItems: 1
+
+  clock-frequency:
+    description: Desired I2C bus clock frequency in Hz.
+    minimum: 1000
+    maximum: 1000000
+    default: 100000
+
+required:
+  - compatible
+  - reg
+  - clocks
+  - interrupts
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+
+    i2c@e4008000 {
+        compatible = "ambarella,cv75-i2c";
+        reg = <0xe4008000 0x1000>;
+        clocks = <&rct 3>;
+        interrupts = <GIC_SPI 156 IRQ_TYPE_EDGE_RISING>;
+        clock-frequency = <100000>;
+    };

-- 
2.34.1

