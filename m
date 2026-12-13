From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:53 +0530
Subject: [PATCH v2 02/12] dt-bindings: power: supply: Add MediaTek MT6375
 fuel gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-mt6375-v2-2-622da5156ad6@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180652; l=4154;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=up5BJvftLAm5nRIdlRQc3eZK0VdggovVyms096Ko2y8=;
 b=RpzJp1kXJbcOF00WRL70uVFd6ENRHZuOfaznw9eA0a71ZcaVXT3gTf8xP4Y1FcjsYZ1Zi66ar
 P2UEXlQZyRiBGkuTtEMpUq9busl1UB5lTa7z+kR0bvcUFt0gtL1RBmQ
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the binding of the fuel gauge of the MediaTek MT6375 SubPMIC.

It counts the battery charge through a shunt resistor, and reads the
battery voltage and NTC thermistor with the MT6375 ADC. Boards can
calibrate the current measurement, and describe the NTC with its bias
resistors and its resistance curve, as the vendor does.

The state of charge can be kept in an NVMEM cell across reboots, as the
gauge only knows the charge that flowed since it was last cleared.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../power/supply/mediatek,mt6375-gauge.yaml        | 106 +++++++++++++++++++++
 1 file changed, 106 insertions(+)

diff --git a/Documentation/devicetree/bindings/power/supply/mediatek,mt6375-gauge.yaml b/Documentation/devicetree/bindings/power/supply/mediatek,mt6375-gauge.yaml
new file mode 100644
index 000000000000..b7f2f1adea7a
--- /dev/null
+++ b/Documentation/devicetree/bindings/power/supply/mediatek,mt6375-gauge.yaml
@@ -0,0 +1,106 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/power/supply/mediatek,mt6375-gauge.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6375 fuel gauge
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  Coulomb counter fuel gauge of the MediaTek MT6375 SubPMIC. It measures
+  the battery current through a shunt resistor, and the battery voltage and
+  NTC thermistor with the MT6375 ADC.
+
+allOf:
+  - $ref: power-supply.yaml#
+
+properties:
+  compatible:
+    const: mediatek,mt6375-gauge
+
+  io-channels:
+    items:
+      - description: battery voltage
+      - description: battery NTC thermistor voltage
+      - description: reference voltage of the battery NTC thermistor
+
+  io-channel-names:
+    items:
+      - const: vbat
+      - const: baton
+      - const: bif-vref
+
+  monitored-battery: true
+
+  shunt-resistor-micro-ohms:
+    description:
+      Resistance of the battery current sense resistor, when it differs from
+      the one the bootloader set the gauge gain for.
+    maximum: 100000
+
+  mediatek,current-calibration-permille:
+    $ref: /schemas/types.yaml#/definitions/uint32
+    description:
+      Board specific scaling of the measured battery current, in units of
+      1/1000.
+    minimum: 500
+    maximum: 1500
+    default: 1000
+
+  nvmem-cells:
+    maxItems: 1
+    description:
+      Battery state of charge in percent, kept across reboots in memory that
+      survives them.
+
+  nvmem-cell-names:
+    const: state-of-charge
+
+  mediatek,thermistor-pullup-ohms:
+    description: Pull-up resistor from the reference voltage to the NTC.
+    minimum: 1
+
+  mediatek,thermistor-parallel-ohms:
+    description: Resistor in parallel with the NTC.
+    minimum: 1
+
+  mediatek,thermistor-ground-micro-ohms:
+    description:
+      Resistance of the ground return between the NTC and the gauge, which
+      the gauge subtracts from the measured NTC resistance.
+
+  mediatek,thermistor-resistance-table:
+    $ref: /schemas/types.yaml#/definitions/int32-matrix
+    description:
+      Battery NTC resistance curve, as pairs of a temperature in 1/10 degree
+      Celsius and the NTC resistance in ohms at that temperature, in
+      ascending order of temperature.
+    minItems: 2
+    items:
+      items:
+        - description: temperature in 1/10 degree Celsius
+        - description: resistance in ohms
+          minimum: 1
+
+required:
+  - compatible
+  - io-channels
+  - io-channel-names
+  - monitored-battery
+
+dependentRequired:
+  nvmem-cells:
+    - nvmem-cell-names
+  mediatek,thermistor-resistance-table:
+    - mediatek,thermistor-pullup-ohms
+  mediatek,thermistor-pullup-ohms:
+    - mediatek,thermistor-resistance-table
+  mediatek,thermistor-parallel-ohms:
+    - mediatek,thermistor-resistance-table
+  mediatek,thermistor-ground-micro-ohms:
+    - mediatek,thermistor-resistance-table
+
+unevaluatedProperties: false

-- 
2.56.1

