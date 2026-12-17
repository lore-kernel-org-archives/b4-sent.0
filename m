From: Haipeng Lin <jimmie.lin@gmail.com>
Date: Thu, 17 Dec 2026 00:20:20 -0500
Subject: [PATCH 1/3] dt-bindings: pinctrl: add MediaTek MT6835 pin
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-mt6835-pinctrl-v1-1-d20dbbb65f03@gmail.com>
References: <20261217-mt6835-pinctrl-v1-0-d20dbbb65f03@gmail.com>
In-Reply-To: <20261217-mt6835-pinctrl-v1-0-d20dbbb65f03@gmail.com>
To: Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sean Wang <sean.wang@kernel.org>
Cc: linux-gpio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Haipeng Lin <jimmie.lin@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797484962; l=7012;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=4/toswU0QCokWbiOj5EYKqGD3QPiDd11/iNkZXbvhtI=;
 b=ZDBXlT6n8o80T/Yc6r6d2ngxXNTKc0MP4waMt7v6aaT15oXAHjRzAJLZJSVFzwmK1usKArNyP
 iukvem1WwZwBTZnMxTphM2ecnsbO9fr24NMVygZ45nZN+Z+p47TBH3o
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add devicetree bindings for the MediaTek MT6835 pin controller
covering 193 physical GPIOs and 20 EINT-only virtual GPIOs
across 9 GPIO/IOCFG register bases and 4 EINT blocks.

Most pins use standard pull-up/pull-down configuration.
31 pins use PUPD/R1/R0 pull configuration (MTK_PUPD_SET_R1R0_*), and
the 20 I2C pins (GPIO127-146) also support raw pull-resistance
selection (MTK_PULL_SET_RSEL_*) as on MT6858.

Signed-off-by: Haipeng Lin <jimmie.lin@gmail.com>
---
 .../bindings/pinctrl/mediatek,mt6835-pinctrl.yaml  | 199 +++++++++++++++++++++
 1 file changed, 199 insertions(+)

