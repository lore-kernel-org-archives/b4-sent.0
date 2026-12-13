From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:10 +0530
Subject: [PATCH 2/4] dt-bindings: iommu: mediatek: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-iommu-v1-2-707362ad3b10@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150849; l=4187;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=rnoW3faqkuSA7m325vWnrex5u/6PgakdAWjKeMNFUII=;
 b=J4L7zRipcyqjV/zwWjpVXgCSXNr8/lX/qId2mHYdIvzKoZmJoTWas9kNslqcpP7KZtvrLtKl2
 JzfIdziD1MODS6BgsRDp5dh/GqKFhKf/KYqyxb5/rY8Pd2xAAr4tlyb
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) has two second generation multimedia IOMMUs:
one for the display and one for the MDP and video masters.

Some masters, the VCP video processor ports, are connected to the MDP
IOMMU without a LARB: add a mediatek,smi phandle for its SMI common,
whose power domain the IOMMU then keeps on for them.

Add the compatibles and the header with the MT6983 master port IDs.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../devicetree/bindings/iommu/mediatek,iommu.yaml  | 24 +++++++++++++++++++++-
 .../memory/mediatek,mt6983-memory-port.h           | 12 +++++++++++
 2 files changed, 35 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/iommu/mediatek,iommu.yaml b/Documentation/devicetree/bindings/iommu/mediatek,iommu.yaml
index cbda221a4fc5..8f2fbc0520da 100644
--- a/Documentation/devicetree/bindings/iommu/mediatek,iommu.yaml
+++ b/Documentation/devicetree/bindings/iommu/mediatek,iommu.yaml
@@ -75,6 +75,8 @@ properties:
           - mediatek,mt6779-m4u  # generation two
           - mediatek,mt6795-m4u  # generation two
           - mediatek,mt6893-iommu-mm         # generation two
+          - mediatek,mt6983-disp-iommu      # generation two
+          - mediatek,mt6983-mdp-iommu       # generation two
           - mediatek,mt8167-m4u  # generation two
           - mediatek,mt8173-m4u  # generation two
           - mediatek,mt8183-m4u  # generation two
@@ -117,6 +119,10 @@ properties:
     $ref: /schemas/types.yaml#/definitions/phandle
     description: The phandle to the mediatek infracfg syscon
 
+  mediatek,smi:
+    $ref: /schemas/types.yaml#/definitions/phandle
+    description: SMI common for MDP IOMMU masters connected without a larb.
+
   mediatek,larbs:
     $ref: /schemas/types.yaml#/definitions/phandle-array
     minItems: 1
@@ -140,6 +146,7 @@ properties:
       dt-binding/memory/mt6779-larb-port.h for mt6779,
       dt-binding/memory/mt6795-larb-port.h for mt6795,
       dt-binding/memory/mediatek,mt6893-memory-port.h for mt6893,
+      dt-binding/memory/mediatek,mt6983-memory-port.h for mt6983,
       dt-binding/memory/mt8167-larb-port.h for mt8167,
       dt-binding/memory/mt8173-larb-port.h for mt8173,
       dt-binding/memory/mt8183-larb-port.h for mt8183,
@@ -180,6 +187,8 @@ allOf:
               - mediatek,mt2712-m4u
               - mediatek,mt6795-m4u
               - mediatek,mt6893-iommu-mm
+              - mediatek,mt6983-disp-iommu
+              - mediatek,mt6983-mdp-iommu
               - mediatek,mt8173-m4u
               - mediatek,mt8186-iommu-mm
               - mediatek,mt8188-iommu-vdo
@@ -223,12 +232,25 @@ allOf:
       required:
         - mediatek,infracfg
 
-  - if: # The IOMMUs don't have larbs.
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: mediatek,mt6983-mdp-iommu
+    then:
+      required:
+        - mediatek,smi
+    else:
+      properties:
+        mediatek,smi: false
+
+  - if: # The IOMMUs don't have larbs or support direct masters.
       not:
         properties:
           compatible:
             contains:
               enum:
+                - mediatek,mt6983-mdp-iommu
                 - mediatek,mt8188-iommu-infra
                 - mediatek,mt8189-iommu-apu
                 - mediatek,mt8189-iommu-infra
diff --git a/include/dt-bindings/memory/mediatek,mt6983-memory-port.h b/include/dt-bindings/memory/mediatek,mt6983-memory-port.h
new file mode 100644
index 000000000000..5d2684fa56c7
--- /dev/null
+++ b/include/dt-bindings/memory/mediatek,mt6983-memory-port.h
@@ -0,0 +1,12 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+#ifndef _DT_BINDINGS_MEMORY_MEDIATEK_MT6983_MEMORY_PORT_H_
+#define _DT_BINDINGS_MEMORY_MEDIATEK_MT6983_MEMORY_PORT_H_
+
+#include <dt-bindings/memory/mtk-memory-port.h>
+
+#define M4U_PORT_L33_VIDEO_UP_512MB1	MTK_M4U_ID(33, 0)
+#define M4U_PORT_L33_VIDEO_UP_512MB2	MTK_M4U_ID(33, 1)
+#define M4U_PORT_L33_VIDEO_UP_256MB1	MTK_M4U_ID(33, 2)
+#define M4U_PORT_L33_VIDEO_UP_256MB2	MTK_M4U_ID(33, 3)
+
+#endif

-- 
2.56.1

