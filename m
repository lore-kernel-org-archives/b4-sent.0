From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:54 +0530
Subject: [PATCH 1/2] dt-bindings: i2c: i2c-mt65xx: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-i2c-v1-1-2fb1592c46cc@yahoo.com>
References: <20261213-aries-i2c-v1-0-2fb1592c46cc@yahoo.com>
In-Reply-To: <20261213-aries-i2c-v1-0-2fb1592c46cc@yahoo.com>
To: Qii Wang <qii.wang@mediatek.com>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-i2c@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150833; l=1992;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=tj/w2jSE3+OzEdW6/v6ZyYs9AR7SEpAxeJwxzLOw1hA=;
 b=7A3Hrkda5DH9kcvRIVN8sxOo2Kqu5AF4lOjcvIBWCJhT+J+AXDqheELiS+WYBGvkIJX5RHb1/
 vMlZa7Aqt91CSFAra/CsA+BH0JvtAV0iDku6bOj0TtjXy7Kz2jJVobE
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) I2C controllers are compatible with the
MT8188 ones.

The MT6983 also has I2C controllers in its SCP (System Companion
Processor) subsystem, with one channel for the application processor.
That channel has its registers at another offset, no DMA engine and a
16 byte FIFO, so it gets its own compatible, with a single register
range.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 Documentation/devicetree/bindings/i2c/i2c-mt65xx.yaml | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/Documentation/devicetree/bindings/i2c/i2c-mt65xx.yaml b/Documentation/devicetree/bindings/i2c/i2c-mt65xx.yaml
index ecd5783f001b..fd148429b21d 100644
--- a/Documentation/devicetree/bindings/i2c/i2c-mt65xx.yaml
+++ b/Documentation/devicetree/bindings/i2c/i2c-mt65xx.yaml
@@ -12,6 +12,18 @@ description:
 
 allOf:
   - $ref: /schemas/i2c/i2c-controller.yaml#
+  - if:
+      properties:
+        compatible:
+          const: mediatek,mt6983-scp-i2c
+    then:
+      properties:
+        reg:
+          maxItems: 1
+    else:
+      properties:
+        reg:
+          minItems: 2
 
 maintainers:
   - Qii Wang <qii.wang@mediatek.com>
@@ -22,6 +34,7 @@ properties:
       - const: mediatek,mt2712-i2c
       - const: mediatek,mt6577-i2c
       - const: mediatek,mt6589-i2c
+      - const: mediatek,mt6983-scp-i2c
       - const: mediatek,mt7622-i2c
       - const: mediatek,mt7981-i2c
       - const: mediatek,mt7986-i2c
@@ -53,6 +66,7 @@ properties:
       - items:
           - enum:
               - mediatek,mt6878-i2c
+              - mediatek,mt6983-i2c
               - mediatek,mt6991-i2c
               - mediatek,mt8189-i2c
               - mediatek,mt8196-i2c
@@ -64,6 +78,7 @@ properties:
           - const: mediatek,mt8192-i2c
 
   reg:
+    minItems: 1
     items:
       - description: Physical base address
       - description: DMA base address

-- 
2.56.1

