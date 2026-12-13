From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:52 +0530
Subject: [PATCH v2 01/12] dt-bindings: power: supply: Add MediaTek MT6375
 charger
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-mt6375-v2-1-622da5156ad6@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180652; l=1795;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=ZRvLOM9kHPOVVeB+3mz1OqsAzz189axSfcRCA5LlsAw=;
 b=01Ywyujv89RwJ4t/ggaCl/UWWGwL1aQuTNNQ9t1/nrRuuUhfIRyU4vKOeCOd3GAOIWhvGj1lF
 WL14IAcGW9sCqSTxjJbZ+CL+kktliT3pvA3SOg56f8ainOhROpU3SJb
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the binding of the switching battery charger of the MediaTek MT6375
SubPMIC, which also provides the USB OTG VBUS boost.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../power/supply/mediatek,mt6375-charger.yaml      | 47 ++++++++++++++++++++++
 1 file changed, 47 insertions(+)

diff --git a/Documentation/devicetree/bindings/power/supply/mediatek,mt6375-charger.yaml b/Documentation/devicetree/bindings/power/supply/mediatek,mt6375-charger.yaml
new file mode 100644
index 000000000000..cd192c587efd
--- /dev/null
+++ b/Documentation/devicetree/bindings/power/supply/mediatek,mt6375-charger.yaml
@@ -0,0 +1,47 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/power/supply/mediatek,mt6375-charger.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6375 battery charger
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  Switching battery charger of the MediaTek MT6375 SubPMIC, with a boost
+  supplying VBUS for USB OTG.
+
+allOf:
+  - $ref: power-supply.yaml#
+
+properties:
+  compatible:
+    const: mediatek,mt6375-charger
+
+  interrupts:
+    items:
+      - description: charger input power good
+      - description: charger input detached
+
+  interrupt-names:
+    items:
+      - const: pwr-rdy
+      - const: detach
+
+  monitored-battery: true
+
+  usb-otg-vbus-regulator:
+    type: object
+    description: OTG boost regulator supplying VBUS.
+    $ref: /schemas/regulator/regulator.yaml#
+    unevaluatedProperties: false
+
+required:
+  - compatible
+  - interrupts
+  - interrupt-names
+  - monitored-battery
+
+unevaluatedProperties: false

-- 
2.56.1

