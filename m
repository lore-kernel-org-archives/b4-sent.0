From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Mon, 28 Dec 2026 18:28:40 +0100
Subject: [PATCH v7 03/11] dt-bindings: soc: amlogic: meson-gx-hhi-sysctrl:
 Add hdmi-phy child node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-meson-drm-create-hdmitx-phy-v7-3-69cab331c28c@aliel.fr>
References: <20261228-meson-drm-create-hdmitx-phy-v7-0-69cab331c28c@aliel.fr>
In-Reply-To: <20261228-meson-drm-create-hdmitx-phy-v7-0-69cab331c28c@aliel.fr>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Vinod Koul <vkoul@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-phy@lists.infradead.org, 
 linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2447;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=Xa98Q2v0P9AbVWzKTqoVWLxaSWVf5k0GTfK0VLATfs4=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bRnPKfmX3FB4MKBPUUVO5cmM/rnF2gey6DMa73gvb1a
 6zW/5Z2lLIwiHExyIopsvTPtTzx7vLRM1/3qKfAzGFlAhnCwMUpABN5MpHhf6nsu9CcWdI+5soX
 36WJzFvUkNHDs3he+oajCa3G7Xsiqhn++xzT9vGwkZfJUtLOaBe35pRMzVHpebl24SLbattkO1Z
 eAA==
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The HDMI TX PHY found on Amlogic Meson SoCs is a child of the HHI
system controller.

Add an optional "hdmi-phy" child node referencing the
amlogic,meson-hdmi-tx-phy binding, and add it to the example.

Also add "#address-cells" and "#size-cells" properties needed to
describe its "reg" property.

The node is forbidden for the other system controller variants.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 .../soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml  | 23 ++++++++++++++++++++++
 1 file changed, 23 insertions(+)

diff --git a/Documentation/devicetree/bindings/soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml b/Documentation/devicetree/bindings/soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml
index 285edac4c082..137d3b6aad9f 100644
--- a/Documentation/devicetree/bindings/soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml
+++ b/Documentation/devicetree/bindings/soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml
@@ -36,6 +36,17 @@ properties:
   phy:
     type: object
 
+  "#address-cells":
+    const: 1
+
+  "#size-cells":
+    const: 1
+
+patternProperties:
+  "^hdmi-phy@[0-9a-f]+$":
+    type: object
+    $ref: /schemas/phy/amlogic,meson-hdmi-tx-phy.yaml
+
 allOf:
   - if:
       properties:
@@ -80,6 +91,8 @@ allOf:
 
         power-controller: false
         phy: false
+      patternProperties:
+        "^hdmi-phy@[0-9a-f]+$": false
 
   - if:
       properties:
@@ -104,6 +117,8 @@ allOf:
           oneOf:
             - $ref: /schemas/phy/amlogic,g12a-mipi-dphy-analog.yaml
             - $ref: /schemas/phy/amlogic,meson-axg-mipi-pcie-analog.yaml
+      patternProperties:
+        "^hdmi-phy@[0-9a-f]+$": false
 
 required:
   - compatible
@@ -124,6 +139,8 @@ examples:
         sysctrl: system-controller@0 {
             compatible = "amlogic,meson-gx-hhi-sysctrl", "simple-mfd", "syscon";
             reg = <0 0x400>;
+            #address-cells = <1>;
+            #size-cells = <1>;
 
             clock-controller {
                 compatible = "amlogic,gxbb-clkc";
@@ -155,6 +172,12 @@ examples:
                 clocks = <&clk_vpu>, <&clk_vapb>;
                 clock-names = "vpu", "vapb";
             };
+
+            hdmi-phy@3a0 {
+                compatible = "amlogic,meson-g12a-hdmi-tx-phy";
+                reg = <0x3a0 0x1c>;
+                #phy-cells = <0>;
+            };
         };
     };
 

-- 
2.56.1

