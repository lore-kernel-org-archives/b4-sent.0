From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Fri, 25 Dec 2026 14:15:01 +0700
Subject: [PATCH v3 1/4] dt-bindings: display: panel: Document LG
 LH500WX1-SD03 properly
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261225-lg-lh500wx1-panel-v3-1-bba2e4f7432e@gmail.com>
References: <20261225-lg-lh500wx1-panel-v3-0-bba2e4f7432e@gmail.com>
In-Reply-To: <20261225-lg-lh500wx1-panel-v3-0-bba2e4f7432e@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Thierry Reding <thierry.reding@gmail.com>, Sam Ravnborg <sam@ravnborg.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Svyatoslav Ryhel <clamor95@gmail.com>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>, 
 Conor Dooley <conor.dooley@microchip.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798182901; l=2983;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=3ZMJlp+F1DkxQ1MYOxkIzGJhKOQguBKqHq+0OFwRHeI=;
 b=KfzFZFbTtiyEjf8Y08Yq/cwKepautFPdmxoPQLZujH7E7qeHdOC+keRdiOXql6CRWr5z5AJo2
 +7MtOiiQ9CgBYG9cJ2Xg/vJYMrQhlS6HY2KK1cLQYarSTZwFqOOxkw8
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The LG LH500WX1-SD03 is documented as a simple DSI panel, but it needs
an init sequence, a reset line and two supplies. Give it its own schema.

power-supply becomes vdd-supply (2.8 V) and vcc-supply (1.8 V). The
only user is the NVIDIA SHIELD Portable, updated in this series.

Acked-by: Conor Dooley <conor.dooley@microchip.com>
Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 .../bindings/display/panel/lg,lh500wx1-sd03.yaml   | 66 ++++++++++++++++++++++
 .../bindings/display/panel/panel-simple-dsi.yaml   |  2 -
 2 files changed, 66 insertions(+), 2 deletions(-)

diff --git a/Documentation/devicetree/bindings/display/panel/lg,lh500wx1-sd03.yaml b/Documentation/devicetree/bindings/display/panel/lg,lh500wx1-sd03.yaml
new file mode 100644
index 000000000000..ab56fbab6366
--- /dev/null
+++ b/Documentation/devicetree/bindings/display/panel/lg,lh500wx1-sd03.yaml
@@ -0,0 +1,66 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/display/panel/lg,lh500wx1-sd03.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: LG Corporation 5" HD TFT LCD panel
+
+maintainers:
+  - Alexandre Hamamdjian <azkali.limited@gmail.com>
+
+allOf:
+  - $ref: panel-common.yaml#
+
+properties:
+  compatible:
+    items:
+      - const: lg,lh500wx1-sd03
+
+  reg:
+    maxItems: 1
+
+  vdd-supply:
+    description: 2.8 V analog supply
+
+  vcc-supply:
+    description: 1.8 V logic supply
+
+  backlight: true
+  port: true
+
+  reset-gpios: true
+
+required:
+  - compatible
+  - vdd-supply
+  - vcc-supply
+
+additionalProperties: false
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
+            compatible = "lg,lh500wx1-sd03";
+            reg = <0>;
+
+            vdd-supply = <&vdd_2v8_lcd>;
+            vcc-supply = <&vcc_1v8_lcd>;
+
+            backlight = <&backlight>;
+            reset-gpios = <&gpio 59 GPIO_ACTIVE_LOW>;
+
+            port {
+                endpoint {
+                    remote-endpoint = <&dsi0_out>;
+                };
+            };
+        };
+    };
+...
diff --git a/Documentation/devicetree/bindings/display/panel/panel-simple-dsi.yaml b/Documentation/devicetree/bindings/display/panel/panel-simple-dsi.yaml
index ae191bca494a..9e70fc990822 100644
--- a/Documentation/devicetree/bindings/display/panel/panel-simple-dsi.yaml
+++ b/Documentation/devicetree/bindings/display/panel/panel-simple-dsi.yaml
@@ -45,8 +45,6 @@ properties:
       - khadas,ts050v2
         # LG ACX467AKM-7 4.95" 1080×1920 LCD Panel
       - lg,acx467akm-7
-        # LG Corporation 5" HD TFT LCD panel
-      - lg,lh500wx1-sd03
         # Lincoln LCD197 5" 1080x1920 LCD panel
       - lincolntech,lcd197
         # Novatek NT37700F 1080x2160 AMOLED panel

-- 
2.56.1

