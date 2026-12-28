From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Mon, 28 Dec 2026 18:28:39 +0100
Subject: [PATCH v7 02/11] dt-bindings: phy: amlogic: add GXBB, GXL and G12A
 HDMI TX PHY
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-meson-drm-create-hdmitx-phy-v7-2-69cab331c28c@aliel.fr>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2730;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=x6S+I3RKSDKAUQgyWZrDEx1N3ZwHPMh0WfhWDcYGhWw=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bRnPLwTAah0IjN3hN2T18cv79bONP669uatr52iUMzL
 q8U+VrUUcrCIMbFICumyNI/1/LEu8tHz3zdo54CM4eVCWQIAxenAExk8kuG/6kck6od/pjV3dmm
 KNHIW127uG7XQfYdNosL9jBmRIuHJTMyTMpT5FX+lcIeW/Rgs8X1+wHlz+9JZ/rdMNFjbvdb9DS
 GEQA=
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Extend the existing Meson8 HDMI TX PHY binding to also cover the PHY
found on the GXBB, GXL and G12A SoCs, using the following compatible
strings:

  - amlogic,meson-gxbb-hdmi-tx-phy
  - amlogic,meson-gxl-hdmi-tx-phy
  - amlogic,meson-g12a-hdmi-tx-phy

The PHY is a child of the HHI system controller.

Since the binding is no longer specific to the Meson8 family, rename it
to amlogic,meson-hdmi-tx-phy.yaml and update its title accordingly.

Also remove the "clocks" property and drop it from the examples as it is
managed by the VPU.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 ...-hdmi-tx-phy.yaml => amlogic,meson-hdmi-tx-phy.yaml} | 17 +++++++----------
 1 file changed, 7 insertions(+), 10 deletions(-)

diff --git a/Documentation/devicetree/bindings/phy/amlogic,meson8-hdmi-tx-phy.yaml b/Documentation/devicetree/bindings/phy/amlogic,meson-hdmi-tx-phy.yaml
similarity index 79%
rename from Documentation/devicetree/bindings/phy/amlogic,meson8-hdmi-tx-phy.yaml
rename to Documentation/devicetree/bindings/phy/amlogic,meson-hdmi-tx-phy.yaml
index 6f9fd1c953f0..0c9c5d810905 100644
--- a/Documentation/devicetree/bindings/phy/amlogic,meson8-hdmi-tx-phy.yaml
+++ b/Documentation/devicetree/bindings/phy/amlogic,meson-hdmi-tx-phy.yaml
@@ -1,10 +1,10 @@
 # SPDX-License-Identifier: (GPL-2.0 OR BSD-2-Clause)
 %YAML 1.2
 ---
-$id: http://devicetree.org/schemas/phy/amlogic,meson8-hdmi-tx-phy.yaml#
+$id: http://devicetree.org/schemas/phy/amlogic,meson-hdmi-tx-phy.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: Amlogic Meson8, Meson8b and Meson8m2 HDMI TX PHY
+title: Amlogic Meson HDMI TX PHY
 
 maintainers:
   - Martin Blumenstingl <martin.blumenstingl@googlemail.com>
@@ -29,16 +29,15 @@ properties:
               - amlogic,meson8b-hdmi-tx-phy
               - amlogic,meson8m2-hdmi-tx-phy
           - const: amlogic,meson8-hdmi-tx-phy
-      - const: amlogic,meson8-hdmi-tx-phy
+      - enum:
+          - amlogic,meson-gxbb-hdmi-tx-phy
+          - amlogic,meson-gxl-hdmi-tx-phy
+          - amlogic,meson-g12a-hdmi-tx-phy
+          - amlogic,meson8-hdmi-tx-phy
 
   reg:
     maxItems: 1
 
-  clocks:
-    minItems: 1
-    description:
-      HDMI TMDS clock
-
   "#phy-cells":
     const: 0
 
@@ -53,13 +52,11 @@ examples:
     hdmi-phy@3a0 {
       compatible = "amlogic,meson8-hdmi-tx-phy";
       reg = <0x3a0 0xc>;
-      clocks = <&tmds_clock>;
       #phy-cells = <0>;
     };
   - |
     hdmi-phy@3a0 {
       compatible = "amlogic,meson8b-hdmi-tx-phy", "amlogic,meson8-hdmi-tx-phy";
       reg = <0x3a0 0xc>;
-      clocks = <&tmds_clock>;
       #phy-cells = <0>;
     };

-- 
2.56.1

