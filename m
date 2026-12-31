From: Yuanjiang Li <yuanjiang.li@amlogic.com>
Date: Thu, 31 Dec 2026 22:16:25 +0800
Subject: [PATCH 1/2] dt-bindings: net: wireless: Add Amlogic W165X1 Wi-Fi
 family
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-amlogic-w165x1-v1-1-547e6d36a35c@amlogic.com>
References: <20261231-amlogic-w165x1-v1-0-547e6d36a35c@amlogic.com>
In-Reply-To: <20261231-amlogic-w165x1-v1-0-547e6d36a35c@amlogic.com>
To: Xianwei Zhao <xianwei.zhao@amlogic.com>, 
 Johannes Berg <johannes@sipsolutions.net>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-wireless@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Yuanjiang Li <yuanjiang.li@amlogic.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798726626; l=2959;
 i=yuanjiang.li@amlogic.com; s=20261231; h=from:subject:message-id;
 bh=apMQij8K5un10C5PBWrKBJOm/Xs2Bs4iY/JObZc1J04=;
 b=QAClpxbzbnBuNHNTPkMmCxzMWDFKNldffKRWjyor3nhrIKbR0Zax3ML79LRAenAtZkyq9xKcv
 ZVCWnZrz2x5A8Qoq7XoYXnXazc2hfOk+DK7jy4XaP0453mq4NbEjVUh
X-Developer-Key: i=yuanjiang.li@amlogic.com; a=ed25519;
 pk=ufEk4kD2Osp5lVLYZEa4mcIHqsisXGf23J0wOuS4bdg=
X-Endpoint-Received: by B4 Relay for yuanjiang.li@amlogic.com/20261231 with auth_id=2061
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Xianwei Zhao <xianwei.zhao@amlogic.com>

Add DT binding for Amlogic W165S1 and W165U1 Wi-Fi devices,
supporting SDIO and USB interfaces respectively.

Signed-off-by: Xianwei Zhao <xianwei.zhao@amlogic.com>
Signed-off-by: Yuanjiang Li <yuanjiang.li@amlogic.com>
---
 .../bindings/net/wireless/amlogic,w165s1-wifi.yaml | 76 ++++++++++++++++++++++
 1 file changed, 76 insertions(+)

diff --git a/Documentation/devicetree/bindings/net/wireless/amlogic,w165s1-wifi.yaml b/Documentation/devicetree/bindings/net/wireless/amlogic,w165s1-wifi.yaml
new file mode 100644
index 000000000000..6b8d10e6714f
--- /dev/null
+++ b/Documentation/devicetree/bindings/net/wireless/amlogic,w165s1-wifi.yaml
@@ -0,0 +1,76 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+# Copyright (C) 2026 Amlogic, Inc. All rights reserved.
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/net/wireless/amlogic,w165s1-wifi.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Amlogic W165S1/W165U1 family softmac wireless devices
+
+maintainers:
+  - Yuanjiang Li <yuanjiang.li@amlogic.com>
+  - Xianwei Zhao <xianwei.zhao@amlogic.com>
+
+description:
+  Amlogic W165S1/W165U1 is an integrated Wi-Fi and Bluetooth combo chip
+  featuring dual-band (2.4 GHz and 5 GHz) wireless connectivity and a 1T1R
+  configuration. It supports IEEE 802.11a/b/g/n/ac/ax and Bluetooth 5.4.
+  The W165S1 variant uses an SDIO interface, while the W165U1 variant uses
+  a USB interface.
+
+allOf:
+  - $ref: /schemas/net/wireless/wireless-controller.yaml#
+
+properties:
+  compatible:
+    enum:
+      - amlogic,w165s1-wifi
+      - amlogic,w165u1-wifi
+
+  reg:
+    description: SDIO function number for the device (for most cases
+      this will be 7) or usb port number.
+
+  clocks:
+    items:
+      - description: External Low Power Clock input (32.768KHz)
+
+  clock-names:
+    items:
+      - const: lpo
+
+  firmware-name:
+    maxItems: 1
+    description: This is the firmware name, which can be used to identify the
+      corresponding firmware path and related configuration names.
+
+  board-type:
+    maxItems: 1
+    $ref: /schemas/types.yaml#/definitions/string
+    description: Different boards may have different configuration parameters,
+      so separate configuration files are required for each board. The configuration
+      files will be stored in a separate directory for each board.
+
+required:
+  - compatible
+  - reg
+  - firmware-name
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    mmc@70000 {
+        compatible = "amlogic,meson-gx-mmc";
+        reg = <0x70000 0x2000>;
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        wifi@7 {
+            compatible = "amlogic,w165s1-wifi";
+            reg = <7>;
+            clocks = <&xtal_32k>;
+            clock-names = "lpo";
+            firmware-name = "w165s1_wifi";
+        };
+    };

-- 
2.50.1

