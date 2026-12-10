From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Thu, 10 Dec 2026 22:54:34 +0300
Subject: [PATCH RFC 2/3] dt-bindings: display: Describe the Securifi
 Almond+ LCD
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-almondplus-drm-gpio-rfc-v1-2-fe9a4d2abd2f@gmail.com>
References: <20261210-b4-almondplus-drm-gpio-rfc-v1-0-fe9a4d2abd2f@gmail.com>
In-Reply-To: <20261210-b4-almondplus-drm-gpio-rfc-v1-0-fe9a4d2abd2f@gmail.com>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jessica Zhang <jesszhan0024@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796932472; l=3312;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=XJmV6RAEZHWhVZeA8RhgIV/ejLsUzCPuOgqq/qLnFBc=;
 b=AOYI/AZSwCrKNBmIDoVQ1wGAhGG0CXwLgXRZ8MYH7bt6tbANTN6PZCEQeG2E1VZTtJDToqrw2
 +nRFPkIqBxyDfXDn/ckctI+DA6bl8PfQzumyopre8jWpnyZqGUghs8h
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the 16-bit 8080-style GPIO bus, panel controls and backlight
of the ILI9488-based 480x320 display on the Almond+ router.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 .../display/panel/securifi,almondplus-panel.yaml   | 90 ++++++++++++++++++++++
 1 file changed, 90 insertions(+)

diff --git a/Documentation/devicetree/bindings/display/panel/securifi,almondplus-panel.yaml b/Documentation/devicetree/bindings/display/panel/securifi,almondplus-panel.yaml
new file mode 100644
index 000000000000..383f36d7b84e
--- /dev/null
+++ b/Documentation/devicetree/bindings/display/panel/securifi,almondplus-panel.yaml
@@ -0,0 +1,90 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/display/panel/securifi,almondplus-panel.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Securifi Almond+ LCD panel
+
+maintainers:
+  - Fil Dunsky <filipp.dunsky@gmail.com>
+
+description:
+  The Securifi Almond+ router has a 480 by 320 ILI9488-based LCD connected
+  to the Cortina GPIO controller by a 16-bit Intel 8080 style parallel bus.
+  Command and parameter transfers use D0 through D7. Pixel transfers
+  use all 16 lines.
+
+allOf:
+  - $ref: panel-common.yaml#
+
+properties:
+  compatible:
+    const: securifi,almondplus-panel
+
+  backlight: true
+
+  cs-gpios:
+    description: Active-low chip select.
+    maxItems: 1
+
+  data-gpios:
+    description: Parallel data lines ordered from D0 to D15.
+    minItems: 16
+    maxItems: 16
+
+  dc-gpios:
+    description: High for data and low for commands.
+    maxItems: 1
+
+  rd-gpios:
+    description: Active-low read strobe.
+    maxItems: 1
+
+  reset-gpios: true
+
+  wr-gpios:
+    description: Active-low write strobe.
+    maxItems: 1
+
+required:
+  - compatible
+  - backlight
+  - cs-gpios
+  - data-gpios
+  - dc-gpios
+  - rd-gpios
+  - reset-gpios
+  - wr-gpios
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/gpio/gpio.h>
+
+    panel {
+        compatible = "securifi,almondplus-panel";
+        backlight = <&backlight>;
+        cs-gpios = <&gpio4 21 GPIO_ACTIVE_LOW>;
+        data-gpios = <&gpio4 0 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 1 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 2 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 3 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 4 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 5 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 6 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 7 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 8 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 9 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 10 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 11 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 12 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 13 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 14 GPIO_ACTIVE_HIGH>,
+                     <&gpio4 15 GPIO_ACTIVE_HIGH>;
+        dc-gpios = <&gpio4 22 GPIO_ACTIVE_HIGH>;
+        rd-gpios = <&gpio4 23 GPIO_ACTIVE_LOW>;
+        reset-gpios = <&gpio4 20 GPIO_ACTIVE_LOW>;
+        wr-gpios = <&gpio4 18 GPIO_ACTIVE_LOW>;
+    };

-- 
2.53.0

