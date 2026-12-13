From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sun, 13 Dec 2026 20:52:00 +0300
Subject: [PATCH net-next v16 1/3] dt-bindings: net: Add Cortina CS7542
 network engine
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-cs7542-ethernet-v16-1-0cf059deb94b@gmail.com>
References: <20261213-b4-cs7542-ethernet-v16-0-0cf059deb94b@gmail.com>
In-Reply-To: <20261213-b4-cs7542-ethernet-v16-0-0cf059deb94b@gmail.com>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Linus Walleij <linusw@kernel.org>
Cc: Philipp Zabel <p.zabel@pengutronix.de>, 
 Hans Ulli Kroll <ulli.kroll@googlemail.com>, 
 Russell King <linux@armlinux.org.uk>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, Willem de Bruijn <willemb@google.com>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797184319; l=7708;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=+7haRLA21pwk+4BiDJ3uT3KufYUiM8ZNPGet3odDfKQ=;
 b=65nITJQs13kiT5gPOCj4bIL6mfnEXido8EFABXTaKgEbT/krmneu2OAeKYIs1q5cCg6Dg6ib9
 EIZKsmilnOPBPd0VhAyf0ZC7hY8GwXEk79UHEZRu9/nWsrnlXPirVj4
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the register windows, interrupts, resets, GMACs and reserved
queue-manager memory. LSO and SSP share the DMA register window and
reset line. The global syscon contains the interrupt mask for the
network engine.

Describe all nine CPU receive queues, the network engine
and DMA aggregate interrupts and the three wake interrupts. Also
accept the existing three-interrupt layout used on Almond+.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
The reset IDs in the example are defined by the Cortina CS7542
global-controls series v7.
Link: https://patch.msgid.link/20261208-cs7542-syscon-v7-0-94bc3b586968@gmail.com
---
 .../bindings/net/cortina,cs7542-ethernet.yaml      | 212 +++++++++++++++++++++
 1 file changed, 212 insertions(+)

