From: David Heidelberg <david@ixit.cz>
Date: Wed, 09 Dec 2026 02:15:50 +0100
Subject: [PATCH 01/10] dt-bindings: power: supply: Add Qualcomm Gen3 fuel
 gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-qcom-ported-fuel-gauge-v1-1-44e9c345ec53@ixit.cz>
References: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
In-Reply-To: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Richard Acayan <mailingradian@gmail.com>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>, linux-arm-msm@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=9621; i=david@ixit.cz;
 h=from:subject:message-id; bh=asHq/QYQy/uODdR7/bYFC+6PifS8+Hx0c0LOvi8lijA=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGKvRsLWk/8enBMHRFpUSHrlEOFxCHSFO1Sgqz
 4zvzZ2D/oyJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxir0QAKCRBgAj/E00kg
 csVND/9m7oyIwRctxxfLI+XG5KIkK0B0xV+rVfh0xwottiJBEznCPGW0x+L1MgvDkB//PCSb31Y
 ler8ZqeUb+/HirYkEERgHLSSRyXAT/VoctN14Xu7mRtjZZ5Zp3A4K24LhcayvezpjQYOZ0M1ZIr
 UyB81uNqVd8vZIeTuNw+IGgM7EFIQy+oOYrAFbRBAL+2PjwytUYP2eb+qdt3V4Isx63FGw720lg
 zsj5q2H4xUjRoxHb4HvP3k1M0ZAYdpNerNPOx3yL9KV61h4Ihp9gI+EFVbPw9AHEwLLgrLNpQb9
 BVus76P6PbG1t3NvUkauYnnihrUxbtjb23eX7v/8lim8AgTU4TAyeR2ufHmkJ4+RgincFTj61Jd
 8NZTFjLDAAYv+voIleWM4C/jhQvJHUaxfSoUCQHMK2aBsRE9ADvT++n5rjMQTvlfg4JEZ2Mirg7
 0+5MzS0hy1ckeMz84TFQBo3M7Y5hLN5AQnqWMY1pyWmxo1LmUp3eW0nOWHQ6h07NqpMQvnSSGCF
 +pyXK6JdmYDIh3XhT563Pw+uBm+e5FiJVvG8hUNUeoWIH/roSjjJ94NoI7qwAN95lIiCnqczbwT
 dBu98TcWbWmdj1WemlRy5H2Di1r4DbMrTPLNSpFdFQFbQpTQRYiyPhp5+Jd6j5UtiNIiF9Mg0Mo
 eN/TAo5SRQvBrbg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add device-tree binding schema for the Qualcomm 3rd generation fuel gauge
hardware found in PMI8998 and PM660 SPMI PMICs.

Describe all three core SPMI peripherals (BATT_SOC, BATT_INFO, MEM_IF),
the three direct-mapped SRAM DMA partitions on PMI8998 (DMA0-DMA2), all
16 hardware interrupts, the RRADC IIO channels (batt-id, plus die-temp on
PM660 for TSMC oscillator calibration), and optional board-specific
thermistor coefficient and current-sensing source properties.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 .../bindings/power/supply/qcom,pmi8998-fg.yaml     | 219 +++++++++++++++++++++
 MAINTAINERS                                        |   7 +
 2 files changed, 226 insertions(+)

