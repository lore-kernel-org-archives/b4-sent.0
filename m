From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:55 +0530
Subject: [PATCH v2 04/12] dt-bindings: mfd: Add MediaTek MT6375 SubPMIC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-mt6375-v2-4-622da5156ad6@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180652; l=6546;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=zbmYLrpLocy9NJEVVa7olK1IT8MWhC71QiKqfBxidr4=;
 b=lmSJL/uW9dQH7lTatZBKtRL5szoB34hnbi7mu7lnKXbGo+QFFwr2/y+6GRGQ1IoVGy4K0OEqM
 pcpq82IAtb1CeWqCMNwz7FeXWgH9oNY+LFF9nNwrPzz4a/RMuAwYpSv
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MediaTek MT6375 is an I2C power management IC for single cell
battery devices, with a battery charger, a fuel gauge, a USB Type-C port
controller and an ADC, found e.g. on the OnePlus Pad (MT6983).

Add its binding, with the ADC described inline as it has no properties
of its own, and the header with the ADC channel numbers.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../devicetree/bindings/mfd/mediatek,mt6375.yaml   | 148 +++++++++++++++++++++
 include/dt-bindings/iio/adc/mediatek,mt6375-adc.h  |  25 ++++
 2 files changed, 173 insertions(+)

diff --git a/Documentation/devicetree/bindings/mfd/mediatek,mt6375.yaml b/Documentation/devicetree/bindings/mfd/mediatek,mt6375.yaml
new file mode 100644
index 000000000000..fe35df90ac02
--- /dev/null
+++ b/Documentation/devicetree/bindings/mfd/mediatek,mt6375.yaml
@@ -0,0 +1,148 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/mfd/mediatek,mt6375.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6375 SubPMIC
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  The MT6375 is an I2C power management IC for single cell battery devices,
+  with a switching battery charger and its USB OTG boost, a coulomb counter
+  fuel gauge, a USB Type-C and Power Delivery port controller with BC1.2
+  charger detection, and an ADC monitoring the system.
+
+properties:
+  compatible:
+    const: mediatek,mt6375
+
+  reg:
+    maxItems: 1
+
+  interrupts:
+    maxItems: 1
+
+  interrupt-controller: true
+
+  "#interrupt-cells":
+    const: 1
+
+  wakeup-source: true
+
+  adc:
+    type: object
+    additionalProperties: false
+    description:
+      ADC monitoring the battery, charger input, system and USB Type-C
+      voltages and currents, and the battery and die temperatures. The
+      channel numbers are in dt-bindings/iio/adc/mediatek,mt6375-adc.h.
+
+    properties:
+      compatible:
+        const: mediatek,mt6375-adc
+
+      "#io-channel-cells":
+        const: 1
+
+    required:
+      - compatible
+      - "#io-channel-cells"
+
+  charger:
+    type: object
+    $ref: /schemas/power/supply/mediatek,mt6375-charger.yaml#
+
+  gauge:
+    type: object
+    $ref: /schemas/power/supply/mediatek,mt6375-gauge.yaml#
+
+  tcpc:
+    type: object
+    $ref: /schemas/usb/mediatek,mt6375-tcpc.yaml#
+
+required:
+  - compatible
+  - reg
+  - interrupts
+  - interrupt-controller
+  - "#interrupt-cells"
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/iio/adc/mediatek,mt6375-adc.h>
+    #include <dt-bindings/interrupt-controller/irq.h>
+    #include <dt-bindings/phy/phy.h>
+    #include <dt-bindings/usb/pd.h>
+
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        pmic@34 {
+            compatible = "mediatek,mt6375";
+            reg = <0x34>;
+            interrupts-extended = <&pio 66 IRQ_TYPE_LEVEL_LOW>;
+            interrupt-controller;
+            #interrupt-cells = <1>;
+            wakeup-source;
+
+            mt6375_adc: adc {
+                compatible = "mediatek,mt6375-adc";
+                #io-channel-cells = <1>;
+            };
+
+            charger {
+                compatible = "mediatek,mt6375-charger";
+                interrupts = <0>, <1>;
+                interrupt-names = "pwr-rdy", "detach";
+                monitored-battery = <&battery>;
+
+                mt6375_otg_vbus: usb-otg-vbus-regulator {
+                    regulator-name = "usb-otg-vbus";
+                    regulator-min-microvolt = <5000000>;
+                    regulator-max-microvolt = <5000000>;
+                    regulator-min-microamp = <500000>;
+                    regulator-max-microamp = <500000>;
+                };
+            };
+
+            gauge {
+                compatible = "mediatek,mt6375-gauge";
+                io-channels = <&mt6375_adc MT6375_ADC_VBAT>,
+                              <&mt6375_adc MT6375_ADC_BATON>,
+                              <&mt6375_adc MT6375_ADC_BIF_VREF>;
+                io-channel-names = "vbat", "baton", "bif-vref";
+                monitored-battery = <&battery>;
+                shunt-resistor-micro-ohms = <2000>;
+                mediatek,thermistor-pullup-ohms = <12000>;
+                mediatek,thermistor-parallel-ohms = <24000>;
+                mediatek,thermistor-resistance-table =
+                    <(-200) 68237>, <0 27219>, <250 10000>, <500 4161>;
+            };
+
+            tcpc {
+                compatible = "mediatek,mt6375-tcpc";
+                interrupts = <120>, <31>;
+                interrupt-names = "pd", "bc12-done";
+                phys = <&u2port0 PHY_TYPE_USB2>;
+                phy-names = "usb2";
+
+                connector {
+                    compatible = "usb-c-connector";
+                    label = "USB-C";
+                    data-role = "dual";
+                    power-role = "dual";
+                    try-power-role = "sink";
+                    source-pdos = <PDO_FIXED(5000, 500, PDO_FIXED_USB_COMM)>;
+                    sink-pdos = <PDO_FIXED(5000, 2000, PDO_FIXED_USB_COMM)>;
+                    op-sink-microwatt = <10000000>;
+                    vbus-supply = <&mt6375_otg_vbus>;
+                };
+            };
+        };
+    };
diff --git a/include/dt-bindings/iio/adc/mediatek,mt6375-adc.h b/include/dt-bindings/iio/adc/mediatek,mt6375-adc.h
new file mode 100644
index 000000000000..47c4690558d2
--- /dev/null
+++ b/include/dt-bindings/iio/adc/mediatek,mt6375-adc.h
@@ -0,0 +1,25 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+
+#ifndef _DT_BINDINGS_IIO_ADC_MEDIATEK_MT6375_ADC_H
+#define _DT_BINDINGS_IIO_ADC_MEDIATEK_MT6375_ADC_H
+
+#define MT6375_ADC_VBATMON	0
+#define MT6375_ADC_CHGVIN	1
+#define MT6375_ADC_USBDP	2
+#define MT6375_ADC_VSYS		3
+#define MT6375_ADC_VBAT		4
+#define MT6375_ADC_IBUS		5
+#define MT6375_ADC_IBAT		6
+#define MT6375_ADC_USBDM	7
+#define MT6375_ADC_TEMPJC	8
+#define MT6375_ADC_VREFTS	9
+#define MT6375_ADC_TS		10
+#define MT6375_ADC_PDVBUS	11
+#define MT6375_ADC_CC1		12
+#define MT6375_ADC_CC2		13
+#define MT6375_ADC_SBU1		14
+#define MT6375_ADC_SBU2		15
+#define MT6375_ADC_BATON		17
+#define MT6375_ADC_BIF_VREF	18
+
+#endif

-- 
2.56.1

