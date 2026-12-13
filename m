From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:05:03 +0530
Subject: [PATCH 5/6] dt-bindings: media: Add the MediaTek MT6983 SENINF and
 CAMSV
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-camera-v1-5-88d84cb310dc@yahoo.com>
References: <20261213-aries-camera-v1-0-88d84cb310dc@yahoo.com>
In-Reply-To: <20261213-aries-camera-v1-0-88d84cb310dc@yahoo.com>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-leds@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-media@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150899; l=4502;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=UVXGDxnE4IAtGSOcNQNj2eK9IKiHequCqBNZPTuEQdk=;
 b=AvCnQfI8EmGX1KxkUmshTMsUuPEYr3x+rLrU0K0BVmcTnAFgJ3/ro+2sJnL7iabCx+B9e4UL2
 Cl7zMeUzHrfAL1d9nU8zblxjAyKkQxFo5QBZHfRStvYHpevvvvwdEdZ
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The camera subsystem of the MT6983 (Dimensity 9000) has a sensor
interface (SENINF) with the CSI-2 receivers, and CAMSV DMA engines that
write what a receiver gets to memory without processing it.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/media/mediatek,mt6983-camsv.yaml      | 68 +++++++++++++++++
 .../bindings/media/mediatek,mt6983-seninf.yaml     | 85 ++++++++++++++++++++++
 2 files changed, 153 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/mediatek,mt6983-camsv.yaml b/Documentation/devicetree/bindings/media/mediatek,mt6983-camsv.yaml
new file mode 100644
index 000000000000..4b196c9ebfd8
--- /dev/null
+++ b/Documentation/devicetree/bindings/media/mediatek,mt6983-camsv.yaml
@@ -0,0 +1,68 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/media/mediatek,mt6983-camsv.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6983 CAMSV camera DMA engine
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+properties:
+  compatible:
+    const: mediatek,mt6983-camsv
+
+  reg:
+    items:
+      - description: CAMSV configuration registers
+      - description: CAMSV active register bank
+
+  reg-names:
+    items:
+      - const: camsv
+      - const: inner
+
+  interrupts:
+    maxItems: 1
+
+  iommus:
+    maxItems: 1
+
+  clocks:
+    minItems: 11
+    maxItems: 11
+
+  clock-names:
+    items:
+      - const: cam2mm0
+      - const: cam2mm1
+      - const: cam2sys
+      - const: cam
+      - const: tg
+      - const: larb
+      - const: engine
+      - const: top
+      - const: cq-a
+      - const: cq-c
+      - const: adl
+
+  power-domains:
+    maxItems: 1
+
+  port:
+    $ref: /schemas/graph.yaml#/properties/port
+    description: Parallel pixel input from the sensor interface
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - interrupts
+  - iommus
+  - clocks
+  - clock-names
+  - power-domains
+  - port
+
+additionalProperties: false
diff --git a/Documentation/devicetree/bindings/media/mediatek,mt6983-seninf.yaml b/Documentation/devicetree/bindings/media/mediatek,mt6983-seninf.yaml
new file mode 100644
index 000000000000..5749028d0f4a
--- /dev/null
+++ b/Documentation/devicetree/bindings/media/mediatek,mt6983-seninf.yaml
@@ -0,0 +1,85 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/media/mediatek,mt6983-seninf.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6983 camera sensor interface
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+properties:
+  compatible:
+    const: mediatek,mt6983-seninf
+
+  reg:
+    items:
+      - description: SENINF digital registers
+      - description: CSI receiver analog registers
+
+  reg-names:
+    items:
+      - const: seninf
+      - const: rx
+
+  interrupts:
+    maxItems: 1
+
+  clocks:
+    minItems: 8
+    maxItems: 8
+
+  clock-names:
+    items:
+      - const: seninf
+      - const: csi0
+      - const: csi1
+      - const: csi2
+      - const: csi3
+      - const: csi4
+      - const: csi5
+      - const: camtm
+
+  power-domains:
+    maxItems: 1
+
+  ports:
+    $ref: /schemas/graph.yaml#/properties/ports
+    patternProperties:
+      '^port@[0-5]$':
+        $ref: /schemas/graph.yaml#/$defs/port-base
+        description: CSI-2 receiver input with the port number matching the physical port
+        unevaluatedProperties: false
+        properties:
+          endpoint:
+            $ref: /schemas/media/video-interfaces.yaml#
+            unevaluatedProperties: false
+            properties:
+              data-lanes:
+                items:
+                  - const: 1
+                  - const: 2
+                  - const: 3
+                  - const: 4
+            required:
+              - data-lanes
+    properties:
+      port@6:
+        $ref: /schemas/graph.yaml#/properties/port
+        description: Parallel pixel output to the camera capture engine
+    required:
+      - port@6
+    unevaluatedProperties: false
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - interrupts
+  - clocks
+  - clock-names
+  - power-domains
+  - ports
+
+additionalProperties: false

-- 
2.56.1