diff --git a/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-fg.yaml b/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-fg.yaml
new file mode 100644
index 0000000000000..1e2f4562dd3e2
--- /dev/null
+++ b/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-fg.yaml
@@ -0,0 +1,219 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/power/supply/qcom,pmi8998-fg.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Qualcomm Gen3 SPMI PMIC Fuel Gauge
+
+maintainers:
+  - David Heidelberg <david@ixit.cz>
+
+description:
+  Qualcomm 3rd generation fuel gauge hardware found in PMI8998 and PM660
+  SPMI PMICs. It consists of battery state-of-charge (BATT_SOC), battery
+  information (BATT_INFO), and SRAM memory interface (MEM_IF) peripherals,
+  plus direct-mapped SRAM DMA partitions (DMA0-DMA2) on PMI8998.
+
+properties:
+  compatible:
+    enum:
+      - qcom,pmi8998-fg
+      - qcom,pm660-fg
+
+  reg:
+    minItems: 3
+    maxItems: 6
+
+  reg-names:
+    minItems: 3
+    maxItems: 6
+
+  interrupts:
+    items:
+      - description: State-of-charge algorithm cycle update
+      - description: First state-of-charge estimate ready
+      - description: Battery state-of-charge delta
+      - description: Monotonic state-of-charge delta
+      - description: Monotonic state-of-charge low threshold
+      - description: Monotonic state-of-charge empty threshold
+      - description: Monotonic state-of-charge high threshold
+      - description: Monotonic state-of-charge full threshold
+      - description: Predicted battery voltage delta
+      - description: Battery voltage low threshold
+      - description: Battery ESR delta
+      - description: Battery missing detection
+      - description: Battery temperature delta
+      - description: Interleaved memory access ready
+      - description: Memory interface exception
+      - description: Direct memory access grant
+
+  interrupt-names:
+    items:
+      - const: soc-update
+      - const: soc-ready
+      - const: bsoc-delta
+      - const: msoc-delta
+      - const: msoc-low
+      - const: msoc-empty
+      - const: msoc-high
+      - const: msoc-full
+      - const: vbatt-pred-delta
+      - const: vbatt-low
+      - const: esr-delta
+      - const: batt-missing
+      - const: batt-temp-delta
+      - const: ima-rdy
+      - const: mem-xcp
+      - const: dma-grant
+
+  io-channels:
+    minItems: 1
+    maxItems: 2
+
+  io-channel-names:
+    minItems: 1
+    maxItems: 2
+
+  qcom,battery-thermal-coefficients:
+    $ref: /schemas/types.yaml#/definitions/uint8-array
+    minItems: 3
+    maxItems: 3
+    description:
+      Three hardware coefficients (C1, C2, C3) characterizing the battery
+      pack NTC thermistor curve, programmed into BATT_INFO_THERM_C1..C3.
+      When omitted, the bootloader-configured values are preserved.
+
+  qcom,ibatt-sensing-source:
+    $ref: /schemas/types.yaml#/definitions/string
+    enum:
+      - batfet
+      - external-rsense
+      - batfet-smb
+    description:
+      Battery current sensing path configured in BATT_INFO_IBATT_SENSING_CFG:
+      "batfet" for single-charger BATFET sensing, "external-rsense" for an
+      external sense resistor, or "batfet-smb" for parallel SMB charger
+      sensing. When omitted, the bootloader-configured setting is preserved.
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - interrupts
+  - interrupt-names
+  - io-channels
+  - io-channel-names
+  - monitored-battery
+
+allOf:
+  - $ref: /schemas/power/supply/power-supply.yaml#
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pmi8998-fg
+    then:
+      properties:
+        reg:
+          items:
+            - description: FG_BATT_SOC peripheral base
+            - description: FG_BATT_INFO peripheral base
+            - description: FG_MEM_IF peripheral base
+            - description: FG_DMA0 SRAM system partition base
+            - description: FG_DMA1 SRAM battery profile partition base
+            - description: FG_DMA2 SRAM scratchpad partition base
+        reg-names:
+          items:
+            - const: batt-soc
+            - const: batt-info
+            - const: mem-if
+            - const: dma0
+            - const: dma1
+            - const: dma2
+        io-channels:
+          items:
+            - description: RRADC battery ID resistance channel
+        io-channel-names:
+          items:
+            - const: batt-id
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,pm660-fg
+    then:
+      properties:
+        reg:
+          items:
+            - description: FG_BATT_SOC peripheral base
+            - description: FG_BATT_INFO peripheral base
+            - description: FG_MEM_IF peripheral base
+        reg-names:
+          items:
+            - const: batt-soc
+            - const: batt-info
+            - const: mem-if
+        io-channels:
+          items:
+            - description: RRADC battery ID resistance channel
+            - description: RRADC PMIC die temperature channel for oscillator calibration
+        io-channel-names:
+          items:
+            - const: batt-id
+            - const: die-temp
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/irq.h>
+
+    battery: battery {
+        compatible = "simple-battery";
+        charge-full-design-microamp-hours = <4000000>;
+        voltage-min-design-microvolt = <3400000>;
+        voltage-max-design-microvolt = <4400000>;
+    };
+
+    pmic {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        fuel-gauge@4000 {
+            compatible = "qcom,pmi8998-fg";
+            reg = <0x4000>, <0x4100>, <0x4400>, <0x4800>, <0x4900>, <0x4a00>;
+            reg-names = "batt-soc", "batt-info", "mem-if", "dma0", "dma1", "dma2";
+
+            interrupts = <0x2 0x40 0x0 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x40 0x1 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x40 0x2 IRQ_TYPE_EDGE_RISING>,
+                         <0x2 0x40 0x3 IRQ_TYPE_EDGE_RISING>,
+                         <0x2 0x40 0x4 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x40 0x5 IRQ_TYPE_EDGE_RISING>,
+                         <0x2 0x40 0x6 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x40 0x7 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x41 0x0 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x41 0x1 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x41 0x2 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x41 0x3 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x41 0x6 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x44 0x0 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x44 0x1 IRQ_TYPE_EDGE_BOTH>,
+                         <0x2 0x44 0x2 IRQ_TYPE_EDGE_RISING>;
+            interrupt-names = "soc-update", "soc-ready", "bsoc-delta", "msoc-delta",
+                              "msoc-low", "msoc-empty", "msoc-high", "msoc-full",
+                              "vbatt-pred-delta", "vbatt-low", "esr-delta",
+                              "batt-missing", "batt-temp-delta",
+                              "ima-rdy", "mem-xcp", "dma-grant";
+
+            io-channels = <&pmi8998_rradc 0>;
+            io-channel-names = "batt-id";
+
+            monitored-battery = <&battery>;
+            power-supplies = <&pmi8998_charger>;
+
+            qcom,battery-thermal-coefficients = [9d 50 ff];
+            qcom,ibatt-sensing-source = "batfet";
+        };
+    };
diff --git a/MAINTAINERS b/MAINTAINERS
index 4ce4a9725d01b..62ab4db33cbe7 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -23385,16 +23385,23 @@ M:	Srinivas Kandagatla <srini@kernel.org>
 R:	Ekansh Gupta <ekansh.gupta@oss.qualcomm.com>
 L:	linux-arm-msm@vger.kernel.org
 L:	dri-devel@lists.freedesktop.org
 S:	Maintained
 F:	Documentation/devicetree/bindings/misc/qcom,fastrpc.yaml
 F:	drivers/misc/fastrpc.c
 F:	include/uapi/misc/fastrpc.h
 
+QUALCOMM GEN3 FUEL GAUGE DRIVER
+M:	David Heidelberg <david@ixit.cz>
+L:	linux-arm-msm@vger.kernel.org
+L:	linux-pm@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/power/supply/qcom,pmi8998-fg.yaml
+
 QUALCOMM HAMOA EMBEDDED CONTROLLER DRIVER
 M:	Anvesh Jain P <anvesh.p@oss.qualcomm.com>
 M:	Sibi Sankar <sibi.sankar@oss.qualcomm.com>
 L:	linux-arm-msm@vger.kernel.org
 S:	Maintained
 F:	Documentation/devicetree/bindings/embedded-controller/qcom,hamoa-crd-ec.yaml
 F:	drivers/platform/arm64/qcom-hamoa-ec.c
 

-- 
2.55.0

