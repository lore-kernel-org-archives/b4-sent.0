From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:54 +0530
Subject: [PATCH v2 03/12] dt-bindings: usb: Add MediaTek MT6375 Type-C port
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-mt6375-v2-3-622da5156ad6@yahoo.com>
References: <20261213-aries-mt6375-v2-0-622da5156ad6@yahoo.com>
In-Reply-To: <20261213-aries-mt6375-v2-0-622da5156ad6@yahoo.com>
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Chunfeng Yun <chunfeng.yun@mediatek.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, Lee Jones <lee@kernel.org>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Badhri Jagan Sridharan <badhri@google.com>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-usb@vger.kernel.org, 
 mfd@lists.linux.dev, linux-iio@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180652; l=2244;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=GssE/gNRULLqLzsxE/ekZ0QCUEU70wib+Ins0H/qs1M=;
 b=zo5CmcZxxLsFL1nrxjbcmmnLEPM4pNq3c4gK9v35dFCxyDN8ntV1U5w8yPHYHxCaoSgE4kpNc
 H6AJ1Tmla/rAS/I8hGsUax6CFkxR8i03pdeW2zDq+2bI40mlZ9UvyTy
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the binding of the USB Type-C and Power Delivery port controller of
the MediaTek MT6375 SubPMIC.

Its BC1.2 charger detector shares the USB2 data lines with the USB PHY,
which has to hand them over during the detection, so the PHY is
referenced from the port controller.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/usb/mediatek,mt6375-tcpc.yaml         | 66 ++++++++++++++++++++++
 1 file changed, 66 insertions(+)

diff --git a/Documentation/devicetree/bindings/usb/mediatek,mt6375-tcpc.yaml b/Documentation/devicetree/bindings/usb/mediatek,mt6375-tcpc.yaml
new file mode 100644
index 000000000000..94a3acb35e7d
--- /dev/null
+++ b/Documentation/devicetree/bindings/usb/mediatek,mt6375-tcpc.yaml
@@ -0,0 +1,66 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/usb/mediatek,mt6375-tcpc.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6375 USB Type-C port controller
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  TCPCI compliant USB Type-C and Power Delivery port controller of the
+  MediaTek MT6375 SubPMIC, with a BC1.2 charger detector on the USB2 data
+  lines.
+
+properties:
+  compatible:
+    const: mediatek,mt6375-tcpc
+
+  interrupts:
+    minItems: 1
+    items:
+      - description: Type-C and Power Delivery events
+      - description: BC1.2 charger detection done
+
+  interrupt-names:
+    minItems: 1
+    items:
+      - const: pd
+      - const: bc12-done
+
+  phys:
+    maxItems: 1
+    description:
+      USB2 PHY, which hands the data lines over to the BC1.2 detector
+      during charger detection.
+
+  phy-names:
+    const: usb2
+
+  connector:
+    type: object
+    $ref: /schemas/connector/usb-connector.yaml#
+    unevaluatedProperties: false
+
+dependentRequired:
+  phys: [ phy-names ]
+
+required:
+  - compatible
+  - interrupts
+  - interrupt-names
+  - connector
+
+if:
+  required:
+    - phys
+then:
+  properties:
+    interrupts:
+      minItems: 2
+    interrupt-names:
+      minItems: 2
+
+additionalProperties: false

-- 
2.56.1

