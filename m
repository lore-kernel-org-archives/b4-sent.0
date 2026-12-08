From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Tue, 08 Dec 2026 21:33:10 +0300
Subject: [PATCH v7 2/6] dt-bindings: soc: Add Cortina Systems CS7542 global
 controls
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-cs7542-syscon-v7-2-94bc3b586968@gmail.com>
References: <20261208-cs7542-syscon-v7-0-94bc3b586968@gmail.com>
In-Reply-To: <20261208-cs7542-syscon-v7-0-94bc3b586968@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <masneyb@kernel.org>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, Fil Dunsky <filipp.dunsky@gmail.com>
Cc: linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-gpio@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796754789; l=5532;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=MebfV+/Ah85dVDf7O6KTu8AAiXPU6/GsAQ4eDe8/S+Y=;
 b=PLtMWaKjAZEnTbWG3EEb4szqiD5tLNkDRKb3ReQIrqd3c+qE3YyVX2179+Gs9ihT42cTH7sgy
 id4RQY2CgSlBYK2C79A1D5rkIhXPNichL3FB0bzIREDj5/pAMEy/VfF
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the CS7542 syscon, its clock and pinctrl children and the
individual reset lines. The clock child exposes the three rates
selected by the boot straps.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 .../bindings/clock/cortina,cs7542-clock.yaml       | 32 +++++++++
 .../soc/cortina/cortina,cs7542-syscon.yaml         | 79 ++++++++++++++++++++++
 include/dt-bindings/clock/cortina,cs7542-clock.h   |  9 +++
 include/dt-bindings/reset/cortina,cs7542-reset.h   | 18 +++++
 4 files changed, 138 insertions(+)

diff --git a/Documentation/devicetree/bindings/clock/cortina,cs7542-clock.yaml b/Documentation/devicetree/bindings/clock/cortina,cs7542-clock.yaml
new file mode 100644
index 000000000000..49ac9ec7f7fe
--- /dev/null
+++ b/Documentation/devicetree/bindings/clock/cortina,cs7542-clock.yaml
@@ -0,0 +1,32 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/clock/cortina,cs7542-clock.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Cortina Systems CS7542 clocks
+
+maintainers:
+  - Fil Dunsky <filipp.dunsky@gmail.com>
+
+description:
+  The clock controller is part of the CS7542 global control block. It
+  provides the APB, CPU and AXI rates selected by the boot straps.
+  The output identifiers are defined in
+  dt-bindings/clock/cortina,cs7542-clock.h.
+
+properties:
+  $nodename:
+    const: clock-controller
+
+  compatible:
+    const: cortina,cs7542-clock
+
+  "#clock-cells":
+    const: 1
+
+required:
+  - compatible
+  - "#clock-cells"
+
+additionalProperties: false
diff --git a/Documentation/devicetree/bindings/soc/cortina/cortina,cs7542-syscon.yaml b/Documentation/devicetree/bindings/soc/cortina/cortina,cs7542-syscon.yaml
new file mode 100644
index 000000000000..427c0311974a
--- /dev/null
+++ b/Documentation/devicetree/bindings/soc/cortina/cortina,cs7542-syscon.yaml
@@ -0,0 +1,79 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/soc/cortina/cortina,cs7542-syscon.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Cortina Systems CS7542 global control block
+
+maintainers:
+  - Fil Dunsky <filipp.dunsky@gmail.com>
+
+description:
+  The global control block contains the boot strap status, GPIO/peripheral
+  mux registers, reset controls and the secondary CPU release register.
+  It also contains controller reset lines. Individual
+  reset lines control NI, FE, TM, scheduler, QM, NI XRAM and the entire DMA
+  block (LSO and SSP). The network engine consumer must acquire all seven
+  lines exclusively; it cannot run concurrently with a separate SSP DMA
+  user. The flash controller has a separate reset. SDRAM is excluded.
+  Reset specifiers are defined in dt-bindings/reset/cortina,cs7542-reset.h.
+  The pin controller uses the same register map through its parent syscon.
+
+properties:
+  compatible:
+    items:
+      - const: cortina,cs7542-syscon
+      - const: syscon
+      - const: simple-mfd
+
+  reg:
+    maxItems: 1
+
+  "#reset-cells":
+    const: 1
+
+  clock-controller:
+    type: object
+    $ref: /schemas/clock/cortina,cs7542-clock.yaml#
+
+  pinctrl:
+    type: object
+    $ref: /schemas/pinctrl/cortina,cs7542-pinctrl.yaml#
+
+required:
+  - compatible
+  - reg
+  - clock-controller
+  - "#reset-cells"
+  - pinctrl
+
+additionalProperties: false
+
+examples:
+  - |
+    syscon@f0000000 {
+        compatible = "cortina,cs7542-syscon", "syscon", "simple-mfd";
+        reg = <0xf0000000 0x100>;
+        #reset-cells = <1>;
+
+        clock-controller {
+            compatible = "cortina,cs7542-clock";
+            #clock-cells = <1>;
+        };
+
+        pinctrl {
+            compatible = "cortina,cs7542-pinctrl";
+
+            reset-pins {
+                function = "gpio";
+                pins = "gpio37";
+            };
+
+            aux-uarts-pins {
+                function = "uart";
+                pins = "gpio72", "gpio73", "gpio74", "gpio75",
+                       "gpio76", "gpio77";
+            };
+        };
+    };
diff --git a/include/dt-bindings/clock/cortina,cs7542-clock.h b/include/dt-bindings/clock/cortina,cs7542-clock.h
new file mode 100644
index 000000000000..34d54423892b
--- /dev/null
+++ b/include/dt-bindings/clock/cortina,cs7542-clock.h
@@ -0,0 +1,9 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+#ifndef _DT_BINDINGS_CLOCK_CORTINA_CS7542_H
+#define _DT_BINDINGS_CLOCK_CORTINA_CS7542_H
+
+#define CS7542_CLK_APB	0
+#define CS7542_CLK_CPU	1
+#define CS7542_CLK_AXI	2
+
+#endif
diff --git a/include/dt-bindings/reset/cortina,cs7542-reset.h b/include/dt-bindings/reset/cortina,cs7542-reset.h
new file mode 100644
index 000000000000..e27cea906c33
--- /dev/null
+++ b/include/dt-bindings/reset/cortina,cs7542-reset.h
@@ -0,0 +1,18 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+#ifndef _DT_BINDINGS_RESET_CORTINA_CS7542_H
+#define _DT_BINDINGS_RESET_CORTINA_CS7542_H
+
+#define CS7542_RESET_PCIE0	0
+#define CS7542_RESET_PCIE1	1
+#define CS7542_RESET_PCIE2	2
+
+#define CS7542_RESET_NI		3
+#define CS7542_RESET_FE		4
+#define CS7542_RESET_TM		5
+#define CS7542_RESET_SCH		6
+#define CS7542_RESET_QM		7
+#define CS7542_RESET_DMA		8
+#define CS7542_RESET_NI_XRAM	9
+#define CS7542_RESET_FLASH	10
+
+#endif

-- 
2.53.0