diff --git a/Documentation/devicetree/bindings/pinctrl/mediatek,mt6835-pinctrl.yaml b/Documentation/devicetree/bindings/pinctrl/mediatek,mt6835-pinctrl.yaml
new file mode 100644
index 000000000000..3488cc9cdb1f
--- /dev/null
+++ b/Documentation/devicetree/bindings/pinctrl/mediatek,mt6835-pinctrl.yaml
@@ -0,0 +1,199 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/pinctrl/mediatek,mt6835-pinctrl.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6835 Pin Controller
+
+maintainers:
+  - Haipeng Lin <jimmie.lin@gmail.com>
+
+description:
+  The MediaTek MT6835 pin controller is used to control SoC pins.
+
+properties:
+  compatible:
+    const: mediatek,mt6835-pinctrl
+
+  reg:
+    items:
+      - description: pin controller base
+      - description: lm group IO
+      - description: rb group IO
+      - description: bl group IO
+      - description: bm group IO
+      - description: br group IO
+      - description: lt group IO
+      - description: rm group IO
+      - description: rt group IO
+      - description: EINT controller W block
+      - description: EINT controller E block
+      - description: EINT controller S block
+      - description: EINT controller C block
+
+  reg-names:
+    items:
+      - const: base
+      - const: lm
+      - const: rb
+      - const: bl
+      - const: bm
+      - const: br
+      - const: lt
+      - const: rm
+      - const: rt
+      - const: eint-w
+      - const: eint-e
+      - const: eint-s
+      - const: eint-c
+
+  gpio-controller: true
+
+  '#gpio-cells':
+    description:
+      Number of cells in GPIO specifier. Since the generic GPIO binding is used,
+      the amount of cells must be specified as 2. See the below mentioned gpio
+      binding representation for description of particular cells.
+    const: 2
+
+  gpio-ranges:
+    maxItems: 1
+
+  gpio-line-names:
+    maxItems: 213
+
+  interrupts:
+    description: The interrupt outputs to sysirq
+    maxItems: 1
+
+  interrupt-controller: true
+
+  '#interrupt-cells':
+    const: 2
+
+# PIN CONFIGURATION NODES
+patternProperties:
+  '-pins$':
+    type: object
+    additionalProperties: false
+
+    patternProperties:
+      '^pins':
+        type: object
+        allOf:
+          - $ref: /schemas/pinctrl/pincfg-node.yaml
+          - $ref: /schemas/pinctrl/pinmux-node.yaml
+        description:
+          A pinctrl node should contain at least one subnode representing the
+          pinctrl groups available on the machine. Each subnode will list the
+          pins it needs, and how they should be configured, with regard to muxer
+          configuration, pullups, drive strength, input enable/disable and input
+          schmitt.
+
+        properties:
+          pinmux:
+            description:
+              Integer array, represents gpio pin number and mux setting.
+              Supported pin number and mux are defined as macros in
+              arch/arm64/boot/dts/mediatek/mt6835-pinfunc.h.
+
+          drive-strength:
+            enum: [2, 4, 6, 8, 10, 12, 14, 16]
+            description:
+              Drive strength in mA. GPIO79-84 support at most 8 mA, and GPIO159
+              has a fixed drive strength.
+
+          bias-pull-down:
+            oneOf:
+              - type: boolean
+                description: normal pull down.
+              - enum: [100, 101, 102, 103]
+                description: PUPD/R1/R0 pull down type. See MTK_PUPD_SET_R1R0_
+                  defines in dt-bindings/pinctrl/mt65xx.h.
+              - enum: [200, 201, 202, 203, 204, 205, 206, 207]
+                description: RSEL pull down type. See MTK_PULL_SET_RSEL_ defines
+                  in dt-bindings/pinctrl/mt65xx.h.
+
+          bias-pull-up:
+            oneOf:
+              - type: boolean
+                description: normal pull up.
+              - enum: [100, 101, 102, 103]
+                description: PUPD/R1/R0 pull up type. See MTK_PUPD_SET_R1R0_
+                  defines in dt-bindings/pinctrl/mt65xx.h.
+              - enum: [200, 201, 202, 203, 204, 205, 206, 207]
+                description: RSEL pull up type. See MTK_PULL_SET_RSEL_ defines
+                  in dt-bindings/pinctrl/mt65xx.h.
+
+          bias-disable: true
+
+          output-high: true
+
+          output-low: true
+
+          input-enable: true
+
+          input-disable: true
+
+          input-schmitt-enable: true
+
+          input-schmitt-disable: true
+
+        required:
+          - pinmux
+
+        additionalProperties: false
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - interrupts
+  - interrupt-controller
+  - '#interrupt-cells'
+  - gpio-controller
+  - '#gpio-cells'
+  - gpio-ranges
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+    #include <dt-bindings/pinctrl/mt65xx.h>
+    #define PINMUX_GPIO129__FUNC_SCL1 (MTK_PIN_NO(129) | 1)
+    #define PINMUX_GPIO130__FUNC_SDA1 (MTK_PIN_NO(130) | 1)
+
+    pio: pinctrl@10005000 {
+        compatible = "mediatek,mt6835-pinctrl";
+        reg = <0x10005000 0x1000>,
+              <0x11b10000 0x1000>,
+              <0x11c40000 0x1000>,
+              <0x11d10000 0x1000>,
+              <0x11d30000 0x1000>,
+              <0x11d40000 0x1000>,
+              <0x11e30000 0x1000>,
+              <0x11eb0000 0x1000>,
+              <0x11ec0000 0x1000>,
+              <0x11e60000 0x1000>,
+              <0x11ee0000 0x1000>,
+              <0x11de0000 0x1000>,
+              <0x1c01e000 0x1000>;
+        reg-names = "base", "lm", "rb", "bl", "bm", "br", "lt", "rm", "rt",
+                    "eint-w", "eint-e", "eint-s", "eint-c";
+        gpio-controller;
+        #gpio-cells = <2>;
+        gpio-ranges = <&pio 0 0 213>;
+        interrupt-controller;
+        interrupts = <GIC_SPI 239 IRQ_TYPE_LEVEL_HIGH 0>;
+        #interrupt-cells = <2>;
+
+        i2c1-pins {
+            pins-bus {
+                pinmux = <PINMUX_GPIO129__FUNC_SCL1>,
+                         <PINMUX_GPIO130__FUNC_SDA1>;
+                bias-pull-up;
+            };
+        };
+    };

-- 
2.56.1

