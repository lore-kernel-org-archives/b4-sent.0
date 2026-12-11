From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Fri, 11 Dec 2026 17:35:10 +0300
Subject: [PATCH net-next v9 1/3] dt-bindings: net: Add Cortina CS7542 MDIO
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-cs7542-mdio-v9-1-a51569316896@gmail.com>
References: <20261211-b4-cs7542-mdio-v9-0-a51569316896@gmail.com>
In-Reply-To: <20261211-b4-cs7542-mdio-v9-0-a51569316896@gmail.com>
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andrew Lunn <andrew@lunn.ch>, 
 Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, Andrew Lunn <andrew+netdev@lunn.ch>
Cc: Willem de Bruijn <willemb@google.com>, netdev@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796999710; l=2311;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=zHetpve/L3aXcU+S1WzdX9EsZ0rPdbi4XPI54WZOpnU=;
 b=0c50KSILhewqF2bdczQRYcpiNjouzqY6LS7Pp4msl31AQNPAemTDsDhh5LlpEI2BnSj8h52of
 ollc1IsuYGMCfKoMLHxjYe4LCAdACAvz43QkqOe5GJAx3W/l9Eaom7x
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the CS7542 MDIO controller and the APB input to its
16-bit MDC divider. Document how the optional common clock-frequency
property interacts with the divider left by firmware. The controller
has no preamble suppression setting.

Link: https://lore.kernel.org/all/96af4cef-4028-4681-b7d1-f7874af9c272@lunn.ch/

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 .../bindings/net/cortina,cs7542-mdio.yaml          | 60 ++++++++++++++++++++++
 1 file changed, 60 insertions(+)

diff --git a/Documentation/devicetree/bindings/net/cortina,cs7542-mdio.yaml b/Documentation/devicetree/bindings/net/cortina,cs7542-mdio.yaml
new file mode 100644
index 000000000000..bdf894170256
--- /dev/null
+++ b/Documentation/devicetree/bindings/net/cortina,cs7542-mdio.yaml
@@ -0,0 +1,60 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/net/cortina,cs7542-mdio.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Cortina Systems CS7542 MDIO controller
+
+maintainers:
+  - Fil Dunsky <filipp.dunsky@gmail.com>
+
+description:
+  Clause 22 MDIO controller with a programmable 16-bit MDC prescaler.
+  The MDIO register interface does not provide a preamble suppression setting.
+
+allOf:
+  - $ref: mdio.yaml#
+
+properties:
+  compatible:
+    const: cortina,cs7542-mdio
+
+  reg:
+    maxItems: 1
+
+  clocks:
+    maxItems: 1
+    description: APB input clock
+
+  clock-frequency:
+    description:
+      Desired nonzero MDIO bus clock frequency in Hz. The lowest achievable
+      frequency depends on the APB clock and the 16-bit MDC divider. If
+      omitted, a nonzero divider configured by firmware is retained. If the
+      divider is zero, the default is the fastest rate at or below 2.5 MHz.
+
+  suppress-preamble: false
+
+required:
+  - compatible
+  - reg
+  - clocks
+  - "#address-cells"
+  - "#size-cells"
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    mdio@f00700a0 {
+        compatible = "cortina,cs7542-mdio";
+        reg = <0xf00700a0 0x14>;
+        clocks = <&apb_clk>;
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        ethernet-phy@0 {
+            reg = <0>;
+        };
+    };

-- 
2.53.0

