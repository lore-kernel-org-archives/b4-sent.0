From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sun, 13 Dec 2026 23:44:53 +0000
Subject: [PATCH RFC net-next v5 4/8] dt-bindings: net: dsa:
 mediatek,mt7530: add the MT7620 switch
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mt7620-dsa-rfc-draft-20261208-v5-4-04f79bebed10@gmail.com>
References: <20261213-mt7620-dsa-rfc-draft-20261208-v5-0-04f79bebed10@gmail.com>
In-Reply-To: <20261213-mt7620-dsa-rfc-draft-20261208-v5-0-04f79bebed10@gmail.com>
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Daniel Golle <daniel@makrotopia.org>, Qingfang Deng <dqfext@gmail.com>, 
 SkyLake Huang <SkyLake.Huang@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Vladimir Oltean <olteanv@gmail.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, 
 "Chester A. Unal" <chester.a.unal@arinc9.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 =?utf-8?q?Ar=C4=B1n=C3=A7_=C3=9CNAL?= <arinc.unal@arinc9.com>, 
 Landen Chao <Landen.Chao@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 devicetree@vger.kernel.org, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797205491; l=3813;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=aOc2tC+GTSFIiQtFIne6Zz5TK6QUrYQsQJ/uPHBzdhI=;
 b=Xv7zmlrBagXcpwRzH78ur4DmLtgrrU5KdvuFkDkvprq2urEEBlgCxT8TsQel4Q6wHCFybeEFw
 sYuNfRgzWovBowwN53FuV+GTP54mrwc8RbHJXLFtNMBERkdW+5weY4M
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the switch integrated in MT7620A/N: memory mapped, five 10/100
PHYs on an internal MDIO bus, a link interrupt, separate switch and PHY
resets, and a system controller phandle for the pin and PHY mode
registers. The other compatibles keep their single "mcm" reset.
Reject GPIO resets and GPIO or interrupt provider cells on the
integrated switch.

OpenAI Codex (GPT-6) assisted with the implementation, tests and
changelog in response to Sashiko review.

Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 .../bindings/net/dsa/mediatek,mt7530.yaml          | 58 ++++++++++++++++++++--
 1 file changed, 53 insertions(+), 5 deletions(-)

diff --git a/Documentation/devicetree/bindings/net/dsa/mediatek,mt7530.yaml b/Documentation/devicetree/bindings/net/dsa/mediatek,mt7530.yaml
index 80cda7ec5cb6..43f2c9aa8376 100644
--- a/Documentation/devicetree/bindings/net/dsa/mediatek,mt7530.yaml
+++ b/Documentation/devicetree/bindings/net/dsa/mediatek,mt7530.yaml
@@ -27,7 +27,8 @@ description: |
 
   The MT7530 in MT7620AN, MT7620DA, MT7620DAN and MT7620NN SoCs has 10/100 PHYs
   and the switch registers are directly mapped into SoC's memory map rather than
-  using MDIO. The DSA driver currently doesn't support MT7620 variants.
+  using MDIO. They use DMA descriptor metadata for CPU port tagging and have
+  sixteen VLAN table slots, one reserved for VLAN-unaware bridging.
 
   There is only the standalone version of MT7531.
 
@@ -76,6 +77,9 @@ description: |
 properties:
   compatible:
     oneOf:
+      - description: Integrated MT7620 switch with five 10/100 PHYs
+        const: mediatek,mt7620-switch
+
       - description:
           Standalone MT7530 and multi-chip module MT7530 in MT7623AI SoC
         const: mediatek,mt7530
@@ -156,6 +160,12 @@ properties:
       Used for MT7621AT, MT7621DAT, MT7621ST and MT7623AI SoCs which the MT7530
       switch is a part of the multi-chip module.
 
+  mediatek,sysc:
+    $ref: /schemas/types.yaml#/definitions/phandle
+    description:
+      MT7620 system controller containing the integrated PHY and Ethernet
+      pin configuration registers.
+
   reset-gpios:
     description: |
       GPIO to reset the switch. Use this if mediatek,mcm is not used.
@@ -165,13 +175,17 @@ properties:
     maxItems: 1
 
   reset-names:
-    const: mcm
+    oneOf:
+      - const: mcm
+      - items:
+          - const: esw
+          - const: ephy
 
   resets:
     description:
-      Phandle pointing to the system reset controller with line index for the
-      ethsys.
-    maxItems: 1
+      Reset lines for the switch and its integrated PHYs.
+    minItems: 1
+    maxItems: 2
 
 patternProperties:
   "^(ethernet-)?ports$":
@@ -273,6 +287,40 @@ $defs:
 
 allOf:
   - $ref: dsa.yaml#/$defs/ethernet-ports
+  - if:
+      properties:
+        compatible:
+          const: mediatek,mt7620-switch
+    then:
+      $ref: "#/$defs/builtin-dsa-port"
+      properties:
+        resets:
+          items:
+            - description: Integrated Ethernet switch reset
+            - description: Embedded Ethernet PHY reset
+        reset-names:
+          items:
+            - const: esw
+            - const: ephy
+        "#gpio-cells": false
+        gpio-controller: false
+        "#interrupt-cells": false
+        interrupt-controller: false
+        reset-gpios: false
+        mediatek,mcm: false
+      required:
+        - interrupts
+        - resets
+        - reset-names
+        - mediatek,sysc
+        - mdio
+    else:
+      properties:
+        mediatek,sysc: false
+        resets:
+          maxItems: 1
+        reset-names:
+          const: mcm
   - if:
       required:
         - mediatek,mcm

-- 
2.53.0

