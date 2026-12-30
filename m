From: Vladlen Grachev <webholt@gmail.com>
Date: Wed, 30 Dec 2026 19:50:17 +0000
Subject: [PATCH 1/4] dt-bindings: display: panel: Add Samsung S6E3FA3 and
 S6E3FA5
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-op3t-panel-v1-1-86800fa5ea80@gmail.com>
References: <20261230-op3t-panel-v1-0-86800fa5ea80@gmail.com>
In-Reply-To: <20261230-op3t-panel-v1-0-86800fa5ea80@gmail.com>
To: Vladlen Grachev <webholt@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798660278; l=2572;
 i=webholt@gmail.com; s=20261029; h=from:subject:message-id;
 bh=DueptHAY6iHQKuEmoazh3pNaanoECPj1DqNxtelsXfs=;
 b=nYMstxzxnu3rspDP7ADFUrpYJ2/rb+TKcNwqHY1JSGD8vkyWEqj/WnpaZm5B7Z7u5RI/Fr5ug
 3A4/kJsjtyDA611I5/3H4In4NuLNEBfGvaeJDKGsBOJMC3FjJvei7eK
X-Developer-Key: i=webholt@gmail.com; a=ed25519;
 pk=8kq937AiLEx3pRQ9J+BUXm28cQqT4RyMTPY5dyb04kc=
X-Endpoint-Received: by B4 Relay for webholt@gmail.com/20261029 with auth_id=1356
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a binding for the 1080x1920 AMOLED command mode DSI panels with the
Samsung S6E3FA3 and S6E3FA5 display controllers. The OnePlus 3 uses the
S6E3FA3, the OnePlus 3T was made with either of them, and the OnePlus 5
uses the S6E3FA5. In the vendor device tree of the OnePlus 3 and 3T,
both panels use the same supplies, GPIOs and timings. Only the init
sequence is different.

The model names of the panels themselves are not known, so the
compatibles name the controllers.

Signed-off-by: Vladlen Grachev <webholt@gmail.com>
---
 .../bindings/display/panel/samsung,s6e3fa5.yaml    | 72 ++++++++++++++++++++++
 1 file changed, 72 insertions(+)

diff --git a/Documentation/devicetree/bindings/display/panel/samsung,s6e3fa5.yaml b/Documentation/devicetree/bindings/display/panel/samsung,s6e3fa5.yaml
new file mode 100644
index 000000000000..fa0fc77205ef
--- /dev/null
+++ b/Documentation/devicetree/bindings/display/panel/samsung,s6e3fa5.yaml
@@ -0,0 +1,72 @@
+# SPDX-License-Identifier: GPL-2.0-only OR BSD-2-Clause
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/display/panel/samsung,s6e3fa5.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Samsung S6E3FA3 and S6E3FA5 AMOLED DSI panels
+
+maintainers:
+  - Vladlen Grachev <webholt@gmail.com>
+
+description:
+  1080x1920 AMOLED command mode DSI panels driven by the Samsung S6E3FA3
+  or S6E3FA5 display driver IC, as used in the OnePlus 3, OnePlus 3T and
+  OnePlus 5.
+
+allOf:
+  - $ref: panel-common.yaml#
+
+properties:
+  compatible:
+    enum:
+      - samsung,s6e3fa3
+      - samsung,s6e3fa5
+
+  reg:
+    maxItems: 1
+
+  vddio-supply:
+    description: I/O supply
+
+  vdda-supply:
+    description: Analog supply
+
+required:
+  - compatible
+  - reg
+  - vddio-supply
+  - vdda-supply
+  - enable-gpios
+  - reset-gpios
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
+            compatible = "samsung,s6e3fa5";
+            reg = <0>;
+
+            vddio-supply = <&vreg_l18a_3p3>;
+            vdda-supply = <&vreg_s5a_2p15>;
+
+            enable-gpios = <&tlmm 26 GPIO_ACTIVE_HIGH>;
+            reset-gpios = <&tlmm 8 GPIO_ACTIVE_LOW>;
+
+            port {
+                panel_in: endpoint {
+                    remote-endpoint = <&mdss_dsi0_out>;
+                };
+            };
+        };
+    };
+
+...

-- 
2.56.1

