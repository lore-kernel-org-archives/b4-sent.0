From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:40 +0530
Subject: [PATCH 3/6] dt-bindings: power: mediatek,mt8196-gpufreq: Add
 MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-gpu-v1-3-dce6149d3a96@yahoo.com>
References: <20261213-aries-gpu-v1-0-dce6149d3a96@yahoo.com>
In-Reply-To: <20261213-aries-gpu-v1-0-dce6149d3a96@yahoo.com>
To: Daniel Almeida <daniel.almeida@collabora.com>, 
 Alice Ryhl <aliceryhl@google.com>, 
 Boris Brezillon <boris.brezillon@collabora.com>, 
 Steven Price <steven.price@arm.com>, Liviu Dudau <liviu.dudau@arm.com>, 
 Akash Goel <akash.goel@arm.com>, Karunika Choo <karunika.choo@arm.com>, 
 Lukas Zapolskas <lukas.zapolskas@arm.com>, 
 Chris Diamand <chris.diamand@arm.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jassi Brar <jassisinghbrar@gmail.com>, 
 Nicolas Frattaroli <nicolas.frattaroli@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: dri-devel@lists.freedesktop.org, rust-for-linux@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 linux-pm@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150878; l=3853;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=FeJQ53tQV68NmWX92P0YrArZASba1JVeUb7lj4rtCpI=;
 b=+DaDwcrRKObgyszlvSB6APqkufQRUp/itHOCcqPfBgpEFlISmnaVBW9s0OURualxWHRZDdgZB
 KuqBNiwD4ZiAg0m2T8yiwSqKwvZVP1AfNBa8yeKEWlm/unz8U4EK+DX
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) runs an older GPUEB firmware: the GPUEB is
always on and manages its own clocks, there is no SoC variant register,
and only the frequency and sleep control mailbox channels are used.

Add its compatible, and move the MT8196 specific constraints under a
condition.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/power/mediatek,mt8196-gpufreq.yaml    | 84 +++++++++++++++++-----
 1 file changed, 66 insertions(+), 18 deletions(-)

diff --git a/Documentation/devicetree/bindings/power/mediatek,mt8196-gpufreq.yaml b/Documentation/devicetree/bindings/power/mediatek,mt8196-gpufreq.yaml
index 66fc59b3c8b4..0d53e8e41061 100644
--- a/Documentation/devicetree/bindings/power/mediatek,mt8196-gpufreq.yaml
+++ b/Documentation/devicetree/bindings/power/mediatek,mt8196-gpufreq.yaml
@@ -19,15 +19,18 @@ properties:
 
   compatible:
     enum:
+      - mediatek,mt6983-gpufreq
       - mediatek,mt8196-gpufreq
 
   reg:
+    minItems: 2
     items:
       - description: GPR memory area
       - description: RPC memory area
       - description: SoC variant ID register
 
   reg-names:
+    minItems: 2
     items:
       - const: gpr
       - const: rpc
@@ -48,24 +51,12 @@ properties:
       - const: stack1
 
   mboxes:
-    items:
-      - description: FastDVFS events
-      - description: frequency control
-      - description: sleep control
-      - description: timer control
-      - description: frequency hopping control
-      - description: hardware voter control
-      - description: FastDVFS control
+    minItems: 2
+    maxItems: 7
 
   mbox-names:
-    items:
-      - const: fast-dvfs-event
-      - const: gpufreq
-      - const: sleep
-      - const: timer
-      - const: fhctl
-      - const: ccf
-      - const: fast-dvfs
+    minItems: 2
+    maxItems: 7
 
   memory-region:
     items:
@@ -90,14 +81,71 @@ required:
   - compatible
   - reg
   - reg-names
-  - clocks
-  - clock-names
   - mboxes
   - mbox-names
   - memory-region
   - "#clock-cells"
   - "#power-domain-cells"
 
+allOf:
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: mediatek,mt6983-gpufreq
+    then:
+      description:
+        The MT6983 GPUEB is always on and manages its own clocks; it runs an
+        older gpufreq firmware that only uses the frequency and sleep control
+        mailbox channels.
+      properties:
+        reg:
+          maxItems: 2
+        reg-names:
+          maxItems: 2
+        clocks: false
+        clock-names: false
+        mboxes:
+          items:
+            - description: frequency control
+            - description: sleep control
+        mbox-names:
+          items:
+            - const: gpufreq
+            - const: sleep
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: mediatek,mt8196-gpufreq
+    then:
+      properties:
+        reg:
+          minItems: 3
+        reg-names:
+          minItems: 3
+        mboxes:
+          items:
+            - description: FastDVFS events
+            - description: frequency control
+            - description: sleep control
+            - description: timer control
+            - description: frequency hopping control
+            - description: hardware voter control
+            - description: FastDVFS control
+        mbox-names:
+          items:
+            - const: fast-dvfs-event
+            - const: gpufreq
+            - const: sleep
+            - const: timer
+            - const: fhctl
+            - const: ccf
+            - const: fast-dvfs
+      required:
+        - clocks
+        - clock-names
+
 additionalProperties: false
 
 examples:

-- 
2.56.1

