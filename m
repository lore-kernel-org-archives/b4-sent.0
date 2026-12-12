From: Shashwath <shashwath.manjunath@gmail.com>
Date: Fri, 11 Dec 2026 22:53:26 -0800
Subject: [PATCH 2/5] dt-bindings: interrupt-controller: Add Apple AIC1
 binding and Makefile
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-n94ap-dts-v1-2-01c7eb3459b1@gmail.com>
References: <20261211-b4-n94ap-dts-v1-0-01c7eb3459b1@gmail.com>
In-Reply-To: <20261211-b4-n94ap-dts-v1-0-01c7eb3459b1@gmail.com>
To: krzk+dt@kernel.org, conor+dt@kernel.org, robh@kernel.org
Cc: Shashwath <shashwath.manjunath@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797058453; l=2628;
 i=shashwath.manjunath@gmail.com; s=20261212; h=from:subject:message-id;
 bh=4c+Vt81AGpSgDmnWJ7nUBFKgAOoMD2AkVvVcsu3ZEyM=;
 b=XjiuA7+KTH2i1ZF6p5AMa0tIw039VM/ONp+BqM5Ogfl+vjPEU+eINgC1fiEENd92ejlVyTH4N
 At1TPPYS5dtAOjDkGnXmC7JKvNhkMrmeFKOd8oOhCeksRaLSikwWAcU
X-Developer-Key: i=shashwath.manjunath@gmail.com; a=ed25519;
 pk=OqQm/YEIYLuONoRtwHHf3VSE6Jg4wn21ww0OWzg6Wgg=
X-Endpoint-Received: by B4 Relay for shashwath.manjunath@gmail.com/20261212 with auth_id=1852
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: Shashwath <shashwath.manjunath@gmail.com>
---
 .../bindings/interrupt-controller/apple,aic1.yaml  | 67 ++++++++++++++++++++++
 arch/arm/boot/dts/apple/Makefile                   |  1 +
 2 files changed, 68 insertions(+)

diff --git a/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml b/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml
new file mode 100644
index 000000000..12bd136f9
--- /dev/null
+++ b/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml
@@ -0,0 +1,67 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/interrupt-controller/apple,aic1.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple Interrupt Controller revision 1 (aic,1)
+
+description: |
+  The first-generation Apple Interrupt Controller used on 32-bit S5L SoCs
+  (Apple A4 through A6X).  Found at 0x3f200000 on S5L894x (iPad mini 1 /
+  P105AP).
+
+  On aic,1 (P105 lab): per-CPU EVENT is at offset 0x5004 + (cpu << 7);
+  the shared 0x2004 view stays idle.  EVENT words are type<<16|num with
+  HW type=1.  Do not clock-gate PMGR id 0x4D while AIC must remain live.
+
+maintainers:
+  - Apple S5L Linux port <noreply@localhost>
+
+properties:
+  compatible:
+    oneOf:
+      - const: aic,1
+      - items:
+          - const: apple,aic1
+          - const: aic,1
+
+  reg:
+    maxItems: 1
+
+  interrupt-controller: true
+
+  "#interrupt-cells":
+    const: 1
+    description: Single cell is the hardware IRQ index.
+
+  apple,main-cpus:
+    $ref: /schemas/types.yaml#/definitions/uint32
+    description: Number of CPU targets wired to the controller.
+
+  use-ldrex:
+    type: boolean
+    description: Present in Apple ADT; driver may use LDREX/STREX for masks.
+
+required:
+  - compatible
+  - reg
+  - interrupt-controller
+  - "#interrupt-cells"
+
+additionalProperties: false
+
+examples:
+  - |
+    soc {
+        #address-cells = <1>;
+        #size-cells = <1>;
+
+        aic: interrupt-controller@f200000 {
+            compatible = "aic,1";
+            reg = <0xf200000 0x10000>;
+            interrupt-controller;
+            #interrupt-cells = <1>;
+            apple,main-cpus = <2>;
+        };
+    };
diff --git a/arch/arm/boot/dts/apple/Makefile b/arch/arm/boot/dts/apple/Makefile
new file mode 100644
index 000000000..39958e03c
--- /dev/null
+++ b/arch/arm/boot/dts/apple/Makefile
@@ -0,0 +1 @@
+dtb-$(CONFIG_ARCH_APPLE_S5L) += s5l8940x-iphone4s.dtb

-- 
Git-157)

