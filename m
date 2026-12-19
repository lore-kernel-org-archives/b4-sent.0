From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Sat, 19 Dec 2026 17:45:26 +0700
Subject: [PATCH 1/2] dt-bindings: usb: Add the NVIDIA SHIELD Portable
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-shield-portable-controller-v1-1-3cd2ef619009@gmail.com>
References: <20261219-shield-portable-controller-v1-0-3cd2ef619009@gmail.com>
In-Reply-To: <20261219-shield-portable-controller-v1-0-3cd2ef619009@gmail.com>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>, 
 Matthias Kaehlcke <mka@chromium.org>
Cc: linux-tegra@vger.kernel.org, linux-usb@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797677125; l=1844;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=o+zRMDnspkPGr6Zt4s4N7clUQ/28sO8Ynao2o5CNIrA=;
 b=rcw5Nmp5a6Y+tXModpF/+Bc4zYRzx+KCwgQgPkdYy33VcATPt+4xP7NKatSp+eEmUfcrHpY+M
 VQdb4YL4DZ3BAQ7dgkGk71wo99Ax6RYlGJ0Qneb5AiOwZ62bc1/jHax
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The buttons and sticks of the NVIDIA SHIELD Portable are read by a
microcontroller that sits on a USB host port of the SoC and has its
reset line on a GPIO. Describe it so the reset can be handled.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 .../usb/nvidia,shield-portable-controller.yaml     | 49 ++++++++++++++++++++++
 1 file changed, 49 insertions(+)

diff --git a/Documentation/devicetree/bindings/usb/nvidia,shield-portable-controller.yaml b/Documentation/devicetree/bindings/usb/nvidia,shield-portable-controller.yaml
new file mode 100644
index 000000000000..f6f9532022dd
--- /dev/null
+++ b/Documentation/devicetree/bindings/usb/nvidia,shield-portable-controller.yaml
@@ -0,0 +1,49 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/usb/nvidia,shield-portable-controller.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: NVIDIA SHIELD Portable built-in controller
+
+maintainers:
+  - Alexandre Hamamdjian <azkali.limited@gmail.com>
+
+description:
+  The buttons and sticks of the NVIDIA SHIELD Portable are read by a
+  microcontroller wired to one of the USB host ports of the SoC. Its reset
+  line is driven by a GPIO.
+
+allOf:
+  - $ref: usb-device.yaml#
+
+properties:
+  compatible:
+    const: usb955,7203
+
+  reg: true
+
+  reset-gpios:
+    maxItems: 1
+
+required:
+  - compatible
+  - reg
+  - reset-gpios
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
+        gamepad@1 {
+            compatible = "usb955,7203";
+            reg = <1>;
+            reset-gpios = <&gpio 60 GPIO_ACTIVE_LOW>;
+        };
+    };

-- 
2.56.1