diff --git a/Documentation/devicetree/bindings/net/cortina,cs7542-ethernet.yaml b/Documentation/devicetree/bindings/net/cortina,cs7542-ethernet.yaml
new file mode 100644
index 000000000000..d7f78cfeb84c
--- /dev/null
+++ b/Documentation/devicetree/bindings/net/cortina,cs7542-ethernet.yaml
@@ -0,0 +1,212 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/net/cortina,cs7542-ethernet.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Cortina Systems CS7542 network engine
+
+maintainers:
+  - Fil Dunsky <filipp.dunsky@gmail.com>
+
+description: |
+  The CS7542 network engine contains three GMACs, the network interface (NI),
+  forwarding engine (FE), queue manager (QM), traffic manager (TM), scheduler,
+  CPU XRAM interface and packet DMA. The DMA-LSO and DMA-SSP functions
+  share a register block and reset line.
+
+  The three GMAC station addresses share their first five bytes in NI
+  registers; only the last byte is independent for each port.
+
+properties:
+  compatible:
+    const: cortina,cs7542-ethernet
+
+  reg:
+    items:
+      - description: NI registers
+      - description: Complete DMA-LSO and DMA-SSP registers
+      - description: FE registers and indirect table interfaces
+      - description: QM registers
+      - description: TM registers
+      - description: Scheduler registers
+      - description: CPU XRAM
+
+  reg-names:
+    items:
+      - const: ni
+      - const: dma
+      - const: fe
+      - const: qm
+      - const: tm
+      - const: sch
+      - const: xram
+
+  interrupts:
+    minItems: 3
+    items:
+      - description: GMAC0 CPU receive queue interrupt
+      - description: GMAC1 CPU receive queue interrupt
+      - description: GMAC2 CPU receive queue interrupt
+      - description: CPU receive queue 3 interrupt
+      - description: CPU receive queue 4 interrupt
+      - description: CPU receive queue 5 interrupt
+      - description: CPU receive queue 6 interrupt
+      - description: CPU receive queue 7 interrupt
+      - description: CPU receive queue 8 interrupt
+      - description: Network engine aggregate interrupt
+      - description: DMA aggregate interrupt
+      - description: GMAC0 Wake-on-LAN interrupt
+      - description: GMAC1 Wake-on-LAN interrupt
+      - description: GMAC2 Wake-on-LAN interrupt
+
+  interrupt-names:
+    minItems: 3
+    items:
+      - const: eth0
+      - const: eth1
+      - const: eth2
+      - const: xram3
+      - const: xram4
+      - const: xram5
+      - const: xram6
+      - const: xram7
+      - const: xram8
+      - const: global
+      - const: dma
+      - const: wol0
+      - const: wol1
+      - const: wol2
+
+  resets:
+    items:
+      - description: Network interface reset.
+      - description: Forwarding engine reset.
+      - description: Traffic manager reset.
+      - description: Scheduler reset.
+      - description: Queue manager reset.
+      - description: Shared reset for DMA-LSO and DMA-SSP.
+      - description: Network interface XRAM reset.
+
+  reset-names:
+    items:
+      - const: ni
+      - const: fe
+      - const: tm
+      - const: sch
+      - const: qm
+      - const: dma
+      - const: xram
+
+  memory-region:
+    maxItems: 1
+    description: Reserved no-map DDR region used by the packet queue manager.
+
+  "#address-cells":
+    const: 1
+
+  "#size-cells":
+    const: 0
+
+  cortina,global-syscon:
+    $ref: /schemas/types.yaml#/definitions/phandle
+    description: Global syscon for the network interrupt enable register.
+
+patternProperties:
+  "^ethernet-port@[0-2]$":
+    type: object
+    $ref: ethernet-controller.yaml#
+    unevaluatedProperties: false
+
+    properties:
+      reg:
+        maximum: 2
+
+      phy-mode:
+        enum: [rgmii, rgmii-id, rgmii-rxid, rgmii-txid]
+
+    required:
+      - reg
+      - phy-mode
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - interrupts
+  - interrupt-names
+  - resets
+  - reset-names
+  - memory-region
+  - "#address-cells"
+  - "#size-cells"
+  - cortina,global-syscon
+
+# Earlier descriptions list only the three GMAC receive interrupts.
+oneOf:
+  - properties:
+      interrupts:
+        maxItems: 3
+      interrupt-names:
+        maxItems: 3
+  - properties:
+      interrupts:
+        minItems: 14
+      interrupt-names:
+        minItems: 14
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+    #include <dt-bindings/reset/cortina,cs7542-reset.h>
+
+    ethernet@f0010000 {
+        compatible = "cortina,cs7542-ethernet";
+        reg = <0xf0010000 0x500>, <0xf0090000 0x800>,
+              <0xf0020000 0x4000>, <0xf0030000 0x400>,
+              <0xf0040000 0x800>, <0xf0060000 0x100>,
+              <0xf0400000 0x100000>;
+        reg-names = "ni", "dma", "fe", "qm", "tm", "sch", "xram";
+        interrupts = <GIC_SPI 37 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 38 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 39 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 40 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 41 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 42 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 43 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 44 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 45 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 1 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 15 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 12 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 13 IRQ_TYPE_LEVEL_HIGH>,
+                     <GIC_SPI 14 IRQ_TYPE_LEVEL_HIGH>;
+        interrupt-names = "eth0", "eth1", "eth2", "xram3", "xram4",
+                          "xram5", "xram6", "xram7", "xram8", "global",
+                          "dma", "wol0", "wol1", "wol2";
+        resets = <&global CS7542_RESET_NI>,
+                 <&global CS7542_RESET_FE>,
+                 <&global CS7542_RESET_TM>,
+                 <&global CS7542_RESET_SCH>,
+                 <&global CS7542_RESET_QM>,
+                 <&global CS7542_RESET_DMA>,
+                 <&global CS7542_RESET_NI_XRAM>;
+        reset-names = "ni", "fe", "tm", "sch", "qm", "dma", "xram";
+        memory-region = <&qm_reserved>;
+        #address-cells = <1>;
+        #size-cells = <0>;
+        cortina,global-syscon = <&global>;
+
+        ethernet-port@1 {
+            reg = <1>;
+            /* The PCB adds no RGMII clock delays. */
+            phy-mode = "rgmii-id";
+
+            fixed-link {
+                speed = <1000>;
+                full-duplex;
+            };
+        };
+    };

-- 
2.53.0

