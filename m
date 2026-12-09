From: Roman Vivchar <rva333@protonmail.com>
Date: Thu, 10 Dec 2026 01:03:15 +0200
Subject: [PATCH 1/2] dt-bindings: iommu: mediatek,iommu: add mt6797
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-6797-iommu-v1-1-773147f5c53d@protonmail.com>
References: <20261210-6797-iommu-v1-0-773147f5c53d@protonmail.com>
In-Reply-To: <20261210-6797-iommu-v1-0-773147f5c53d@protonmail.com>
To: Yong Wu <yong.wu@mediatek.com>, "Joerg Roedel (AMD)" <joro@8bytes.org>, 
 Will Deacon <will@kernel.org>, Robin Murphy <robin.murphy@arm.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: iommu@lists.linux.dev, linux-mediatek@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796857396; l=6822;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=Pk0F7f5P0Htb6FywBhZjYDdlpklEEN4ICpuKoiNGQnQ=;
 b=FuWiz2SSHY/AQh4SzDo7FinKMjtmM7S+XiB/1dux4M2THyhIZnFM1msZVBmVK4o/sCVyYtI2E
 tU4ipVviyNPA0dkakc0tG+KblQQ5k2GADwPph/1xQzljiGxNIUecreD
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add compatible string and corresponding header for the mt6797 IOMMU.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 .../devicetree/bindings/iommu/mediatek,iommu.yaml  |   3 +
 .../memory/mediatek,mt6797-memory-port.h           | 103 +++++++++++++++++++++
 2 files changed, 106 insertions(+)

diff --git a/Documentation/devicetree/bindings/iommu/mediatek,iommu.yaml b/Documentation/devicetree/bindings/iommu/mediatek,iommu.yaml
index cbda221a4fc5..c1134d3a616d 100644
--- a/Documentation/devicetree/bindings/iommu/mediatek,iommu.yaml
+++ b/Documentation/devicetree/bindings/iommu/mediatek,iommu.yaml
@@ -74,6 +74,7 @@ properties:
           - mediatek,mt2712-m4u  # generation two
           - mediatek,mt6779-m4u  # generation two
           - mediatek,mt6795-m4u  # generation two
+          - mediatek,mt6797-m4u  # generation two
           - mediatek,mt6893-iommu-mm         # generation two
           - mediatek,mt8167-m4u  # generation two
           - mediatek,mt8173-m4u  # generation two
@@ -139,6 +140,7 @@ properties:
       dt-binding/memory/mt2712-larb-port.h for mt2712,
       dt-binding/memory/mt6779-larb-port.h for mt6779,
       dt-binding/memory/mt6795-larb-port.h for mt6795,
+      dt-binding/memory/mediatek,mt6797-memory-port.h for mt6797,
       dt-binding/memory/mediatek,mt6893-memory-port.h for mt6893,
       dt-binding/memory/mt8167-larb-port.h for mt8167,
       dt-binding/memory/mt8173-larb-port.h for mt8173,
@@ -217,6 +219,7 @@ allOf:
             enum:
               - mediatek,mt2712-m4u
               - mediatek,mt6795-m4u
+              - mediatek,mt6797-m4u
               - mediatek,mt8173-m4u
 
     then:
