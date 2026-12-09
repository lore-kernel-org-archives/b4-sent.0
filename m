From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Wed, 09 Dec 2026 13:31:18 +0300
Subject: [PATCH v14 2/4] dt-bindings: mtd: Describe the Cortina CS7542
 flash controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-cs7542-nand-v14-2-4f422ea36109@gmail.com>
References: <20261209-b4-cs7542-nand-v14-0-4f422ea36109@gmail.com>
In-Reply-To: <20261209-b4-cs7542-nand-v14-0-4f422ea36109@gmail.com>
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-mtd@lists.infradead.org, Markus Elfring <Markus.Elfring@web.de>, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796812276; l=7518;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=sNyE/e/e8b0eITHnVcHWJdlOd4kZ+W/iZFil3aBaBz4=;
 b=AecJFFxsi/3UJES6c7WHLoGBOBRIlp8yf4tJgbZuAFOVl6m5TjizaxpwMF8LHHkNTDy8EGZfh
 +64mIxHkB0NB+iprFw65a9i5tIebb7mprNuJPn2D7twhkpK5/Qe5se/
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the register bank, banked data aperture, clock, interrupt and
reset under a single flash controller node. Its NAND interface has two
chip selects and can use the receive and transmit sides of SSP DMA
queue 5.

Use the generic memory-controller node name, as the node represents
resources shared by multiple flash interfaces.

Describe parallel NOR chip selects and the serial command interface
under the same controller. The banked aperture and the mode selector
are owned by the shared controller.

Use the common NAND chip properties. The example uses the 256-byte
Hamming layout used on Almond+.

Codex assisted with drafting this binding and its validation cases.

Explicitly reject unavailable NAND chip selects so that the common
controller schema cannot admit them through its generic child pattern.

The child reg selects a native CE line. GPIO chip selection has no
defined role on this interface.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 .../bindings/mtd/cortina,cs7542-flash.yaml         | 221 +++++++++++++++++++++
 1 file changed, 221 insertions(+)

