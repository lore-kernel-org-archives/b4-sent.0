From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Date: Thu, 10 Dec 2026 13:56:45 +0200
Subject: [PATCH v2 1/7] dt-bindings: mailbox: Add NXP S32N79 MRU
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-s32n79-mru-msi-v2-1-1a6a67d990c8@oss.nxp.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903817; l=3204;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=wdg6eTLQwI1o+ZxVU20/y0Sa0GJbyQNSYKpfcDScPW4=;
 b=BoBbdsK7V+3wZTKbK5hk1ltEC1bTH3dZ6nd3/baueWS6S0chgfgTU/pxFl2nyxpXyC2e/PyPr
 liQktufTA6jAZJV6QneWaYt9JIsgJ9d6L+/CjNt2pH2lKv7j35x/eaZ
X-Developer-Key: i=ghennadi.procopciuc@oss.nxp.com; a=ed25519;
 pk=hNLk4ZpONFOVJg3NdDWRU2LtaL+HBg4W2I1KU0+XBmo=
X-Endpoint-Received: by B4 Relay for ghennadi.procopciuc@oss.nxp.com/20261113 with auth_id=1509
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the binding for the Message Receive Unit (MRU) of the NXP S32N79 SoC.

An MRU instance has three channels with six mailboxes each. Other bus
masters write messages to the mailboxes, and a write to an enabled
mailbox raises the interrupt of the channel. The interrupt lines of an
instance are ORed into one interrupt.

An instance is used either as a mailbox controller, which needs the
property #mbox-cells, or as an MSI frame under the MRU MSI controller
node. The interrupt is optional, because an instance that is only written
to does not raise it. The register interface clock is required in every
node.

Co-developed-by: Georgiana Ortila <georgiana.ortila@nxp.com>
Signed-off-by: Georgiana Ortila <georgiana.ortila@nxp.com>
Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
 .../bindings/mailbox/nxp,s32n79-mru.yaml           | 70 ++++++++++++++++++++++
 1 file changed, 70 insertions(+)

diff --git a/Documentation/devicetree/bindings/mailbox/nxp,s32n79-mru.yaml b/Documentation/devicetree/bindings/mailbox/nxp,s32n79-mru.yaml
new file mode 100644
index 000000000000..8ab3c912ec4d
--- /dev/null
+++ b/Documentation/devicetree/bindings/mailbox/nxp,s32n79-mru.yaml
@@ -0,0 +1,70 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/mailbox/nxp,s32n79-mru.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: NXP S32N79 Message Receive Unit (MRU)
+
+maintainers:
+  - Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
+
+description: |
+  The Message Receive Unit (MRU) receives messages that other bus masters
+  write to its mailboxes. An MRU instance has three channels with six
+  mailboxes each. A write to an enabled mailbox sets its status bit and
+  raises the interrupt of the channel. The interrupt lines of an instance
+  are ORed into one interrupt.
+
+  The register space starts with a 64 KiB page that holds the channel
+  controls, followed by one 64 KiB page per channel with the mailboxes of
+  that channel.
+
+  An MRU instance is used either as a mailbox controller or, as a child of
+  an nxp,s32n79-mru-msi node, as an MSI frame.
+
+properties:
+  compatible:
+    const: nxp,s32n79-mru
+
+  reg:
+    maxItems: 1
+
+  interrupts:
+    maxItems: 1
+
+  clocks:
+    maxItems: 1
+
+  clock-names:
+    const: ipg
+
+  "#mbox-cells":
+    const: 3
+    description: |
+      Present when the MRU is used as a mailbox controller.
+        - cell 0: channel (0-2)
+        - cell 1: mailbox within the channel (0-5)
+        - cell 2: direction, 0 to write to the mailbox, 1 to receive the
+          messages written to it
+
+required:
+  - compatible
+  - reg
+  - clocks
+  - clock-names
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+
+    mailbox@40b00000 {
+        compatible = "nxp,s32n79-mru";
+        reg = <0x40b00000 0x40000>;
+        interrupts = <GIC_SPI 708 IRQ_TYPE_LEVEL_HIGH>;
+        clocks = <&clks 0x10a>;
+        clock-names = "ipg";
+        #mbox-cells = <3>;
+    };

-- 
2.43.0

