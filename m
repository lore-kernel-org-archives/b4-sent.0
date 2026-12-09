From: Devon Openheim <devopenm@proton.me>
Date: Wed, 09 Dec 2026 16:54:40 +0100
Subject: [PATCH 1/2] dt-bindings: display: panel: Add Renesas R63350-based
 panels
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-renesas-r63350-panel-v1-1-7b15fc57c50d@proton.me>
References: <20261209-renesas-r63350-panel-v1-0-7b15fc57c50d@proton.me>
In-Reply-To: <20261209-renesas-r63350-panel-v1-0-7b15fc57c50d@proton.me>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796831680; l=3109;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=qlRbfg5C5cK73rcGguX9NOW4O1RvtJN/mhGwY+z/c2E=;
 b=Y4TgDeThbgvn6DZs9WVR3SSGqVge0zsQ8bug3lCcBXF7Xri4torKDhjhWzLCtgRLD9Lu9QLTJ
 tCfHZlb17wPCHj2TDjpEZBi27n6z31DZBCFBacNc3Ow582WAwh7CVKc
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a binding for panels based on the Renesas R63350 MIPI-DSI LCD
DDIC used in 1080p video-mode panels, including the 5.2-inch Tianma
panel in the Motorola Moto G5S (whose exact Tianma module model
number is undocumented).

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 .../bindings/display/panel/renesas,r63350.yaml     | 73 ++++++++++++++++++++++
 MAINTAINERS                                        |  5 ++
 2 files changed, 78 insertions(+)

diff --git a/Documentation/devicetree/bindings/display/panel/renesas,r63350.yaml b/Documentation/devicetree/bindings/display/panel/renesas,r63350.yaml
new file mode 100644
index 000000000..aedcf3620
--- /dev/null
+++ b/Documentation/devicetree/bindings/display/panel/renesas,r63350.yaml
@@ -0,0 +1,73 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/display/panel/renesas,r63350.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Renesas R63350 based MIPI-DSI panels
+
+maintainers:
+  - Devon Openheim <devopenm@proton.me>
+
+description:
+  The Renesas R63350 is a MIPI-DSI LCD DDIC used in 1080p video-mode
+  panels, including the 5.2-inch Tianma panel in the Motorola Moto G5S
+  (whose exact Tianma module model number is undocumented).
+
+allOf:
+  - $ref: panel-common.yaml#
+
+properties:
+  compatible:
+    enum:
+      - motorola,montana-r63350-tianma
+
+  reg:
+    maxItems: 1
+
+  vddio-supply:
+    description: Regulator for the 1.8V I/O logic supply.
+
+  vsp-supply:
+    description: Regulator for the positive analog supply (AVDD).
+
+  vsn-supply:
+    description: Regulator for the negative analog supply (AVEE).
+
+required:
+  - compatible
+  - reg
+  - vddio-supply
+  - vsp-supply
+  - vsn-supply
+  - reset-gpios
+  - backlight
+  - port
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/gpio/gpio.h>
+
+    dsi {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        panel@0 {
+            compatible = "motorola,montana-r63350-tianma";
+            reg = <0>;
+
+            vddio-supply = <&vddio_1v8>;
+            vsp-supply = <&lab>;
+            vsn-supply = <&ibb>;
+            reset-gpios = <&tlmm 60 GPIO_ACTIVE_LOW>;
+            backlight = <&pmi8950_wled>;
+
+            port {
+                panel_in: endpoint {
+                    remote-endpoint = <&mdss_dsi0_out>;
+                };
+            };
+        };
+    };
diff --git a/MAINTAINERS b/MAINTAINERS
index 2f49dfb82..2c38ad8dc 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -8656,6 +8656,11 @@ S:	Maintained
 F:	Documentation/devicetree/bindings/display/panel/raydium,rm69220.yaml
 F:	drivers/gpu/drm/panel/panel-raydium-rm69220.c
 
+DRM DRIVER FOR RENESAS R63350 PANELS
+M:	Devon Openheim <devopenm@proton.me>
+S:	Maintained
+F:	Documentation/devicetree/bindings/display/panel/renesas,r63350.yaml
+
 DRM DRIVER FOR SAMSUNG DB7430 PANELS
 M:	Linus Walleij <linusw@kernel.org>
 S:	Maintained

-- 
2.56.1

