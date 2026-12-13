From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:09 +0530
Subject: [PATCH 1/4] dt-bindings: memory: mediatek: smi: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-iommu-v1-1-707362ad3b10@yahoo.com>
References: <20261213-aries-iommu-v1-0-707362ad3b10@yahoo.com>
In-Reply-To: <20261213-aries-iommu-v1-0-707362ad3b10@yahoo.com>
To: Yong Wu <yong.wu@mediatek.com>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Rob Herring <robh@kernel.org>, Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 "Joerg Roedel (AMD)" <joro@8bytes.org>, Will Deacon <will@kernel.org>, 
 Robin Murphy <robin.murphy@arm.com>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>
Cc: linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 iommu@lists.linux.dev, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150849; l=4302;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=nEGpPyWDNZFfhyPqCgzXm7UwTk3aFh1Sp1Xvra3/g+4=;
 b=XXhuWeiyv9BhsPTR1EhpPyp7d6f7tzApTAE/+lcM0zI7InLXhaH73e8wW+N4mZR0cOME4V1pk
 HqBA/YA1V/TDqLHanQAVqjfTmD9IdTanUTU7ATPFaXfp4pcmUsJmczq
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the SMI local arbiters (LARBs) and common blocks of the MT6983
(Dimensity 9000).

The MT6983 has a main SMI common, the display and MDP ones, which select
the IOMMU each LARB uses, and sub-commons like the MT8195 ones but
without their clocks. The SMI commons are in always-on power domains,
so they don't need one.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../memory-controllers/mediatek,smi-common.yaml    | 39 +++++++++++++++++++---
 .../memory-controllers/mediatek,smi-larb.yaml      |  1 +
 2 files changed, 36 insertions(+), 4 deletions(-)

diff --git a/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-common.yaml b/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-common.yaml
index a2544f5685fa..8d4b6fbb4d91 100644
--- a/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-common.yaml
+++ b/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-common.yaml
@@ -51,6 +51,10 @@ properties:
           - mediatek,mt6795-smi-common
           - mediatek,mt6797-smi-common
           - mediatek,mt6893-smi-common
+          - mediatek,mt6983-smi-common
+          - mediatek,mt6983-smi-common-disp
+          - mediatek,mt6983-smi-common-mdp
+          - mediatek,mt6983-smi-sub-common
           - mediatek,mt8167-smi-common
           - mediatek,mt8173-smi-common
           - mediatek,mt8183-smi-common
@@ -101,11 +105,23 @@ properties:
 required:
   - compatible
   - reg
-  - power-domains
   - clocks
   - clock-names
 
 allOf:
+  - if:
+      not:
+        properties:
+          compatible:
+            contains:
+              enum:
+                - mediatek,mt6983-smi-common
+                - mediatek,mt6983-smi-common-disp
+                - mediatek,mt6983-smi-common-mdp
+    then:
+      required:
+        - power-domains
+
   - if:  # only for gen1 HW
       properties:
         compatible:
@@ -128,12 +144,26 @@ allOf:
         compatible:
           contains:
             enum:
+              - mediatek,mt6983-smi-sub-common
               - mediatek,mt8188-smi-sub-common
               - mediatek,mt8189-smi-sub-common
               - mediatek,mt8195-smi-sub-common
     then:
       required:
         - mediatek,smi
+    else:
+      properties:
+        mediatek,smi: false
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            enum:
+              - mediatek,mt8188-smi-sub-common
+              - mediatek,mt8189-smi-sub-common
+              - mediatek,mt8195-smi-sub-common
+    then:
       properties:
         clocks:
           minItems: 3
@@ -143,15 +173,13 @@ allOf:
             - const: apb
             - const: smi
             - const: gals0
-    else:
-      properties:
-        mediatek,smi: false
 
   - if:  # for gen2 HW that have gals
       properties:
         compatible:
           enum:
             - mediatek,mt6779-smi-common
+            - mediatek,mt6983-smi-sub-common
             - mediatek,mt8183-smi-common
             - mediatek,mt8186-smi-common
             - mediatek,mt8192-smi-common
@@ -178,6 +206,9 @@ allOf:
             - mediatek,mt2712-smi-common
             - mediatek,mt6795-smi-common
             - mediatek,mt6797-smi-common
+            - mediatek,mt6983-smi-common
+            - mediatek,mt6983-smi-common-disp
+            - mediatek,mt6983-smi-common-mdp
             - mediatek,mt8167-smi-common
             - mediatek,mt8173-smi-common
             - mediatek,mt8189-smi-common
diff --git a/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-larb.yaml b/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-larb.yaml
index fbccb1bea277..eb8b2d81e99d 100644
--- a/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-larb.yaml
+++ b/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-larb.yaml
@@ -22,6 +22,7 @@ properties:
           - mediatek,mt6779-smi-larb
           - mediatek,mt6795-smi-larb
           - mediatek,mt6893-smi-larb
+          - mediatek,mt6983-smi-larb
           - mediatek,mt8167-smi-larb
           - mediatek,mt8173-smi-larb
           - mediatek,mt8183-smi-larb

-- 
2.56.1

