From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Sat, 12 Dec 2026 21:45:14 +0100
Subject: [PATCH RFC/RFT v2 17/18] arm64: dts: amlogic: gxl: add VPU clocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-aml_pll_clock-v2-17-e23b60e8a3d8@aliel.fr>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1897;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=yjbVF4xYg0PIeyfiuWivwu92IFMUlyxQUz/5Zph0j14=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bsppodRevLW3mU7Lf3FRbwL783rfXgjVWrhVa8uPrSf
 E/mjLTOjlIWBjEuBlkxRZb+uZYn3l0+eubrHvUUmDmsTCBDGLg4BWAi3G8YGaYHVzt8qdw0JzJh
 62OJp0a/as67qqx36jf04dC2e8A+w4WRYemqC7LNBw99aTqdmCOx+ylryU6fhbccagsFnoooqHf
 9YAIA
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the video clocks the VPU driver configures through the common
clock framework: the HDMI PLL chain, vid_pll, the VCLK/VCLK2 dividers
and the ENCI/ENCP/VDAC/HDMI-TX muxes and gates.

This covers GXL and GXM.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 arch/arm64/boot/dts/amlogic/meson-gxl.dtsi | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/arch/arm64/boot/dts/amlogic/meson-gxl.dtsi b/arch/arm64/boot/dts/amlogic/meson-gxl.dtsi
index f257fe3860f7..cdb8ee11bbcc 100644
--- a/arch/arm64/boot/dts/amlogic/meson-gxl.dtsi
+++ b/arch/arm64/boot/dts/amlogic/meson-gxl.dtsi
@@ -965,6 +965,20 @@ &uart_C {
 
 &vpu {
 	compatible = "amlogic,meson-gxl-vpu", "amlogic,meson-gx-vpu";
+	clocks = <&clkc CLKID_VCLK_SEL>, <&clkc CLKID_VCLK_DIV>, <&clkc CLKID_VCLK_DIV1>,
+		 <&clkc CLKID_VCLK_DIV2>, <&clkc CLKID_VCLK_DIV4>, <&clkc CLKID_VCLK_DIV6>,
+		 <&clkc CLKID_VCLK_DIV12>, <&clkc CLKID_VCLK2_SEL>, <&clkc CLKID_VCLK2_DIV>,
+		 <&clkc CLKID_VCLK2_DIV1>, <&clkc CLKID_CTS_ENCI_SEL>, <&clkc CLKID_CTS_ENCP_SEL>,
+		 <&clkc CLKID_CTS_VDAC_SEL>, <&clkc CLKID_HDMI_TX_SEL>, <&clkc CLKID_CTS_ENCI>,
+		 <&clkc CLKID_CTS_ENCP>, <&clkc CLKID_CTS_VDAC>, <&clkc CLKID_HDMI_TX>,
+		 <&clkc CLKID_HDMI_PLL_DCO>, <&clkc CLKID_HDMI_PLL_OD>, <&clkc CLKID_HDMI_PLL_OD2>,
+		 <&clkc CLKID_HDMI_PLL>, <&clkc CLKID_VID_PLL>, <&clkc CLKID_VID_PLL_SEL>,
+		 <&clkc CLKID_VID_PLL_DIV>;
+	clock-names = "vclk_sel", "vclk_div", "vclk_div1", "vclk_div2", "vclk_div4", "vclk_div6",
+		      "vclk_div12", "vclk2_sel", "vclk2_div", "vclk2_div1", "cts_enci_sel",
+		      "cts_encp_sel", "cts_vdac_sel", "hdmi_tx_sel", "cts_enci", "cts_encp",
+		      "cts_vdac", "hdmi_tx", "hdmi_pll_dco", "hdmi_pll_od", "hdmi_pll_od2",
+		      "hdmi_pll", "vid_pll", "vid_pll_sel", "vid_pll_div";
 	power-domains = <&pwrc PWRC_GXBB_VPU_ID>;
 };
 

-- 
2.56.1

