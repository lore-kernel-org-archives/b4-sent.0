From: Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>
Date: Sat, 26 Dec 2026 08:24:36 +0000
Subject: [PATCH v5 1/2] dt-bindings: bus: Add Altera AXI Timeout Bridge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-feature-timeout-ip-v5-1-8bdfccb30891@bruker.com>
References: <20261226-feature-timeout-ip-v5-0-8bdfccb30891@bruker.com>
In-Reply-To: <20261226-feature-timeout-ip-v5-0-8bdfccb30891@bruker.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Vyacheslav Yurkov <uvv.mail@gmail.com>, 
 Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798273485; l=3192;
 i=V.Yurkov.EXT@bruker.com; s=20260318; h=from:subject:message-id;
 bh=UaIx1d4/stKTengCCtwm1rLn7uKbEsyuTK9G5y1tM2s=;
 b=jxtYTGOs0mbGi1NhJAoSnWCGGh4eW6RD60amxTMbYDl4/xHvLAfd/cYYlqNcNjsQZ+2ySPRwR
 2Nw7Svj4AJOBRTssWMCuuaHJsl9G2KOZlrZNFvJFTFukuKpZY9CYv7p
X-Developer-Key: i=V.Yurkov.EXT@bruker.com; a=ed25519;
 pk=snJmgYVOKlp7aQtK9tWnEI7QTYxpPpJJvxdVsnxA7Fk=
X-Endpoint-Received: by B4 Relay for V.Yurkov.EXT@bruker.com/20260318 with auth_id=686
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Devicetree bindings for the Altera AXI Timeout Bridge IP core,
which monitors AXI transactions between a host and FPGA fabric
peripherals, terminating timed-out requests and reporting the faulting
address via interrupt and status registers.

While the IP was originally introduced in Quartus 14.1, its behavior
changed in version 22.2. Because the hardware registers do not expose
an IP version or revision ID, the compatible string is explicitly
versioned for the 22.2 IP.

Signed-off-by: Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>
---
 .../bindings/bus/altr,axi-timeout-bridge-22.2.yaml | 86 ++++++++++++++++++++++
 1 file changed, 86 insertions(+)

diff --git a/Documentation/devicetree/bindings/bus/altr,axi-timeout-bridge-22.2.yaml b/Documentation/devicetree/bindings/bus/altr,axi-timeout-bridge-22.2.yaml
new file mode 100644
index 000000000000..b9dccaf28bac
--- /dev/null
+++ b/Documentation/devicetree/bindings/bus/altr,axi-timeout-bridge-22.2.yaml
@@ -0,0 +1,86 @@
+# SPDX-License-Identifier: GPL-2.0-only OR BSD-2-Clause
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/bus/altr,axi-timeout-bridge-22.2.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Altera AXI Timeout Bridge
+
+maintainers:
+  - Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>
+
+description: |
+  The Altera AXI Timeout Bridge is an FPGA soft IP placed between an AXI
+  host, such as the HPS-to-FPGA bridge, and the downstream peripherals
+  implemented in the FPGA fabric. It forwards transactions unchanged and
+  monitors each one for completion.
+
+  If a downstream peripheral does not respond within a configured number
+  of clock cycles, the bridge terminates the outstanding transaction with
+  an error response so that the host does not hang,
+  and raises an interrupt.
+
+properties:
+  compatible:
+    const: altr,axi-timeout-bridge-22.2
+
+  reg:
+    maxItems: 1
+
+  interrupts:
+    maxItems: 1
+
+  ranges:
+    maxItems: 1
+
+  "#address-cells":
+    const: 1
+
+  "#size-cells":
+    const: 1
+
+patternProperties:
+  "@[0-9a-f]+$":
+    type: object
+    description: |
+      Device connected to the timeout bridge.
+
+    required:
+      - compatible
+      - reg
+
+    additionalProperties: true
+
+required:
+  - compatible
+  - reg
+  - interrupts
+  - ranges
+  - "#address-cells"
+  - "#size-cells"
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+    #include <dt-bindings/interrupt-controller/irq.h>
+
+    bus@10000 {
+        compatible = "altr,axi-timeout-bridge-22.2";
+        #address-cells = <1>;
+        #size-cells = <1>;
+        reg = <0x10000 0x10>;
+        interrupts = <0 12 IRQ_TYPE_LEVEL_HIGH>;
+        ranges = <0x0 0x10010 0x1000>;
+
+        gpio@100 {
+            compatible = "altr,pio-1.0";
+            reg = <0x100 0x10>;
+            interrupts = <GIC_SPI 13 IRQ_TYPE_EDGE_RISING>;
+            interrupt-controller;
+            #interrupt-cells = <2>;
+            gpio-controller;
+            #gpio-cells = <2>;
+        };
+    };

-- 
2.34.1

