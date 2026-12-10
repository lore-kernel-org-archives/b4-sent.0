From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Date: Thu, 10 Dec 2026 13:56:46 +0200
Subject: [PATCH v2 2/7] dt-bindings: interrupt-controller: Add NXP S32N79
 MRU MSI controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-s32n79-mru-msi-v2-2-1a6a67d990c8@oss.nxp.com>
References: <20261210-b4-s32n79-mru-msi-v2-0-1a6a67d990c8@oss.nxp.com>
In-Reply-To: <20261210-b4-s32n79-mru-msi-v2-0-1a6a67d990c8@oss.nxp.com>
To: Conor Dooley <conor+dt@kernel.org>, Thomas Gleixner <tglx@kernel.org>, 
 Jassi Brar <jassisinghbrar@gmail.com>, Frank Li <Frank.Li@nxp.com>, 
 Rob Herring <robh@kernel.org>, Sascha Hauer <s.hauer@pengutronix.de>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>
Cc: echanude@redhat.com, aruizrui@redhat.com, Radu Rendec <radu@rendec.net>, 
 ghennadi.procopciuc@oss.nxp.com, clizzi@redhat.com, 
 NXP S32 Linux Team <s32@nxp.com>, linux-kernel@vger.kernel.org, 
 Pengutronix Kernel Team <kernel@pengutronix.de>, 
 Fabio Estevam <festevam@gmail.com>, linux-arm-kernel@lists.infradead.org, 
 eballetb@redhat.com, devicetree@vger.kernel.org, imx@lists.linux.dev
X-Mailer: b4 0.15.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903817; l=4452;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=j4iHUClSyLzdRvZQ+NPx5onJ7XF9/kHbxpi1VY6zOIM=;
 b=/gtkPRLadYVuZhrEW0EWd9+YreCan3Ri7Ajj0nB1K+lQQJNrFraorbImIxbabGEOTo3ptqiV8
 BhU99BJ/9cmCtvkVv96thcT1UcXLX/0cImyjJGTP0TC3aooR5mjqIGV
X-Developer-Key: i=ghennadi.procopciuc@oss.nxp.com; a=ed25519;
 pk=hNLk4ZpONFOVJg3NdDWRU2LtaL+HBg4W2I1KU0+XBmo=
X-Endpoint-Received: by B4 Relay for ghennadi.procopciuc@oss.nxp.com/20261113 with auth_id=1509
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the binding for the Message Receive Unit (MRU) MSI controller found on
the NXP S32N79 SoC.

On S32N79, a hardware erratum prevents the MSI writes of the integrated
NETC endpoints from being translated by the GIC ITS. The MSIs of these
endpoints are therefore targeted at the mailboxes of MRU instances, and
the MRUs raise GIC SPIs on their behalf.

The node holds the MRU instances used for this, one child node per
instance. A child uses the nxp,s32n79-mru compatible with its own
register space, interrupt and clock, and the parent node defines its use
as an MSI frame. The children are not mailbox controllers, so they
must not have the #mbox-cells property.

All the frames form one MSI controller. The vectors of a PCI function
come from a single MSI parent domain, and that domain has to span all the
instances so that consecutive vectors land on different SPIs.

The MSI specifier is empty, because the MRU does not use the requester ID
of the device, so #msi-cells is required and must be 0.

Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
 .../interrupt-controller/nxp,s32n79-mru-msi.yaml   | 103 +++++++++++++++++++++
 1 file changed, 103 insertions(+)

diff --git a/Documentation/devicetree/bindings/interrupt-controller/nxp,s32n79-mru-msi.yaml b/Documentation/devicetree/bindings/interrupt-controller/nxp,s32n79-mru-msi.yaml
new file mode 100644
index 000000000000..59b71d1f7a93
--- /dev/null
+++ b/Documentation/devicetree/bindings/interrupt-controller/nxp,s32n79-mru-msi.yaml
@@ -0,0 +1,103 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/interrupt-controller/nxp,s32n79-mru-msi.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: NXP S32N79 Message Receive Unit (MRU) MSI controller
+
+maintainers:
+  - Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
+
+description: |
+  A set of Message Receive Unit (MRU) instances used as one MSI controller.
+  PCIe endpoints target the mailboxes of the instances with their MSI and
+  MSI-X writes. The S32N79 integrated NETC endpoints need it, because a
+  hardware erratum keeps their MSI writes from being translated by the GIC
+  ITS.
+
+  Each child node is an MRU instance used as an MSI frame. All the frames
+  form one MSI controller, so that the vectors of one PCI function can be
+  spread over the instances and therefore over different interrupts.
+
+allOf:
+  - $ref: /schemas/interrupt-controller/msi-controller.yaml#
+
+properties:
+  compatible:
+    const: nxp,s32n79-mru-msi
+
+  ranges: true
+
+  "#address-cells":
+    const: 1
+
+  "#size-cells":
+    const: 1
+
+  msi-controller: true
+
+  "#msi-cells":
+    const: 0
+
+patternProperties:
+  "^mailbox@[0-9a-f]+$":
+    type: object
+    description:
+      An MRU instance used as an MSI frame. The first mailbox of each
+      channel is an MSI vector.
+    $ref: /schemas/mailbox/nxp,s32n79-mru.yaml#
+    unevaluatedProperties: false
+
+    properties:
+      "#mbox-cells": false
+
+    required:
+      - interrupts
+
+required:
+  - compatible
+  - ranges
+  - "#address-cells"
+  - "#size-cells"
+  - msi-controller
+  - "#msi-cells"
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+
+    msi-controller@40a40000 {
+        compatible = "nxp,s32n79-mru-msi";
+        ranges = <0x0 0x40a40000 0x1100000>;
+        #address-cells = <1>;
+        #size-cells = <1>;
+        msi-controller;
+        #msi-cells = <0>;
+
+        mailbox@0 {
+            compatible = "nxp,s32n79-mru";
+            reg = <0x0 0x40000>;
+            interrupts = <GIC_SPI 705 IRQ_TYPE_LEVEL_HIGH>;
+            clocks = <&clks 0x10a>;
+            clock-names = "ipg";
+        };
+
+        mailbox@40000 {
+            compatible = "nxp,s32n79-mru";
+            reg = <0x40000 0x40000>;
+            interrupts = <GIC_SPI 706 IRQ_TYPE_LEVEL_HIGH>;
+            clocks = <&clks 0x10a>;
+            clock-names = "ipg";
+        };
+
+        mailbox@1000000 {
+            compatible = "nxp,s32n79-mru";
+            reg = <0x1000000 0x40000>;
+            interrupts = <GIC_SPI 735 IRQ_TYPE_LEVEL_HIGH>;
+            clocks = <&clks 0x12e>;
+            clock-names = "ipg";
+        };
+    };

-- 
2.43.0

