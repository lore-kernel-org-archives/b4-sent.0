From: Roman Vivchar <rva333@protonmail.com>
Date: Wed, 16 Dec 2026 22:31:13 +0200
Subject: [PATCH 2/3] dt-bindings: power: mediatek,power-controller: add
 mt6768
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-6768-pd-v1-2-290fc3556bfb@protonmail.com>
References: <20261216-6768-pd-v1-0-290fc3556bfb@protonmail.com>
In-Reply-To: <20261216-6768-pd-v1-0-290fc3556bfb@protonmail.com>
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Matthias Brugger <mbrugger@suse.com>, 
 linux-pm@vger.kernel.org, Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797453089; l=2769;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=uHvcpmrdANvGbdShpHnHEUongNAOJCyT2xKM/HIT/6I=;
 b=weIglZEHOf/9/qeJ2u9/t43ZAz2IYyFNzP7idoVBADxg7ja0Zc5+kv4j4hwkFe9xirhKD4Yo6
 0kWZsQDPbEnBV9JakGBXv1JCznFkdxc3SzX5laa2h/gk4p1PC6AYuOx
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add compatible string and binding header for mt6768 power domains.

While here, convert mt8183 to explicit schema with INFRACFG and
SMI_COMMON access-controllers order and group with mt6768.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 .../bindings/power/mediatek,power-controller.yaml      | 16 +++++++++++++++-
 .../power/mediatek,mt6768-power-controller.h           | 18 ++++++++++++++++++
 2 files changed, 33 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/power/mediatek,power-controller.yaml b/Documentation/devicetree/bindings/power/mediatek,power-controller.yaml
index d03e4a925163..182037331dee 100644
--- a/Documentation/devicetree/bindings/power/mediatek,power-controller.yaml
+++ b/Documentation/devicetree/bindings/power/mediatek,power-controller.yaml
@@ -24,6 +24,7 @@ properties:
   compatible:
     enum:
       - mediatek,mt6735-power-controller
+      - mediatek,mt6768-power-controller
       - mediatek,mt6795-power-controller
       - mediatek,mt6858-power-controller
       - mediatek,mt6893-power-controller
@@ -158,6 +159,20 @@ required:
   - compatible
 
 allOf:
+  - if:
+      properties:
+        compatible:
+          contains:
+            enum:
+              - mediatek,mt6768-power-controller
+              - mediatek,mt8183-power-controller
+    then:
+      properties:
+        access-controllers:
+          items:
+            - description: handle to INFRACFG register block
+            - description: handle to SMI_COMMON register block
+
   - if:
       properties:
         compatible:
@@ -180,7 +195,6 @@ allOf:
         compatible:
           contains:
             enum:
-              - mediatek,mt8183-power-controller
               - mediatek,mt8196-power-controller
     then:
       properties:
diff --git a/include/dt-bindings/power/mediatek,mt6768-power-controller.h b/include/dt-bindings/power/mediatek,mt6768-power-controller.h
new file mode 100644
index 000000000000..3dd89154c496
--- /dev/null
+++ b/include/dt-bindings/power/mediatek,mt6768-power-controller.h
@@ -0,0 +1,18 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+
+#ifndef _DT_BINDINGS_POWER_MT6768_POWER_CONTROLLER_H
+#define _DT_BINDINGS_POWER_MT6768_POWER_CONTROLLER_H
+
+#define MT6768_POWER_DOMAIN_MD1		0
+#define MT6768_POWER_DOMAIN_CONN	1
+#define MT6768_POWER_DOMAIN_MM		2
+#define MT6768_POWER_DOMAIN_ISP		3
+#define MT6768_POWER_DOMAIN_CAM		4
+#define MT6768_POWER_DOMAIN_VDEC	5
+#define MT6768_POWER_DOMAIN_VENC	6
+#define MT6768_POWER_DOMAIN_MFG		7
+#define MT6768_POWER_DOMAIN_MFG_CORE0	8
+#define MT6768_POWER_DOMAIN_MFG_CORE1	9
+#define MT6768_POWER_DOMAIN_MFG_ASYNC	10
+
+#endif

-- 
2.56.1