diff --git a/Documentation/devicetree/bindings/mtd/cortina,cs7542-flash.yaml b/Documentation/devicetree/bindings/mtd/cortina,cs7542-flash.yaml
new file mode 100644
index 000000000..b0824d687
--- /dev/null
+++ b/Documentation/devicetree/bindings/mtd/cortina,cs7542-flash.yaml
@@ -0,0 +1,221 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/mtd/cortina,cs7542-flash.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Cortina Systems CS7542 flash controller
+
+maintainers:
+  - Fil Dunsky <filipp.dunsky@gmail.com>
+
+description:
+  The CS7542 flash controller on the AXI peripheral bus has register space,
+  a banked data aperture, an interrupt and a reset shared by the NAND,
+  parallel NOR and serial flash interfaces. The controller registers select
+  the bank exposed in the aperture. The NAND interface has two chip selects
+  and supports 8-bit and 16-bit devices, programmed I/O, hardware Hamming
+  ECC with 256-byte or 512-byte steps, and hardware BCH ECC. The parallel
+  NOR interface selects one of two chip enables and extends the address
+  through a register. The serial flash interface uses its own opcode,
+  address and chip-enable fields. The interfaces share the flash type
+  selector and must serialize operations that use the shared resources.
+
+properties:
+  $nodename:
+    pattern: "^memory-controller@[0-9a-f]+$"
+
+  compatible:
+    const: cortina,cs7542-flash
+
+  reg:
+    items:
+      - description: Flash controller registers
+      - description: Banked flash data aperture
+
+  reg-names:
+    items:
+      - const: regs
+      - const: data
+
+  clocks:
+    maxItems: 1
+    description: AXI bus clock
+
+  interrupts:
+    maxItems: 1
+    description: Flash controller interrupt
+
+  resets:
+    maxItems: 1
+    description: Reset shared by the NAND, parallel NOR and serial flash
+      interfaces in the flash controller
+
+  nand-controller:
+    type: object
+    $ref: /schemas/mtd/nand-controller.yaml#
+
+    properties:
+      cs-gpios: false
+
+      dmas:
+        items:
+          - description: Receive channel of SSP DMA queue 5
+          - description: Transmit channel of SSP DMA queue 5
+
+      dma-names:
+        items:
+          - const: rx
+          - const: tx
+
+    dependencies:
+      dmas: [dma-names]
+      dma-names: [dmas]
+
+    patternProperties:
+      "^nand@[2-9a-f]$": false
+      "^nand@[01]$":
+        type: object
+        $ref: /schemas/mtd/raw-nand-chip.yaml#
+        properties:
+          reg:
+            minimum: 0
+            maximum: 1
+        unevaluatedProperties: false
+
+    unevaluatedProperties: false
+
+  nor-controller:
+    type: object
+    description: Parallel NOR interface on the banked flash aperture.
+    properties:
+      '#address-cells':
+        const: 2
+        description: Chip select followed by byte offset within that chip.
+      '#size-cells':
+        const: 1
+    patternProperties:
+      '^flash@[01],0$':
+        type: object
+        $ref: /schemas/mtd/mtd-physmap.yaml#
+        properties:
+          compatible:
+            contains:
+              enum: [cfi-flash, jedec-flash]
+          reg:
+            items:
+              - items:
+                  - enum: [0, 1]
+                  - const: 0
+                  - minimum: 1
+          bank-width:
+            enum: [1, 2]
+        required:
+          - bank-width
+    required:
+      - '#address-cells'
+      - '#size-cells'
+    additionalProperties: false
+
+  spi:
+    type: object
+    description: Dedicated serial flash command and data interface.
+    $ref: /schemas/spi/spi-controller.yaml#
+    properties:
+      '#address-cells':
+        const: 1
+      '#size-cells':
+        const: 0
+    patternProperties:
+      '^flash@[01]$':
+        type: object
+        $ref: /schemas/mtd/jedec,spi-nor.yaml#
+        properties:
+          reg:
+            maximum: 1
+    required:
+      - '#address-cells'
+      - '#size-cells'
+    additionalProperties: false
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - clocks
+  - interrupts
+
+anyOf:
+  - required: [nand-controller]
+  - required: [nor-controller]
+  - required: [spi]
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+
+    memory-controller@f0050000 {
+        compatible = "cortina,cs7542-flash";
+        reg = <0xf0050000 0x300>, <0xe0000000 0x08000000>;
+        reg-names = "regs", "data";
+        clocks = <&axi_clk>;
+        interrupts = <GIC_SPI 18 IRQ_TYPE_LEVEL_HIGH>;
+
+        nand-controller {
+            #address-cells = <1>;
+            #size-cells = <0>;
+
+            nand@0 {
+                reg = <0>;
+                nand-ecc-algo = "hamming";
+                nand-ecc-step-size = <256>;
+                nand-ecc-strength = <1>;
+            };
+        };
+    };
+
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+
+    memory-controller@f0050000 {
+        compatible = "cortina,cs7542-flash";
+        reg = <0xf0050000 0x300>, <0xe0000000 0x08000000>;
+        reg-names = "regs", "data";
+        clocks = <&axi_clk>;
+        interrupts = <GIC_SPI 18 IRQ_TYPE_LEVEL_HIGH>;
+
+        nor-controller {
+            #address-cells = <2>;
+            #size-cells = <1>;
+
+            flash@0,0 {
+                compatible = "cfi-flash";
+                reg = <0 0 0x01000000>;
+                bank-width = <2>;
+            };
+        };
+    };
+
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+
+    memory-controller@f0050000 {
+        compatible = "cortina,cs7542-flash";
+        reg = <0xf0050000 0x300>, <0xe0000000 0x08000000>;
+        reg-names = "regs", "data";
+        clocks = <&axi_clk>;
+        interrupts = <GIC_SPI 18 IRQ_TYPE_LEVEL_HIGH>;
+
+        spi {
+            #address-cells = <1>;
+            #size-cells = <0>;
+
+            flash@0 {
+                compatible = "jedec,spi-nor";
+                reg = <0>;
+                spi-max-frequency = <10000000>;
+            };
+        };
+    };

-- 
2.53.0

