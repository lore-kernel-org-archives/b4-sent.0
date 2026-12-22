From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Tue, 22 Dec 2026 23:29:50 +0100
Subject: [PATCH RFT 1/7] dt-bindings: display: amlogic,meson-vpu: add
 clocks and clock-names
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-aml-drm-to-ccf-v1-1-da0a6effd5ab@aliel.fr>
References: <20261222-aml-drm-to-ccf-v1-0-da0a6effd5ab@aliel.fr>
In-Reply-To: <20261222-aml-drm-to-ccf-v1-0-da0a6effd5ab@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: Lucas Tanure <tanure@linux.com>, dri-devel@lists.freedesktop.org, 
 linux-amlogic@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3628;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=GN0AFafFdoOGC+nKwFTA7PDI2pIAJu5JkrneEEJ/fx8=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bWr5IuY0/mTdXd+0OZ5lRV9szJzvl45HVXTOAiL5Zra
 aeusqzpKGVhEONikBVTZOmfa3ni3eWjZ77uUU+BmcPKBDKEgYtTACZS0crw33mupTtz7Mv9KzcL
 Mc/P1d+rb/tYICegfOkqsavO+4wMdRgZJoVwvrUIvTuPK0ctiak4SJXTU+S/teQXaaWVz24e22/
 LBgA=
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The VPU driver currently programs the video clock tree (HDMI PLL,
vid_pll, VCLK/VCLK2 dividers, ENCI/ENCP/VDAC/HDMI-TX muxes and gates)
through raw HHI register accesses. Converting it to the common clock
framework requires the VPU node to reference the clocks it configures.

Add the "clocks" and "clock-names" properties describing the 16 clocks
the driver selects, reparents and gates depending on the output (CVBS
or HDMI) and the video mode, and make them required since the hardware
always has them.

The driver keeps looking the clocks up directly in the clock controller
node when the properties are absent, so older DTs keep working.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 .../bindings/display/amlogic,meson-vpu.yaml        | 48 ++++++++++++++++++++++
 1 file changed, 48 insertions(+)

diff --git a/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml b/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml
index 3ae45db85ea7..285d1b7f4887 100644
--- a/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml
+++ b/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml
@@ -74,6 +74,28 @@ properties:
       - const: vpu
       - const: hhi
 
+  clocks:
+    maxItems: 16
+
+  clock-names:
+    items:
+      - const: hdmi_pll_dco
+      - const: hdmi_pll_od
+      - const: hdmi_pll_od2
+      - const: hdmi_pll
+      - const: vid_pll_div
+      - const: vid_pll
+      - const: vclk_div
+      - const: vclk2_div
+      - const: vclk_div1
+      - const: vclk2_div1
+      - const: cts_enci_sel
+      - const: cts_enci
+      - const: cts_encp
+      - const: cts_vdac
+      - const: hdmi_tx
+      - const: vsync
+
   interrupts:
     maxItems: 1
 
@@ -109,6 +131,8 @@ properties:
 required:
   - compatible
   - reg
+  - clocks
+  - clock-names
   - interrupts
   - port@0
   - port@1
@@ -120,10 +144,34 @@ additionalProperties: false
 
 examples:
   - |
+    #include <dt-bindings/clock/gxbb-clkc.h>
+
     vpu: vpu@d0100000 {
         compatible = "amlogic,meson-gxbb-vpu", "amlogic,meson-gx-vpu";
         reg = <0xd0100000 0x100000>, <0xc883c000 0x1000>;
         reg-names = "vpu", "hhi";
+        clocks = <&clkc CLKID_HDMI_PLL_DCO>, <&clkc CLKID_HDMI_PLL_OD>, <&clkc CLKID_HDMI_PLL_OD2>,
+                 <&clkc CLKID_HDMI_PLL>,
+                 <&clkc CLKID_VID_PLL_DIV>, <&clkc CLKID_VID_PLL>,
+                 <&clkc CLKID_VCLK_DIV>, <&clkc CLKID_VCLK2_DIV>,
+                 <&clkc CLKID_VCLK_DIV1>, <&clkc CLKID_VCLK2_DIV1>,
+                 <&clkc CLKID_CTS_ENCI_SEL>,
+                 <&clkc CLKID_CTS_ENCI>, <&clkc CLKID_CTS_ENCP>, <&clkc CLKID_CTS_VDAC>,
+                 <&clkc CLKID_HDMI_TX>,
+                 <&clkc CLKID_VPU_INTR>;
+        clock-names = "hdmi_pll_dco", "hdmi_pll_od", "hdmi_pll_od2",
+                      "hdmi_pll",
+                      "vid_pll_div", "vid_pll",
+                      "vclk_div", "vclk2_div",
+                      "vclk_div1", "vclk2_div1",
+                      "cts_enci_sel",
+                      "cts_enci", "cts_encp", "cts_vdac",
+                      "hdmi_tx",
+                      "vsync";
+        assigned-clocks = <&clkc CLKID_VCLK_SEL>, <&clkc CLKID_VCLK2_SEL>,
+                          <&clkc CLKID_CTS_VDAC_SEL>;
+        assigned-clock-parents = <&clkc CLKID_VID_PLL>, <&clkc CLKID_VID_PLL>,
+                                 <&clkc CLKID_VCLK2_DIV1>;
         interrupts = <3>;
         #address-cells = <1>;
         #size-cells = <0>;

-- 
2.56.1

