From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:05:07 +0530
Subject: [PATCH 2/7] dt-bindings: media: Add the MediaTek MT6983 video
 decoder engines
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-vcp-v1-2-29d691be3039@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150905; l=2946;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=/0R3K5Qf7ywVJzO9bVHC4TU3RPGk0KR5exdsMJ4ZPXg=;
 b=0LVjGVwr+Dk0dmB6J1veA8HQ4e9loNwRAjVFHAblMvl5Oyc3aLLOzhrqnyWT7xLPOA42ON4KE
 tmOXDGUAf/yC2eKJSlQrDnIRJe5ywBymY4t02uXk739VZ8W4p9mde6o
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The video decoder of the MT6983 (Dimensity 9000) has a latency engine
and a core, programmed by the VCP firmware.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/media/mediatek,mt6983-vdec.yaml       | 102 +++++++++++++++++++++
 1 file changed, 102 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/mediatek,mt6983-vdec.yaml b/Documentation/devicetree/bindings/media/mediatek,mt6983-vdec.yaml
new file mode 100644
index 000000000000..b421a24b65fd
--- /dev/null
+++ b/Documentation/devicetree/bindings/media/mediatek,mt6983-vdec.yaml
@@ -0,0 +1,102 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/media/mediatek,mt6983-vdec.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6983 video decoder engines
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  The video decoder splits decoding between a latency engine and a core.
+  The Video Control Processor firmware programs the engines and the host
+  handles their completion interrupts.
+
+properties:
+  compatible:
+    enum:
+      - mediatek,mt6983-vdec-core
+      - mediatek,mt6983-vdec-lat
+
+  reg:
+    minItems: 1
+    items:
+      - description: Decoder engine miscellaneous registers
+      - description: Latency-to-core racing controller registers
+
+  reg-names:
+    minItems: 1
+    items:
+      - const: misc
+      - const: racing
+
+  interrupts:
+    maxItems: 1
+
+  clocks:
+    minItems: 3
+    maxItems: 3
+
+  assigned-clocks:
+    maxItems: 1
+
+  assigned-clock-parents:
+    maxItems: 1
+
+  power-domains:
+    maxItems: 1
+
+  iommus:
+    minItems: 9
+    maxItems: 11
+
+  mediatek,larb:
+    $ref: /schemas/types.yaml#/definitions/phandle
+    description: SMI local arbiter that supplies the decoder core.
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - interrupts
+  - clocks
+  - power-domains
+  - iommus
+
+allOf:
+  - if:
+      properties:
+        compatible:
+          const: mediatek,mt6983-vdec-core
+    then:
+      required:
+        - mediatek,larb
+      properties:
+        reg:
+          maxItems: 1
+        reg-names:
+          maxItems: 1
+        clocks:
+          items:
+            - description: Decoder clock
+            - description: Active decoder clock
+            - description: Core engine clock
+        iommus:
+          minItems: 11
+    else:
+      properties:
+        reg:
+          minItems: 2
+        reg-names:
+          minItems: 2
+        clocks:
+          items:
+            - description: Decoder clock
+            - description: Latency subsystem clock
+            - description: Latency engine clock
+        iommus:
+          maxItems: 9
+
+additionalProperties: false

-- 
2.56.1

