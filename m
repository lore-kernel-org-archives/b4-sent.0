From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Sat, 12 Dec 2026 21:45:08 +0100
Subject: [PATCH RFC/RFT v2 11/18] dt-bindings: display: amlogic,meson-vpu:
 add clocks and clock-names
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-aml_pll_clock-v2-11-e23b60e8a3d8@aliel.fr>
References: <20261212-aml_pll_clock-v2-0-e23b60e8a3d8@aliel.fr>
In-Reply-To: <20261212-aml_pll_clock-v2-0-e23b60e8a3d8@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-amlogic@lists.infradead.org, linux-clk@vger.kernel.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3881;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=t01ixxFQfzgIyk+n+AFSk6Y8eiRu8T7l3nxFdVUwrKI=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bsptL9s3s83jI9cP2z++bW2M+L9fmX7K/iqXzto3Uno
 riBqyC0o4SFQYyLQVZMkaV/ruWJd5ePnvm6Rz0FZg4rE8gQBi5OAZjIvFiG7xlRT7JDplxa/2fT
 Y1uxDIX79s396jt5J5oUC3Y+dSxsZvgrL5DHey/eMl8gyXrdSz/2lhcMnPO9Ck/ZplnfaLkRI8A
 IAA==
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The VPU driver currently programs the video clock tree (HDMI PLL,
vid_pll, VCLK/VCLK2 dividers, ENCI/ENCP/VDAC/HDMI-TX muxes and gates)
through raw HHI register accesses. Converting it to the common clock
framework requires the VPU node to reference the clocks it configures.

Add the "clocks" and "clock-names" properties describing the 25 clocks
the driver selects, reparents and gates depending on the output (CVBS
or HDMI) and the video mode, and make them required since the hardware
always has them.

The driver keeps looking the clocks up directly in the clock controller
node when the properties are absent, so older DTs keep working.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 .../bindings/display/amlogic,meson-vpu.yaml        | 49 ++++++++++++++++++++++
 1 file changed, 49 insertions(+)

diff --git a/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml b/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml
index 3ae45db85ea7..98f955b2a9dc 100644
--- a/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml
+++ b/Documentation/devicetree/bindings/display/amlogic,meson-vpu.yaml
@@ -74,6 +74,37 @@ properties:
       - const: vpu
       - const: hhi
 
+  clocks:
+    maxItems: 25
+
+  clock-names:
+    items:
+      - const: vclk_sel
+      - const: vclk_div
+      - const: vclk_div1
+      - const: vclk_div2
+      - const: vclk_div4
+      - const: vclk_div6
+      - const: vclk_div12
+      - const: vclk2_sel
+      - const: vclk2_div
+      - const: vclk2_div1
+      - const: cts_enci_sel
+      - const: cts_encp_sel
+      - const: cts_vdac_sel
+      - const: hdmi_tx_sel
+      - const: cts_enci
+      - const: cts_encp
+      - const: cts_vdac
+      - const: hdmi_tx
+      - const: hdmi_pll_dco
+      - const: hdmi_pll_od
+      - const: hdmi_pll_od2
+      - const: hdmi_pll
+      - const: vid_pll
+      - const: vid_pll_sel
+      - const: vid_pll_div
+
   interrupts:
     maxItems: 1
 
@@ -109,6 +140,8 @@ properties:
 required:
   - compatible
   - reg
+  - clocks
+  - clock-names
   - interrupts
   - port@0
   - port@1
@@ -120,10 +153,26 @@ additionalProperties: false
 
 examples:
   - |
+    #include <dt-bindings/clock/gxbb-clkc.h>
+
     vpu: vpu@d0100000 {
         compatible = "amlogic,meson-gxbb-vpu", "amlogic,meson-gx-vpu";
         reg = <0xd0100000 0x100000>, <0xc883c000 0x1000>;
         reg-names = "vpu", "hhi";
+        clocks = <&clkc CLKID_VCLK_SEL>, <&clkc CLKID_VCLK_DIV>, <&clkc CLKID_VCLK_DIV1>,
+                 <&clkc CLKID_VCLK_DIV2>, <&clkc CLKID_VCLK_DIV4>, <&clkc CLKID_VCLK_DIV6>,
+                 <&clkc CLKID_VCLK_DIV12>, <&clkc CLKID_VCLK2_SEL>, <&clkc CLKID_VCLK2_DIV>,
+                 <&clkc CLKID_VCLK2_DIV1>, <&clkc CLKID_CTS_ENCI_SEL>, <&clkc CLKID_CTS_ENCP_SEL>,
+                 <&clkc CLKID_CTS_VDAC_SEL>, <&clkc CLKID_HDMI_TX_SEL>, <&clkc CLKID_CTS_ENCI>,
+                 <&clkc CLKID_CTS_ENCP>, <&clkc CLKID_CTS_VDAC>, <&clkc CLKID_HDMI_TX>,
+                 <&clkc CLKID_HDMI_PLL_DCO>, <&clkc CLKID_HDMI_PLL_OD>, <&clkc CLKID_HDMI_PLL_OD2>,
+                 <&clkc CLKID_HDMI_PLL>, <&clkc CLKID_VID_PLL>, <&clkc CLKID_VID_PLL_SEL>,
+                 <&clkc CLKID_VID_PLL_DIV>;
+        clock-names = "vclk_sel", "vclk_div", "vclk_div1", "vclk_div2", "vclk_div4", "vclk_div6",
+                      "vclk_div12", "vclk2_sel", "vclk2_div", "vclk2_div1", "cts_enci_sel", "cts_encp_sel",
+                      "cts_vdac_sel", "hdmi_tx_sel", "cts_enci", "cts_encp", "cts_vdac", "hdmi_tx",
+                      "hdmi_pll_dco", "hdmi_pll_od", "hdmi_pll_od2", "hdmi_pll", "vid_pll", "vid_pll_sel",
+                      "vid_pll_div";
         interrupts = <3>;
         #address-cells = <1>;
         #size-cells = <0>;

-- 
2.56.1

