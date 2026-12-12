From: Shashwath <shashwath.manjunath@gmail.com>
Date: Sat, 12 Dec 2026 10:01:20 -0800
Subject: [PATCH 1/3] dt-bindings: apple: Add S5L8940X (A5) and iPhone 4S
 device bindings
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-n94ap-dts-v1-1-77da2825c743@gmail.com>
References: <20261212-b4-n94ap-dts-v1-0-77da2825c743@gmail.com>
In-Reply-To: <20261212-b4-n94ap-dts-v1-0-77da2825c743@gmail.com>
To: krzk+dt@kernel.org, conor+dt@kernel.org, robh@kernel.org
Cc: Shashwath <shashwath.manjunath@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797098486; l=16104;
 i=shashwath.manjunath@gmail.com; s=20261212; h=from:subject:message-id;
 bh=6GM7Uy4m85Q0A5jIB8NN8FFhhPdj0YT+r32rPcd1Crc=;
 b=s0SfpzzVHUpAVoeGbNicH8f42pdpMZCvUlmRgEwh43ZBKcUSvn79yZGarr1NJPQzxH6Gayepl
 iSVjxlnfOxnDTi+f/yBRUD46as7xc2kBV7C6iUlf/oPAJ8LK68uiSbL
X-Developer-Key: i=shashwath.manjunath@gmail.com; a=ed25519;
 pk=OqQm/YEIYLuONoRtwHHf3VSE6Jg4wn21ww0OWzg6Wgg=
X-Endpoint-Received: by B4 Relay for shashwath.manjunath@gmail.com/20261212 with auth_id=1852
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: Shashwath <shashwath.manjunath@gmail.com>
---
 .../devicetree/bindings/arm/apple,s5l8940x.yaml    | 23 +++++++++
 .../clock/apple,s5l8940x-pmgr-clk-gate.yaml        | 20 ++++++++
 .../bindings/display/apple,s5l8940x-clcd.yaml      | 20 ++++++++
 .../bindings/gpu/apple,s5l8940x-sgx.yaml           | 20 ++++++++
 .../bindings/i2c/apple,s5l8940x-i2c.yaml           | 20 ++++++++
 .../input/touchscreen/apple,z2-multitouch.yaml     | 20 ++++++++
 .../bindings/interrupt-controller/apple,aic1.yaml  | 57 ++++++++++++++++++++++
 .../devicetree/bindings/mfd/apple,pmu-d1881.yaml   | 22 +++++++++
 .../bindings/mtd/apple,s5l8940x-fmi.yaml           | 20 ++++++++
 .../bindings/phy/apple,s5l8940x-otgphy.yaml        | 20 ++++++++
 .../bindings/pinctrl/apple,s5l8940x-gpio.yaml      | 20 ++++++++
 .../power/supply/apple,s5l8940x-hdq-battery.yaml   | 20 ++++++++
 .../devicetree/bindings/serial/apple,s5l-uart.yaml | 21 ++++++++
 .../bindings/soc/apple/apple,s5l8940x-pmgr.yaml    | 20 ++++++++
 .../bindings/spi/apple,s5l8940x-spi.yaml           | 20 ++++++++
 .../bindings/timer/apple,s5l8940x-wdt-timer.yaml   | 20 ++++++++
 .../bindings/usb/apple,s5l8940x-dwc2.yaml          | 20 ++++++++
 .../bindings/usb/apple,s5l8940x-ehci.yaml          | 20 ++++++++
 18 files changed, 403 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/apple,s5l8940x.yaml b/Documentation/devicetree/bindings/arm/apple,s5l8940x.yaml
