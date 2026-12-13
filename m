From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:05:08 +0530
Subject: [PATCH 3/7] dt-bindings: media: Add the MediaTek MT6983 video
 encoder engines
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-vcp-v1-3-29d691be3039@yahoo.com>
References: <20261213-aries-vcp-v1-0-29d691be3039@yahoo.com>
In-Reply-To: <20261213-aries-vcp-v1-0-29d691be3039@yahoo.com>
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sumit Semwal <sumits@kernel.org>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Philipp Stanner <phasta@kernel.org>, Tiffany Lin <tiffany.lin@mediatek.com>, 
 Andrew-CT Chen <andrew-ct.chen@mediatek.com>, 
 Yunfei Dong <yunfei.dong@mediatek.com>
Cc: linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, dri-devel@lists.freedesktop.org, 
 linaro-mm-sig@lists.linaro.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150905; l=2431;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=f1juIV4BZDcPVWWKF5UPqjJ9lvQlp9pOvfzexRYPJr4=;
 b=53VhKjKWA9bSybPWE7zVixoCmo1wzHeCP9K8Gkls9IB70v9KLQtnexDt54bpNBCGKq+ergrtI
 saRMMeD0QAIBcVYasfKb1dwibJGJx7MWI0UqRaoLPyzriBe7gzjPJUv
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) has a video encoder engine in each VENC
subsystem, programmed by the VCP firmware.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/media/mediatek,mt6983-venc.yaml       | 74 ++++++++++++++++++++++
 1 file changed, 74 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/mediatek,mt6983-venc.yaml b/Documentation/devicetree/bindings/media/mediatek,mt6983-venc.yaml
new file mode 100644
index 000000000000..f7922f67e82e
--- /dev/null
+++ b/Documentation/devicetree/bindings/media/mediatek,mt6983-venc.yaml
@@ -0,0 +1,74 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/media/mediatek,mt6983-venc.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6983 video encoder engines
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  The MT6983 has two video encoder engines, one in each VENC subsystem.
+  The Video Companion Processor firmware programs them, and the host
+  powers them and handles their completion interrupts.
+
+properties:
+  compatible:
+    const: mediatek,mt6983-venc-engine
+
+  reg:
+    maxItems: 1
+
+  interrupts:
+    maxItems: 1
+
+  clocks:
+    items:
+      - description: Encoder engine clock
+      - description: Bus bridge clock
+      - description: Bus bridge SRAM clock
+
+  clock-names:
+    items:
+      - const: venc
+      - const: gals
+      - const: gals-sram
+
+  power-domains:
+    maxItems: 1
+
+  iommus:
+    minItems: 1
+    maxItems: 32
+
+required:
+  - compatible
+  - reg
+  - interrupts
+  - clocks
+  - clock-names
+  - power-domains
+  - iommus
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+
+    soc {
+        #address-cells = <2>;
+        #size-cells = <2>;
+
+        video-codec@17020000 {
+            compatible = "mediatek,mt6983-venc-engine";
+            reg = <0 0x17020000 0 0x6000>;
+            interrupts = <GIC_SPI 450 IRQ_TYPE_LEVEL_HIGH 0>;
+            clocks = <&vencsys0 0>, <&vencsys0 1>, <&vencsys0 2>;
+            clock-names = "venc", "gals", "gals-sram";
+            power-domains = <&spm 16>;
+            iommus = <&disp_iommu 224>, <&disp_iommu 225>;
+        };
+    };

-- 
2.56.1

