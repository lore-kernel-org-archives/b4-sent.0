From: Alexander Sowarka <alexander.sowarka@linaro.org>
Date: Thu, 10 Dec 2026 12:57:48 -0300
Subject: [PATCH 1/2] dt-bindings: usb: Add JMicron JMS581 USB storage
 bridge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-add-jms581-dev-v1-1-26c6d085c2b0@linaro.org>
References: <20261210-add-jms581-dev-v1-0-26c6d085c2b0@linaro.org>
In-Reply-To: <20261210-add-jms581-dev-v1-0-26c6d085c2b0@linaro.org>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Matthias Kaehlcke <mka@chromium.org>
Cc: linux-usb@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Alexander Sowarka <alexander.sowarka@linaro.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796918289; l=2023;
 i=alexander.sowarka@linaro.org; s=20261210; h=from:subject:message-id;
 bh=NLmCQG7YghX/A/K6Rv0Ea1Hmjs6lj6BGrhYif9YZ4co=;
 b=yjNyYi37tPwCCRbVjAlKxKOHX0+CJyrn2T4EeoQ+UKPOT9FW/sy2C6QODFl0cClCPAptmvFE6
 m2A+HETzqTxC+4/r3pHBpsuEmHrCJjA/xwRnq/72gtv+rEr4/Fjtw5g
X-Developer-Key: i=alexander.sowarka@linaro.org; a=ed25519;
 pk=oSYh11wid4qEzMbs6O8yuMq1qKM1+nALtONn8UHAEbA=
X-Endpoint-Received: by B4 Relay for alexander.sowarka@linaro.org/20261210 with auth_id=1826
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Device Tree binding support for the JMicron JMS581, an onboard
USB 3.2 Gen2x1 to SD/SD Express/SDUC bridge with a single vdd
supply and a reset GPIO.

Signed-off-by: Alexander Sowarka <alexander.sowarka@linaro.org>
---
 .../devicetree/bindings/usb/jmicron,jms581.yaml    | 55 ++++++++++++++++++++++
 1 file changed, 55 insertions(+)

diff --git a/Documentation/devicetree/bindings/usb/jmicron,jms581.yaml b/Documentation/devicetree/bindings/usb/jmicron,jms581.yaml
new file mode 100644
index 000000000000..85c65859d737
--- /dev/null
+++ b/Documentation/devicetree/bindings/usb/jmicron,jms581.yaml
@@ -0,0 +1,55 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/usb/jmicron,jms581.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: JMicron JMS581 USB to SD Express / SATA / PCIe bridge
+
+maintainers:
+  - Alexander Sowarka <alexander.sowarka@linaro.org>
+
+description:
+  The JMicron JMS581 is a USB 3.2 Gen2x1 device controller bridging to an
+  SD Express (SD 7.x) card slot, SATA or PCIe storage. When it is soldered
+  to a board and wired to a USB host port, its reset and supply can be
+  described so that the bridge is only released from reset once the host
+  controller is running.
+
+allOf:
+  - $ref: usb-device.yaml#
+
+properties:
+  compatible:
+    const: usb152d,581
+
+  reg: true
+
+  reset-gpios:
+    description: GPIO connected to the active-low RST# input.
+    maxItems: 1
+
+  vdd-supply:
+    description: Regulator for the 3V3 supply of the bridge.
+
+required:
+  - compatible
+  - reg
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/gpio/gpio.h>
+
+    usb {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        sd-bridge@1 {
+            compatible = "usb152d,581";
+            reg = <1>;
+            reset-gpios = <&gpio 40 GPIO_ACTIVE_LOW>;
+        };
+    };
+...

-- 
2.56.1

