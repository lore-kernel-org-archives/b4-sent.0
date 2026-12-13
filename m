From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:43 +0530
Subject: [PATCH 1/6] dt-bindings: power: mediatek: Add MT6983 power
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-pmdomain-v1-1-325880e0685d@yahoo.com>
References: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
In-Reply-To: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-pm@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150822; l=4470;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=iPVNUyt2QFrZnHlKFL83VyHUBHx2Z4NcyJ7QanYlHOM=;
 b=V4IuC54psCIn+IhEBHNQcpQREFObGaQ3kTXgVI/gxv5WtLH0fr0yusWlqBlUfuS+eefgDsRs8
 FkMBIrP142EA6hAvLMEz6IiHXR/82I0wlRH4d55QUrRPh/MV8TQwtMZ
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the MT6983 (Dimensity 9000) SCPSYS syscon and its power controller,
and the indices of the power domains currently described: modem,
connectivity, the multimedia infrastructure, the two display domains,
the audio DSP infrastructure and audio, the VCP multimedia processor,
camera, and the two video decoder and two video encoder domains.

The power controller uses the bus protection registers of INFRACFG_AO,
and those of VLPCFG for the VCP, audio DSP infrastructure and audio
domains. VLPCFG is a plain syscon
without a driver, so referencing it from access-controllers makes
fw_devlink defer the power controller, and with it every consumer of a
power domain, until the deferred probe timeout. Take it through a
separate mediatek,vlpcfg phandle instead, which only MT6983 allows.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/mfd/mediatek,mt8195-scpsys.yaml       |  1 +
 .../bindings/power/mediatek,power-controller.yaml  | 22 ++++++++++++++++++++++
 include/dt-bindings/power/mediatek,mt6983-power.h  | 22 ++++++++++++++++++++++
 3 files changed, 45 insertions(+)

diff --git a/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml b/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml
index 9f073d0c28ef..8bb8ffc4ecee 100644
--- a/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml
+++ b/Documentation/devicetree/bindings/mfd/mediatek,mt8195-scpsys.yaml
@@ -21,6 +21,7 @@ properties:
       - enum:
           - mediatek,mt6795-scpsys
           - mediatek,mt6893-scpsys
+          - mediatek,mt6983-scpsys
           - mediatek,mt8167-scpsys
           - mediatek,mt8173-scpsys
           - mediatek,mt8183-scpsys
diff --git a/Documentation/devicetree/bindings/power/mediatek,power-controller.yaml b/Documentation/devicetree/bindings/power/mediatek,power-controller.yaml
index d03e4a925163..cc07d6ad4e1f 100644
--- a/Documentation/devicetree/bindings/power/mediatek,power-controller.yaml
+++ b/Documentation/devicetree/bindings/power/mediatek,power-controller.yaml
@@ -27,6 +27,7 @@ properties:
       - mediatek,mt6795-power-controller
       - mediatek,mt6858-power-controller
       - mediatek,mt6893-power-controller
+      - mediatek,mt6983-power-controller
       - mediatek,mt8167-power-controller
       - mediatek,mt8173-power-controller
       - mediatek,mt8183-power-controller
@@ -59,6 +60,10 @@ properties:
     minItems: 1
     maxItems: 6
 
+  mediatek,vlpcfg:
+    $ref: /schemas/types.yaml#/definitions/phandle
+    description: The passive VLPCFG syscon contains the VCP bus protection registers.
+
 patternProperties:
   "^power-domain@[0-9a-f]+$":
     $ref: "#/$defs/power-domain-node"
@@ -175,6 +180,23 @@ allOf:
             - description: handle to IPE_SUB0 register block
             - description: handle to VLPCFG register block
 
+  - if:
+      properties:
+        compatible:
+          contains:
+            enum:
+              - mediatek,mt6983-power-controller
+    then:
+      properties:
+        access-controllers:
+          minItems: 1
+          items:
+            - description: handle to INFRACFG_AO register block
+            - description: handle to VLPCFG register block
+    else:
+      properties:
+        mediatek,vlpcfg: false
+
   - if:
       properties:
         compatible:
diff --git a/include/dt-bindings/power/mediatek,mt6983-power.h b/include/dt-bindings/power/mediatek,mt6983-power.h
new file mode 100644
index 000000000000..4c4b39303cc2
--- /dev/null
+++ b/include/dt-bindings/power/mediatek,mt6983-power.h
@@ -0,0 +1,22 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+
+#ifndef _DT_BINDINGS_POWER_MT6983_POWER_H
+#define _DT_BINDINGS_POWER_MT6983_POWER_H
+
+/* SPM */
+#define MT6983_POWER_DOMAIN_MD1			0
+#define MT6983_POWER_DOMAIN_CONN		1
+#define MT6983_POWER_DOMAIN_MM_INFRA		3
+#define MT6983_POWER_DOMAIN_ADSP_INFRA		5
+#define MT6983_POWER_DOMAIN_MM_PROC_DORMANT	6
+#define MT6983_POWER_DOMAIN_DIS0		8
+#define MT6983_POWER_DOMAIN_DIS1		9
+#define MT6983_POWER_DOMAIN_CAM_VCORE		10
+#define MT6983_POWER_DOMAIN_AUDIO		13
+#define MT6983_POWER_DOMAIN_VDE0		15
+#define MT6983_POWER_DOMAIN_VEN0		16
+#define MT6983_POWER_DOMAIN_VDE1		18
+#define MT6983_POWER_DOMAIN_VEN1		19
+#define MT6983_POWER_DOMAIN_CAM_MAIN		21
+
+#endif /* _DT_BINDINGS_POWER_MT6983_POWER_H */

-- 
2.56.1