diff --git a/include/dt-bindings/memory/mediatek,mt6797-memory-port.h b/include/dt-bindings/memory/mediatek,mt6797-memory-port.h
new file mode 100644
index 000000000000..a3a0beb6f03b
--- /dev/null
+++ b/include/dt-bindings/memory/mediatek,mt6797-memory-port.h
@@ -0,0 +1,103 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Roman Vivchar <rva333@protonmail.com>
+ */
+#ifndef _DT_BINDINGS_MEMORY_MEDIATEK_MT6797_MEMORY_PORT_H_
+#define _DT_BINDINGS_MEMORY_MEDIATEK_MT6797_MEMORY_PORT_H_
+
+#include <dt-bindings/memory/mtk-memory-port.h>
+
+#define M4U_LARB0_ID			0
+#define M4U_LARB1_ID			1
+#define M4U_LARB2_ID			2
+#define M4U_LARB3_ID			3
+#define M4U_LARB4_ID			4
+#define M4U_LARB5_ID			5
+#define M4U_LARB6_ID			6
+
+/* larb0 */
+#define M4U_PORT_DISP_OVL0		MTK_M4U_ID(M4U_LARB0_ID, 0)
+#define M4U_PORT_DISP_2L_OVL0_LARB0	MTK_M4U_ID(M4U_LARB0_ID, 1)
+#define M4U_PORT_DISP_RDMA0		MTK_M4U_ID(M4U_LARB0_ID, 2)
+#define M4U_PORT_DISP_WDMA0		MTK_M4U_ID(M4U_LARB0_ID, 3)
+#define M4U_PORT_MDP_RDMA0		MTK_M4U_ID(M4U_LARB0_ID, 4)
+#define M4U_PORT_MDP_WDMA0		MTK_M4U_ID(M4U_LARB0_ID, 5)
+#define M4U_PORT_MDP_WROT0		MTK_M4U_ID(M4U_LARB0_ID, 6)
+#define M4U_PORT_DISP_FAKE_LARB0	MTK_M4U_ID(M4U_LARB0_ID, 7)
+
+/* larb1 */
+#define M4U_PORT_VDEC_MC		MTK_M4U_ID(M4U_LARB1_ID, 0)
+#define M4U_PORT_VDEC_PP		MTK_M4U_ID(M4U_LARB1_ID, 1)
+#define M4U_PORT_VDEC_UFO		MTK_M4U_ID(M4U_LARB1_ID, 2)
+#define M4U_PORT_VDEC_VLD		MTK_M4U_ID(M4U_LARB1_ID, 3)
+#define M4U_PORT_VDEC_VLD2		MTK_M4U_ID(M4U_LARB1_ID, 4)
+#define M4U_PORT_VDEC_AVC_MV		MTK_M4U_ID(M4U_LARB1_ID, 5)
+#define M4U_PORT_VDEC_PRED_RD		MTK_M4U_ID(M4U_LARB1_ID, 6)
+#define M4U_PORT_VDEC_PRED_WR		MTK_M4U_ID(M4U_LARB1_ID, 7)
+#define M4U_PORT_VDEC_PPWRAP		MTK_M4U_ID(M4U_LARB1_ID, 8)
+#define M4U_PORT_VDEC_TILE		MTK_M4U_ID(M4U_LARB1_ID, 9)
+
+/* larb2 */
+#define M4U_PORT_CAM_IMGO		MTK_M4U_ID(M4U_LARB2_ID, 0)
+#define M4U_PORT_CAM_RRZO		MTK_M4U_ID(M4U_LARB2_ID, 1)
+#define M4U_PORT_CAM_AAO		MTK_M4U_ID(M4U_LARB2_ID, 2)
+#define M4U_PORT_CAM_AFO		MTK_M4U_ID(M4U_LARB2_ID, 3)
+#define M4U_PORT_CAM_LSCI_0		MTK_M4U_ID(M4U_LARB2_ID, 4)
+#define M4U_PORT_CAM_LSCI_1		MTK_M4U_ID(M4U_LARB2_ID, 5)
+#define M4U_PORT_CAM_SV0		MTK_M4U_ID(M4U_LARB2_ID, 6)
+#define M4U_PORT_CAM_SV1		MTK_M4U_ID(M4U_LARB2_ID, 7)
+#define M4U_PORT_CAM_SV2		MTK_M4U_ID(M4U_LARB2_ID, 8)
+#define M4U_PORT_CAM_LCSO		MTK_M4U_ID(M4U_LARB2_ID, 9)
+#define M4U_PORT_CAM_UFEO		MTK_M4U_ID(M4U_LARB2_ID, 10)
+#define M4U_PORT_CAM_BPCI		MTK_M4U_ID(M4U_LARB2_ID, 11)
+#define M4U_PORT_CAM_PDO		MTK_M4U_ID(M4U_LARB2_ID, 12)
+#define M4U_PORT_CAM_RAWI		MTK_M4U_ID(M4U_LARB2_ID, 13)
+
+/* larb3 */
+#define M4U_PORT_VENC_RCPU		MTK_M4U_ID(M4U_LARB3_ID, 0)
+#define M4U_PORT_VENC_REC		MTK_M4U_ID(M4U_LARB3_ID, 1)
+#define M4U_PORT_VENC_BSDMA		MTK_M4U_ID(M4U_LARB3_ID, 2)
+#define M4U_PORT_VENC_SV_COMV		MTK_M4U_ID(M4U_LARB3_ID, 3)
+#define M4U_PORT_VENC_RD_COMV		MTK_M4U_ID(M4U_LARB3_ID, 4)
+#define M4U_PORT_JPGENC_RDMA		MTK_M4U_ID(M4U_LARB3_ID, 5)
+#define M4U_PORT_JPGENC_BSDMA		MTK_M4U_ID(M4U_LARB3_ID, 6)
+#define M4U_PORT_JPGDEC_WDMA		MTK_M4U_ID(M4U_LARB3_ID, 7)
+#define M4U_PORT_JPGDEC_BSDMA		MTK_M4U_ID(M4U_LARB3_ID, 8)
+#define M4U_PORT_VENC_CUR_LUMA		MTK_M4U_ID(M4U_LARB3_ID, 9)
+#define M4U_PORT_VENC_CUR_CHROMA	MTK_M4U_ID(M4U_LARB3_ID, 10)
+#define M4U_PORT_VENC_REF_LUMA		MTK_M4U_ID(M4U_LARB3_ID, 11)
+#define M4U_PORT_VENC_REF_CHROMA	MTK_M4U_ID(M4U_LARB3_ID, 12)
+#define M4U_PORT_VENC_NBM_RDMA		MTK_M4U_ID(M4U_LARB3_ID, 13)
+#define M4U_PORT_VENC_NBM_WDMA		MTK_M4U_ID(M4U_LARB3_ID, 14)
+
+/* larb4 */
+#define M4U_PORT_MJC_MV_RD		MTK_M4U_ID(M4U_LARB4_ID, 0)
+#define M4U_PORT_MJC_MV_WR		MTK_M4U_ID(M4U_LARB4_ID, 1)
+#define M4U_PORT_MJC_DMA_RD		MTK_M4U_ID(M4U_LARB4_ID, 2)
+#define M4U_PORT_MJC_DMA_WR		MTK_M4U_ID(M4U_LARB4_ID, 3)
+
+/* larb5 */
+#define M4U_PORT_DISP_OVL1		MTK_M4U_ID(M4U_LARB5_ID, 0)
+#define M4U_PORT_DISP_2L_OVL1		MTK_M4U_ID(M4U_LARB5_ID, 1)
+#define M4U_PORT_DISP_RDMA1		MTK_M4U_ID(M4U_LARB5_ID, 2)
+#define M4U_PORT_DISP_WDMA1		MTK_M4U_ID(M4U_LARB5_ID, 3)
+#define M4U_PORT_DISP_OD_R		MTK_M4U_ID(M4U_LARB5_ID, 4)
+#define M4U_PORT_DISP_OD_W		MTK_M4U_ID(M4U_LARB5_ID, 5)
+#define M4U_PORT_DISP_2L_OVL0_LARB5	MTK_M4U_ID(M4U_LARB5_ID, 6)
+#define M4U_PORT_MDP_RDMA1		MTK_M4U_ID(M4U_LARB5_ID, 7)
+#define M4U_PORT_MDP_WROT1		MTK_M4U_ID(M4U_LARB5_ID, 8)
+#define M4U_PORT_DISP_FAKE_LARB5	MTK_M4U_ID(M4U_LARB5_ID, 9)
+
+/* larb6 */
+#define M4U_PORT_CAM_IMGI		MTK_M4U_ID(M4U_LARB6_ID, 0)
+#define M4U_PORT_CAM_IMG2O		MTK_M4U_ID(M4U_LARB6_ID, 1)
+#define M4U_PORT_CAM_IMG3O		MTK_M4U_ID(M4U_LARB6_ID, 2)
+#define M4U_PORT_CAM_VIPI		MTK_M4U_ID(M4U_LARB6_ID, 3)
+#define M4U_PORT_CAM_LCEI		MTK_M4U_ID(M4U_LARB6_ID, 4)
+#define M4U_PORT_CAM_RP			MTK_M4U_ID(M4U_LARB6_ID, 5)
+#define M4U_PORT_CAM_WR			MTK_M4U_ID(M4U_LARB6_ID, 6)
+#define M4U_PORT_CAM_RB			MTK_M4U_ID(M4U_LARB6_ID, 7)
+#define M4U_PORT_CAM_DPE_RDMA		MTK_M4U_ID(M4U_LARB6_ID, 8)
+#define M4U_PORT_CAM_DPE_WDMA		MTK_M4U_ID(M4U_LARB6_ID, 9)
+
+#endif

-- 
2.56.1

