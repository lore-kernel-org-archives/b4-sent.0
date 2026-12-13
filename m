From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:05:09 +0530
Subject: [PATCH 4/7] dt-bindings: soc: mediatek: Add the MT6983 VCP
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-vcp-v1-4-29d691be3039@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150905; l=3198;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=g6NfvdUyCr9L3uhPocfYsVcUOHeBW8bNopPAchYzKrk=;
 b=ix06Dwb0P6LxOxgro6jcNbVYyq7rFEoweknQxlk9e5DJPJ+Gtqkkdt1EMe9dl58irPu2fGfkR
 1m/M8XIwvtcCHJyETwppbTi8b1xRzfGpnS+cL8lSZ/0zBYG6656fyKl
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Video Companion Processor of the MT6983 (Dimensity 9000) runs the
firmware that programs the video decoder and encoder engines, which
it references.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/soc/mediatek/mediatek,mt6983-vcp.yaml | 99 ++++++++++++++++++++++
 1 file changed, 99 insertions(+)

diff --git a/Documentation/devicetree/bindings/soc/mediatek/mediatek,mt6983-vcp.yaml b/Documentation/devicetree/bindings/soc/mediatek/mediatek,mt6983-vcp.yaml
new file mode 100644
index 000000000000..894c9798cbb6
--- /dev/null
+++ b/Documentation/devicetree/bindings/soc/mediatek/mediatek,mt6983-vcp.yaml
@@ -0,0 +1,99 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/soc/mediatek/mediatek,mt6983-vcp.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6983 Video Control Processor
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  The Video Control Processor runs firmware for video decode and encode. The
+  boot chain loads its firmware. Linux supplies a shared DMA window and uses
+  the VCP mailboxes to communicate with the firmware after releasing reset.
+
+properties:
+  compatible:
+    const: mediatek,mt6983-vcp
+
+  reg:
+    items:
+      - description: VCP configuration registers
+      - description: Core configuration and status registers
+      - description: VCP tightly coupled SRAM
+
+  reg-names:
+    items:
+      - const: cfg
+      - const: core
+      - const: tcm
+
+  clocks:
+    items:
+      - description: VCP clock mux
+      - description: PLL-derived operational clock
+      - description: Reference clock for switching the mux
+
+  clock-names:
+    items:
+      - const: mmup
+      - const: pll
+      - const: ref
+
+  power-domains:
+    maxItems: 1
+
+  iommus:
+    maxItems: 1
+
+  memory-region:
+    maxItems: 1
+    description: Optional reference to the bootloader's VCP firmware reservation.
+
+  mboxes:
+    minItems: 1
+    items:
+      - description: Firmware ready mailbox
+      - description: Video decoder mailbox
+      - description: Video encoder mailbox
+
+  mbox-names:
+    minItems: 1
+    items:
+      - const: ready
+      - const: vdec
+      - const: venc
+
+  mediatek,vdec-hw:
+    $ref: /schemas/types.yaml#/definitions/phandle-array
+    description: Decoder engines controlled by the VCP firmware.
+    items:
+      - items:
+          - description: Decoder core
+      - items:
+          - description: Latency engine
+
+  mediatek,venc-hw:
+    $ref: /schemas/types.yaml#/definitions/phandle-array
+    description: Encoder engines controlled by the VCP firmware.
+    minItems: 1
+    items:
+      - items:
+          - description: Encoder engine of VENC subsystem 0
+      - items:
+          - description: Encoder engine of VENC subsystem 1
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - clocks
+  - clock-names
+  - power-domains
+  - iommus
+  - mboxes
+  - mbox-names
+
+additionalProperties: false

-- 
2.56.1

