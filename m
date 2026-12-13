From: Ben Grisdale <bengris32@protonmail.ch>
Date: Sun, 13 Dec 2026 15:26:10 +0000
Subject: [PATCH 2/5] dt-bindings: mfd: mediatek,mt8195-scpsys: Add
 mediatek,mt6797-scpsys
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mt6797-power-domains-v1-2-2bb5854f6ed2@protonmail.ch>
References: <20261213-mt6797-power-domains-v1-0-2bb5854f6ed2@protonmail.ch>
In-Reply-To: <20261213-mt6797-power-domains-v1-0-2bb5854f6ed2@protonmail.ch>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Lee Jones <lee@kernel.org>, Ulf Hansson <ulfh@kernel.org>
Cc: Matthias Brugger <mbrugger@suse.com>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, mfd@lists.linux.dev, 
 linux-pm@vger.kernel.org, Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797175583; l=2458;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=wHNICnoRRUKjSpe5dhFgFGsny5bqP+Ji1wh0xU1z1zk=;
 b=SYrnZGMXOL1vzRZnlW03o01NHnqSZj6JZGcAN6wCt2TtGqfg0l3jPcwTXTtx/fTVu/sNlF66F
 a3l3t5t2R93BkbnCjCQXWQf8kE21bOq/ni1Dx5rIs7eGsFD/nOI3aoH
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Move MT6797 SCPSYS to the new power domain controller binding, where
it is a syscon with the power controller as a child node. Add its
compatible there and drop it from the mediatek,mt2701-scpsys binding,
so that it is only described by one schema.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
 .../devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml |  1 +
 .../bindings/power/mediatek,mt2701-scpsys.yaml          | 17 -----------------
 2 files changed, 1 insertion(+), 17 deletions(-)

diff --git a/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml b/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml
index 9f073d0c28ef..8febeafe7d6f 100644
--- a/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml
+++ b/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml
@@ -20,6 +20,7 @@ properties:
     items:
       - enum:
           - mediatek,mt6795-scpsys
+          - mediatek,mt6797-scpsys
           - mediatek,mt6893-scpsys
           - mediatek,mt8167-scpsys
           - mediatek,mt8173-scpsys
diff --git a/Documentation/devicetree/bindings/power/mediatek,mt2701-scpsys.yaml b/Documentation/devicetree/bindings/power/mediatek,mt2701-scpsys.yaml
index 75c84abc865f..1d9ffc92b554 100644
--- a/Documentation/devicetree/bindings/power/mediatek,mt2701-scpsys.yaml
+++ b/Documentation/devicetree/bindings/power/mediatek,mt2701-scpsys.yaml
@@ -20,7 +20,6 @@ description: >
   It provides the power domains defined in:
     - include/dt-bindings/power/mt2701-power.h
     - include/dt-bindings/power/mt2712-power.h
-    - include/dt-bindings/power/mt6797-power.h
     - include/dt-bindings/power/mt7622-power.h
     - include/dt-bindings/power/mt7623a-power.h
 
@@ -29,7 +28,6 @@ properties:
     oneOf:
       - enum:
           - mediatek,mt7623a-scpsys
-          - mediatek,mt6797-scpsys
       - items:
           - enum:
               - mediatek,mt2701-scpsys
@@ -152,21 +150,6 @@ allOf:
         clock-names:
           items:
             - const: hif_sel
-  - if:
-      properties:
-        compatible:
-          contains:
-            const: mediatek,mt6797-scpsys
-    then:
-      properties:
-        clocks:
-          minItems: 3
-          maxItems: 3
-        clock-names:
-          items:
-            - const: mfg
-            - const: mm
-            - const: vdec
 
 examples:
   - |

-- 
2.56.0

