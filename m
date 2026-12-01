From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Tue, 01 Dec 2026 21:12:50 +0100
Subject: [PATCH v6 02/13] dt-bindings: soc: amlogic: meson-gx-hhi-sysctrl:
 Add #phy-cells
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-meson-drm-create-hdmitx-phy-v6-2-5ccdf57a6cf5@aliel.fr>
References: <20261201-meson-drm-create-hdmitx-phy-v6-0-5ccdf57a6cf5@aliel.fr>
In-Reply-To: <20261201-meson-drm-create-hdmitx-phy-v6-0-5ccdf57a6cf5@aliel.fr>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Vinod Koul <vkoul@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-phy@lists.infradead.org, dri-devel@lists.freedesktop.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>, linux-pm@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3421;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=nVF1waO1nRvzJFKOFtlVufKw7dggmoqdppaYYXGr2dE=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQza/VtydEul3l7Uj00RfMGicNZXukne+bV92rYHrrLRIR
 /Sk5oaOUhYGMS4GWTFFlv65lifeXT565use9RSYOaxMIEMYuDgFYCIvNzEy3Jrol2aQeOvp1s+r
 uw1lApdOusBRF2FdePz9sUUJ5Tkypgz/lOWPKhVzdlitfBj0a9PcxZcWlGlf27yVVfV4TDbHnG+
 L2AE=
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The HDMI TX PHY found on GXBB, GXL, GXM and G12A SoCs is controlled
through registers of the HHI system controller and has no resources of
its own. Instead of describing it as a child node, let the HHI system
controller act as the PHY provider, so that the HDMI TX controller can
reference it with "phys = <&sysctrl>". The PHY itself is instantiated
by the meson-gx-hhi-sysctrl driver as an auxiliary device.

Add the "#phy-cells" property (const 0) and forbid it for the other
system controller variants. Add it to the example.

The HDMI TX PHY registers differ between SoC families, so the driver
needs to know which family it is running on. Add SoC-specific
compatibles (amlogic,meson-gxbb-hhi-sysctrl, amlogic,meson-gxl-hhi-sysctrl,
amlogic,meson-g12a-hhi-sysctrl) to select the PHY variant.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 .../soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml       | 17 +++++++++++++++++
 1 file changed, 17 insertions(+)

diff --git a/Documentation/devicetree/bindings/soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml b/Documentation/devicetree/bindings/soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml
index 285edac4c082..f277e22a98ff 100644
--- a/Documentation/devicetree/bindings/soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml
+++ b/Documentation/devicetree/bindings/soc/amlogic/amlogic,meson-gx-hhi-sysctrl.yaml
@@ -14,6 +14,9 @@ properties:
     items:
       - enum:
           - amlogic,meson-hhi-sysctrl
+          - amlogic,meson-g12a-hhi-sysctrl
+          - amlogic,meson-gxl-hhi-sysctrl
+          - amlogic,meson-gxbb-hhi-sysctrl
           - amlogic,meson-gx-hhi-sysctrl
           - amlogic,meson-gx-ao-sysctrl
           - amlogic,meson-axg-hhi-sysctrl
@@ -36,6 +39,12 @@ properties:
   phy:
     type: object
 
+  "#phy-cells":
+    const: 0
+    description:
+      Present on SoCs where the HDMI TX PHY is controlled through the
+      HHI registers. The system controller acts as the PHY provider.
+
 allOf:
   - if:
       properties:
@@ -50,12 +59,16 @@ allOf:
 
         pinctrl: false
         phy: false
+        "#phy-cells": false
 
   - if:
       properties:
         compatible:
           contains:
             enum:
+              - amlogic,meson-g12a-hhi-sysctrl
+              - amlogic,meson-gxl-hhi-sysctrl
+              - amlogic,meson-gxbb-hhi-sysctrl
               - amlogic,meson-gx-hhi-sysctrl
               - amlogic,meson-axg-hhi-sysctrl
     then:
@@ -80,12 +93,14 @@ allOf:
 
         power-controller: false
         phy: false
+        "#phy-cells": false
 
   - if:
       properties:
         compatible:
           contains:
             enum:
+              - amlogic,meson-g12a-hhi-sysctrl
               - amlogic,meson-gx-hhi-sysctrl
     then:
       properties:
@@ -104,6 +119,7 @@ allOf:
           oneOf:
             - $ref: /schemas/phy/amlogic,g12a-mipi-dphy-analog.yaml
             - $ref: /schemas/phy/amlogic,meson-axg-mipi-pcie-analog.yaml
+        "#phy-cells": false
 
 required:
   - compatible
@@ -124,6 +140,7 @@ examples:
         sysctrl: system-controller@0 {
             compatible = "amlogic,meson-gx-hhi-sysctrl", "simple-mfd", "syscon";
             reg = <0 0x400>;
+            #phy-cells = <0>;
 
             clock-controller {
                 compatible = "amlogic,gxbb-clkc";

-- 
2.56.1