new file mode 100644
index 000000000..6ed26ef39
--- /dev/null
+++ b/Documentation/devicetree/bindings/arm/apple,s5l8940x.yaml
@@ -0,0 +1,23 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/arm/apple,s5l8940x.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X (A5) SoC and Boards
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,n94ap
+      - apple,s5l8940x
+      - apple,arm
+      - apple,pmgr-core
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/clock/apple,s5l8940x-pmgr-clk-gate.yaml b/Documentation/devicetree/bindings/clock/apple,s5l8940x-pmgr-clk-gate.yaml
new file mode 100644
index 000000000..fdec88ee8
--- /dev/null
+++ b/Documentation/devicetree/bindings/clock/apple,s5l8940x-pmgr-clk-gate.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/clock/apple,s5l8940x-pmgr-clk-gate.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X PMGR Clock Gate
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-pmgr-clk-gate
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/display/apple,s5l8940x-clcd.yaml b/Documentation/devicetree/bindings/display/apple,s5l8940x-clcd.yaml
new file mode 100644
index 000000000..3e3a801f0
--- /dev/null
+++ b/Documentation/devicetree/bindings/display/apple,s5l8940x-clcd.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/display/apple,s5l8940x-clcd.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X CLCD Display Controller
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-clcd
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/gpu/apple,s5l8940x-sgx.yaml b/Documentation/devicetree/bindings/gpu/apple,s5l8940x-sgx.yaml
new file mode 100644
index 000000000..c7c51d54f
--- /dev/null
+++ b/Documentation/devicetree/bindings/gpu/apple,s5l8940x-sgx.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/gpu/apple,s5l8940x-sgx.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X PowerVR SGX543MP2 GPU
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-sgx
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/i2c/apple,s5l8940x-i2c.yaml b/Documentation/devicetree/bindings/i2c/apple,s5l8940x-i2c.yaml
new file mode 100644
index 000000000..bc7f6c10c
--- /dev/null
+++ b/Documentation/devicetree/bindings/i2c/apple,s5l8940x-i2c.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/i2c/apple,s5l8940x-i2c.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X I2C Controller
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-i2c
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/input/touchscreen/apple,z2-multitouch.yaml b/Documentation/devicetree/bindings/input/touchscreen/apple,z2-multitouch.yaml
new file mode 100644
index 000000000..60c49abd2
--- /dev/null
+++ b/Documentation/devicetree/bindings/input/touchscreen/apple,z2-multitouch.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/input/touchscreen/apple,z2-multitouch.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple Z2 Multitouch Digitizer
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,z2-multitouch
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml b/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml
new file mode 100644
index 000000000..e31081de6
--- /dev/null
+++ b/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml
@@ -0,0 +1,57 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/interrupt-controller/apple,aic1.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple Interrupt Controller revision 1 (apple,aic1)
+
+description: |
+  The first-generation Apple Interrupt Controller used on 32-bit S5L SoCs
+  (Apple A4 through A6X). Found at 0x3f200000 on S5L894x.
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    const: apple,aic1
+
+  reg:
+    maxItems: 1
+
+  interrupt-controller: true
+
+  "#interrupt-cells":
+    const: 1
+    description: Single cell is the hardware IRQ index.
+
+  apple,main-cpus:
+    $ref: /schemas/types.yaml#/definitions/uint32
+    description: Number of CPU targets wired to the controller.
+
+  "#address-cells":
+    const: 0
+
+required:
+  - compatible
+  - reg
+  - interrupt-controller
+  - "#interrupt-cells"
+
+additionalProperties: false
+
+examples:
+  - |
+    soc {
+        #address-cells = <1>;
+        #size-cells = <1>;
+
+        aic: interrupt-controller@f200000 {
+            compatible = "apple,aic1";
+            reg = <0xf200000 0x10000>;
+            interrupt-controller;
+            #interrupt-cells = <1>;
+            apple,main-cpus = <2>;
+        };
+    };
diff --git a/Documentation/devicetree/bindings/mfd/apple,pmu-d1881.yaml b/Documentation/devicetree/bindings/mfd/apple,pmu-d1881.yaml
new file mode 100644
index 000000000..1933a8a88
--- /dev/null
+++ b/Documentation/devicetree/bindings/mfd/apple,pmu-d1881.yaml
@@ -0,0 +1,22 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/mfd/apple,pmu-d1881.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple Dialog D1881 PMU
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,pmu-d1881
+      - apple,pmu-d1881-charger
+      - apple,pmu-pwrsw
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/mtd/apple,s5l8940x-fmi.yaml b/Documentation/devicetree/bindings/mtd/apple,s5l8940x-fmi.yaml
new file mode 100644
index 000000000..dc2493f16
--- /dev/null
+++ b/Documentation/devicetree/bindings/mtd/apple,s5l8940x-fmi.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/mtd/apple,s5l8940x-fmi.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X H2FMI NAND Controller
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-fmi
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/phy/apple,s5l8940x-otgphy.yaml b/Documentation/devicetree/bindings/phy/apple,s5l8940x-otgphy.yaml
new file mode 100644
index 000000000..887d27aed
--- /dev/null
+++ b/Documentation/devicetree/bindings/phy/apple,s5l8940x-otgphy.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/phy/apple,s5l8940x-otgphy.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X USB OTG PHY
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-otgphy
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/pinctrl/apple,s5l8940x-gpio.yaml b/Documentation/devicetree/bindings/pinctrl/apple,s5l8940x-gpio.yaml
new file mode 100644
index 000000000..8a98c00cf
--- /dev/null
+++ b/Documentation/devicetree/bindings/pinctrl/apple,s5l8940x-gpio.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/pinctrl/apple,s5l8940x-gpio.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X GPIO Controller
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-gpio
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/power/supply/apple,s5l8940x-hdq-battery.yaml b/Documentation/devicetree/bindings/power/supply/apple,s5l8940x-hdq-battery.yaml
new file mode 100644
index 000000000..7bdca540e
--- /dev/null
+++ b/Documentation/devicetree/bindings/power/supply/apple,s5l8940x-hdq-battery.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/power/supply/apple,s5l8940x-hdq-battery.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X HDQ Battery Gas Gauge
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-hdq-battery
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/serial/apple,s5l-uart.yaml b/Documentation/devicetree/bindings/serial/apple,s5l-uart.yaml
new file mode 100644
index 000000000..12b8e9f46
--- /dev/null
+++ b/Documentation/devicetree/bindings/serial/apple,s5l-uart.yaml
@@ -0,0 +1,21 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/serial/apple,s5l-uart.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L UART Controller
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-uart
+      - apple,s5l-uart
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/soc/apple/apple,s5l8940x-pmgr.yaml b/Documentation/devicetree/bindings/soc/apple/apple,s5l8940x-pmgr.yaml
new file mode 100644
index 000000000..d6e021a7a
--- /dev/null
+++ b/Documentation/devicetree/bindings/soc/apple/apple,s5l8940x-pmgr.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/soc/apple/apple,s5l8940x-pmgr.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X Power Management Controller
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-pmgr
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/spi/apple,s5l8940x-spi.yaml b/Documentation/devicetree/bindings/spi/apple,s5l8940x-spi.yaml
new file mode 100644
index 000000000..0691cd46a
--- /dev/null
+++ b/Documentation/devicetree/bindings/spi/apple,s5l8940x-spi.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/spi/apple,s5l8940x-spi.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X SPI Controller
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-spi
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/timer/apple,s5l8940x-wdt-timer.yaml b/Documentation/devicetree/bindings/timer/apple,s5l8940x-wdt-timer.yaml
new file mode 100644
index 000000000..f6350f870
--- /dev/null
+++ b/Documentation/devicetree/bindings/timer/apple,s5l8940x-wdt-timer.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/timer/apple,s5l8940x-wdt-timer.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X Watchdog Timer
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-wdt-timer
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/usb/apple,s5l8940x-dwc2.yaml b/Documentation/devicetree/bindings/usb/apple,s5l8940x-dwc2.yaml
new file mode 100644
index 000000000..a1531975c
--- /dev/null
+++ b/Documentation/devicetree/bindings/usb/apple,s5l8940x-dwc2.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/usb/apple,s5l8940x-dwc2.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X DWC2 USB OTG Controller
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-dwc2
+
+required:
+  - compatible
+
+additionalProperties: true
diff --git a/Documentation/devicetree/bindings/usb/apple,s5l8940x-ehci.yaml b/Documentation/devicetree/bindings/usb/apple,s5l8940x-ehci.yaml
new file mode 100644
index 000000000..171c109e2
--- /dev/null
+++ b/Documentation/devicetree/bindings/usb/apple,s5l8940x-ehci.yaml
@@ -0,0 +1,20 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/usb/apple,s5l8940x-ehci.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Apple S5L8940X EHCI/HSIC Controller
+
+maintainers:
+  - Shashwath <shashwath.manjunath@gmail.com>
+
+properties:
+  compatible:
+    enum:
+      - apple,s5l8940x-ehci
+
+required:
+  - compatible
+
+additionalProperties: true

-- 
Git-157)

