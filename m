From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Tue, 22 Dec 2026 23:29:56 +0100
Subject: [PATCH RFT 7/7] arm64: dts: amlogic: gxl: add VPU clocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-aml-drm-to-ccf-v1-7-da0a6effd5ab@aliel.fr>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1790;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=Fg+8jvXB+ew2qsUVJ/bDqiEzUR3eJoOEyXctjjXlp2g=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bWr+q+n1N9zHPMTgsfEFatF2NnLzOcbjrp4oLoj/umK
 lb3fbPuKGVhEONikBVTZOmfa3ni3eWjZ77uUU+BmcPKBDKEgYtTAC5ym+Gfxn7eNMfHRVaijgY5
 t7qZv+38uEc6YV73Rf+JKwTEHXbaMDI8mfX1XmLdTJ+Wx09yAvNPM947YG62MObWzz4RNiO3hbO
 YAA==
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
 arch/arm64/boot/dts/amlogic/meson-gxl.dtsi | 22 ++++++++++++++++++++++
 1 file changed, 22 insertions(+)

diff --git a/arch/arm64/boot/dts/amlogic/meson-gxl.dtsi b/arch/arm64/boot/dts/amlogic/meson-gxl.dtsi
index f257fe3860f7..3bbb88252b10 100644
--- a/arch/arm64/boot/dts/amlogic/meson-gxl.dtsi
+++ b/arch/arm64/boot/dts/amlogic/meson-gxl.dtsi
@@ -965,6 +965,28 @@ &uart_C {
 
 &vpu {
 	compatible = "amlogic,meson-gxl-vpu", "amlogic,meson-gx-vpu";
+	clocks = <&clkc CLKID_HDMI_PLL_DCO>, <&clkc CLKID_HDMI_PLL_OD>, <&clkc CLKID_HDMI_PLL_OD2>,
+		 <&clkc CLKID_HDMI_PLL>,
+		 <&clkc CLKID_VID_PLL_DIV>, <&clkc CLKID_VID_PLL>,
+		 <&clkc CLKID_VCLK_DIV>, <&clkc CLKID_VCLK2_DIV>,
+		 <&clkc CLKID_VCLK_DIV1>, <&clkc CLKID_VCLK2_DIV1>,
+		 <&clkc CLKID_CTS_ENCI_SEL>,
+		 <&clkc CLKID_CTS_ENCI>, <&clkc CLKID_CTS_ENCP>, <&clkc CLKID_CTS_VDAC>,
+		 <&clkc CLKID_HDMI_TX>,
+		 <&clkc CLKID_VPU_INTR>;
+	clock-names = "hdmi_pll_dco", "hdmi_pll_od", "hdmi_pll_od2",
+		      "hdmi_pll",
+		      "vid_pll_div", "vid_pll",
+		      "vclk_div", "vclk2_div",
+		      "vclk_div1", "vclk2_div1",
+		      "cts_enci_sel",
+		      "cts_enci", "cts_encp", "cts_vdac",
+		      "hdmi_tx",
+		      "vsync";
+	assigned-clocks = <&clkc CLKID_VCLK_SEL>, <&clkc CLKID_VCLK2_SEL>,
+			  <&clkc CLKID_CTS_VDAC_SEL>;
+	assigned-clock-parents = <&clkc CLKID_VID_PLL>, <&clkc CLKID_VID_PLL>,
+				 <&clkc CLKID_VCLK2_DIV1>;
 	power-domains = <&pwrc PWRC_GXBB_VPU_ID>;
 };
 

-- 
2.56.1

