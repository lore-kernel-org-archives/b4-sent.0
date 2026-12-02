From: Roman Vivchar <rva333@protonmail.com>
Date: Wed, 02 Dec 2026 20:11:47 +0200
Subject: [PATCH 2/3] dt-bindings: memory-controllers: mediatek,smi-common:
 add mt6797
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-6797-smi-v1-2-993ac3c36b8e@protonmail.com>
References: <20261202-6797-smi-v1-0-993ac3c36b8e@protonmail.com>
In-Reply-To: <20261202-6797-smi-v1-0-993ac3c36b8e@protonmail.com>
To: Yong Wu <yong.wu@mediatek.com>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Rob Herring <robh@kernel.org>, Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796235251; l=1873;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=vT29FxRb2bruhD8lBC0BZ6ySRlecdDCrcNOpKUzyf5o=;
 b=ieLWdjc0z2amFxg7CDCpiQH+xMKtuPcLkzDeaiQdtZZgN4scBe+rJXopLsyDBGvOiPuSQn4Ww
 V9P3kxTV5iyAUWhNmd4cdxgeFcRqg1GxPcsV4YZJqgeZUOSrKfLpKfS
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add compatible string for mt6797 SMI common.

While here, also wrap 'generation 2' list to 80 characters.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 .../devicetree/bindings/memory-controllers/mediatek,smi-common.yaml  | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-common.yaml b/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-common.yaml
index 65931adcc6fc..a2544f5685fa 100644
--- a/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-common.yaml
+++ b/Documentation/devicetree/bindings/memory-controllers/mediatek,smi-common.yaml
@@ -16,7 +16,8 @@ description: |
   MediaTek SMI have two generations of HW architecture, here is the list
   which generation the SoCs use:
   generation 1: mt2701 and mt7623.
-  generation 2: mt2712, mt6779, mt8167, mt8173, mt8183, mt8186, mt8188, mt8189, mt8192 and mt8195.
+  generation 2: mt2712, mt6779, mt6797, mt8167, mt8173, mt8183, mt8186, mt8188,
+  mt8189, mt8192 and mt8195.
 
   There's slight differences between the two SMI, for generation 2, the
   register which control the iommu port is at each larb's register base. But
@@ -48,6 +49,7 @@ properties:
           - mediatek,mt2712-smi-common
           - mediatek,mt6779-smi-common
           - mediatek,mt6795-smi-common
+          - mediatek,mt6797-smi-common
           - mediatek,mt6893-smi-common
           - mediatek,mt8167-smi-common
           - mediatek,mt8173-smi-common
@@ -175,6 +177,7 @@ allOf:
           enum:
             - mediatek,mt2712-smi-common
             - mediatek,mt6795-smi-common
+            - mediatek,mt6797-smi-common
             - mediatek,mt8167-smi-common
             - mediatek,mt8173-smi-common
             - mediatek,mt8189-smi-common

-- 
2.56.1

