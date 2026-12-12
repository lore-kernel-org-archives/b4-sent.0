From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sat, 12 Dec 2026 17:58:10 +0300
Subject: [PATCH net-next v10 1/3] dt-bindings: net: Add Cortina CS7542 MDIO
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-cs7542-mdio-v10-1-acff498e6b00@gmail.com>
References: <20261212-b4-cs7542-mdio-v10-0-acff498e6b00@gmail.com>
In-Reply-To: <20261212-b4-cs7542-mdio-v10-0-acff498e6b00@gmail.com>
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andrew Lunn <andrew@lunn.ch>, 
 Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, Andrew Lunn <andrew+netdev@lunn.ch>
Cc: Markus Elfring <Markus.Elfring@web.de>, 
 Willem de Bruijn <willemb@google.com>, netdev@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797087489; l=2245;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=1SKWIQckq+rz/6JzFT7Dk8AibAaWMGspVquEzh1laMo=;
 b=Nfm2C9kHFgeEi+s1GRThlbmAQGbISlyRn94OgTyyFbljbN/j4996bXcLEpn488GDAon+bFEBS
 XLP0GxMDps7D4FS/ehN/M7QcFvLxgfy7MdyoErv/+wY3EYW/MoCHTAK
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the CS7542 MDIO controller and the APB input to its
16-bit MDC divider. Document how the optional common clock-frequency
property interacts with the divider left by firmware. The controller
has no preamble suppression setting.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 .../bindings/net/cortina,cs7542-mdio.yaml          | 61 ++++++++++++++++++++++
 1 file changed, 61 insertions(+)

diff --git a/Documentation/devicetree/bindings/net/cortina,cs7542-mdio.yaml b/Documentation/devicetree/bindings/net/cortina,cs7542-mdio.yaml
new file mode 100644
index 000000000000..f00d3e4943c4
--- /dev/null
+++ b/Documentation/devicetree/bindings/net/cortina,cs7542-mdio.yaml
@@ -0,0 +1,61 @@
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
+    minimum: 1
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

