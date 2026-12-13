From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:19 +0530
Subject: [PATCH 1/3] dt-bindings: input: mediatek,pmic-keys: Add MT6363
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-keys-v1-1-1ba26a95e838@yahoo.com>
References: <20261213-aries-keys-v1-0-1ba26a95e838@yahoo.com>
In-Reply-To: <20261213-aries-keys-v1-0-1ba26a95e838@yahoo.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Chen Zhong <chen.zhong@mediatek.com>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150858; l=1918;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=oAI3qEmNjzsToh0eJoX0nyjUn6vg7VpoiVRy0gLmfEo=;
 b=XcP371LRhu1U1v3eLYDmrSFrBl344v8jAPWw0hXT14P3RYIhmAc3HCn4RMkfSB0ixnBStMDQN
 uoXWtfd6Zm3A8ar6XvkMbQC/w5r1CzynnviihEi7qy8UWoU1Q0kO4KT
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the keys of the MT6363 SPMI PMIC. Their press and release interrupts
come from the interrupt controller of the PMIC and, unlike on the MT6397
family, are described in the keys node.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/input/mediatek,pmic-keys.yaml         | 28 ++++++++++++++++++++++
 1 file changed, 28 insertions(+)

diff --git a/Documentation/devicetree/bindings/input/mediatek,pmic-keys.yaml b/Documentation/devicetree/bindings/input/mediatek,pmic-keys.yaml
index 140a862ecfbe..920f6510fb2a 100644
--- a/Documentation/devicetree/bindings/input/mediatek,pmic-keys.yaml
+++ b/Documentation/devicetree/bindings/input/mediatek,pmic-keys.yaml
@@ -11,6 +11,21 @@ maintainers:
 
 allOf:
   - $ref: input.yaml#
+  - if:
+      properties:
+        compatible:
+          const: mediatek,mt6363-keys
+    then:
+      description:
+        The interrupts of the MT6363 keys come from the interrupt controller
+        of the SPMI PMIC, and are given in the keys node.
+      required:
+        - interrupts
+        - interrupt-names
+    else:
+      properties:
+        interrupts: false
+        interrupt-names: false
 
 description: |
   There are two key functions provided by MT6397, MT6323 and other MediaTek
@@ -31,12 +46,25 @@ properties:
           - mediatek,mt6357-keys
           - mediatek,mt6358-keys
           - mediatek,mt6359-keys
+          - mediatek,mt6363-keys
           - mediatek,mt6397-keys
       - items:
           - enum:
               - mediatek,mt6365-keys
           - const: mediatek,mt6359-keys
 
+  interrupts:
+    minItems: 2
+    maxItems: 4
+
+  interrupt-names:
+    minItems: 2
+    items:
+      - const: powerkey
+      - const: powerkey_r
+      - const: homekey
+      - const: homekey_r
+
   power-off-time-sec: true
 
   mediatek,long-press-mode:

-- 
2.56.1

