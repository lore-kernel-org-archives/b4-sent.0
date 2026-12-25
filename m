From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Fri, 25 Dec 2026 13:26:44 +0100
Subject: [PATCH v2 3/4] arm64: dts: qcom: sm8550-samsung-gts9wifi: Enable
 display
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-gts9wifi-enable-display-v2-3-9753842637b4@dxdmail.cc>
References: <20261225-gts9wifi-enable-display-v2-0-9753842637b4@dxdmail.cc>
In-Reply-To: <20261225-gts9wifi-enable-display-v2-0-9753842637b4@dxdmail.cc>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798201602; l=2750;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=xLFC0pKQMtsCM4jkiTKIeSkfYnE7ELoQYNEt4Ib7Fmc=;
 b=zYxR9vW4mf2eq3Go1lg4DKmo5PUqID3qRQh+9pTvZ0gKBAfjbXhhN3poLmuvFaQBintbJTZ/2
 9yXH/SdXf5nDozO6bP5Ei9UQWxDoCoGjUPMkYv6eUniX+7B5MpBkMj6
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the display controller and describe the Samsung AMSA10FA01
panel on DSI0.

The panel's vci is switched by GPIO 187. After turning it on, the
bootloader and the vendor kernel set up a MAX77816 boost over I2C.
There is no driver for it, so leave vci on.

Drop the dispcc override, which was only needed for simple-framebuffer.

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
 .../boot/dts/qcom/sm8550-samsung-gts9wifi.dts      | 68 ++++++++++++++++++++--
 1 file changed, 63 insertions(+), 5 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
index 4416d481eb76..352ac0b4e20d 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
@@ -79,6 +79,16 @@ switch-lid {
 		};
 	};
 
+	/* Kept on: the MAX77816 boost has no driver to set it up again. */
+	panel_vci: regulator-panel-vci {
+		compatible = "regulator-fixed";
+		regulator-name = "panel_vci";
+		gpio = <&tlmm 187 GPIO_ACTIVE_HIGH>;
+		enable-active-high;
+		regulator-always-on;
+		regulator-boot-on;
+	};
+
 	speaker_vdd: regulator-speaker-vdd {
 		compatible = "regulator-fixed";
 		regulator-name = "speaker_vdd";
@@ -473,11 +483,6 @@ vreg_l3g_1p2: ldo3 {
 	};
 };
 
-/* Keep the bootloader-initialised display clocks for simple-framebuffer. */
-&dispcc {
-	status = "disabled";
-};
-
 &gpi_dma1 {
 	status = "okay";
 };
@@ -678,6 +683,45 @@ &lpass_vamacro {
 	status = "okay";
 };
 
+&mdss {
+	status = "okay";
+};
+
+&mdss_dsi0 {
+	vdda-supply = <&vreg_l3e_1p2>;
+
+	status = "okay";
+
+	panel@0 {
+		compatible = "samsung,amsa10fa01", "anapass,ana38407";
+		reg = <0>;
+
+		pinctrl-0 = <&panel_reset>, <&panel_te>;
+		pinctrl-names = "default";
+
+		vci-supply = <&panel_vci>;
+
+		reset-gpios = <&tlmm 125 GPIO_ACTIVE_LOW>;
+
+		port {
+			panel0_in: endpoint {
+				remote-endpoint = <&mdss_dsi0_out>;
+			};
+		};
+	};
+};
+
+&mdss_dsi0_out {
+	remote-endpoint = <&panel0_in>;
+	data-lanes = <0 1 2 3>;
+};
+
+&mdss_dsi0_phy {
+	vdds-supply = <&vreg_l1e_0p88>;
+
+	status = "okay";
+};
+
 &pcie0 {
 	pinctrl-0 = <&pcie0_default_state>;
 	pinctrl-names = "default";
@@ -905,6 +949,20 @@ hall_cover_n: hall-cover-n-state {
 		bias-disable;
 	};
 
+	panel_reset: panel-reset-state {
+		pins = "gpio125";
+		function = "gpio";
+		drive-strength = <8>;
+		bias-disable;
+	};
+
+	panel_te: panel-te-state {
+		pins = "gpio86";
+		function = "mdp_vsync";
+		drive-strength = <2>;
+		bias-pull-down;
+	};
+
 	tdm0_clk_active: tdm0-clk-active-state {
 		pins = "gpio126";
 		function = "i2s0_sck";

-- 
2.56.1

