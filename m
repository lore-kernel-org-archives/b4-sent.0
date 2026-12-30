From: Vladlen Grachev <webholt@gmail.com>
Date: Wed, 30 Dec 2026 19:50:19 +0000
Subject: [PATCH 3/4] arm64: dts: qcom: msm8996-oneplus: Add the display
 panel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-op3t-panel-v1-3-86800fa5ea80@gmail.com>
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
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Yassine Oudjana <y.oudjana@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798660278; l=2887;
 i=webholt@gmail.com; s=20261029; h=from:subject:message-id;
 bh=k6IxAnXkLXYJ9kr3JYjbFUNA/twwsdy4l3DBoHXVRsc=;
 b=jldwqhLr6cQnTQ7IyFoT73eeBHmk1jHVNTD22tfnUvSlt7ftUcBhQKC4C87fjm28lI+nsAaf5
 frx0MP0S2HyBg2fqak/gf8+LfvX7Q6MsANlv3yroHo+KbPH62YTlFop
X-Developer-Key: i=webholt@gmail.com; a=ed25519;
 pk=8kq937AiLEx3pRQ9J+BUXm28cQqT4RyMTPY5dyb04kc=
X-Endpoint-Received: by B4 Relay for webholt@gmail.com/20261029 with auth_id=1356
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the DSI panel and enable DSI0 and its PHY again, now that
something is connected to them. Set the panel compatible for the
OnePlus 3, which uses the Samsung S6E3FA3, and for the OnePlus 3T,
which was made with either the S6E3FA3 or the S6E3FA5. The 3T dts uses
the S6E3FA5.

The panel node is based on the one from the msm8996 mainline fork.

Link: https://gitlab.com/msm8996-mainline/linux/-/commit/3f7e1778d22dfd098a85bea3df258289a0ee28b6
Co-developed-by: Yassine Oudjana <y.oudjana@protonmail.com>
Signed-off-by: Yassine Oudjana <y.oudjana@protonmail.com>
Signed-off-by: Vladlen Grachev <webholt@gmail.com>
---
 .../boot/dts/qcom/msm8996-oneplus-common.dtsi      | 23 ++++++++++++++++++++++
 arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts      |  4 ++++
 arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts     |  4 ++++
 3 files changed, 31 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
index 546ca9fcd9af..bc71e523f979 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
@@ -189,14 +189,37 @@ &mdss {
 &mdss_dsi0 {
 	vdda-supply = <&vreg_l2a_1p25>;
 	vcca-supply = <&vreg_l22a_3p0>;
+	status = "okay";
+
+	panel: panel@0 {
+		reg = <0>;
+
+		vddio-supply = <&vreg_l18a_3p3>;
+		vdda-supply = <&vreg_s5a_2p15>;
+
+		enable-gpios = <&tlmm 26 GPIO_ACTIVE_HIGH>;
+		reset-gpios = <&tlmm 8 GPIO_ACTIVE_LOW>;
+
+		pinctrl-0 = <&mdss_dsi_active &mdss_te>;
+		pinctrl-1 = <&mdss_dsi_suspend &mdss_te>;
+		pinctrl-names = "default", "sleep";
+
+		port {
+			panel_in: endpoint {
+				remote-endpoint = <&mdss_dsi0_out>;
+			};
+		};
+	};
 };
 
 &mdss_dsi0_out {
 	data-lanes = <0 1 2 3>;
+	remote-endpoint = <&panel_in>;
 };
 
 &mdss_dsi0_phy {
 	vcca-supply = <&vreg_l28a_0p925>;
+	status = "okay";
 };
 
 &mmcc {
diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts b/arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts
index 0bb9e3d8f714..211af9708841 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts
@@ -39,6 +39,10 @@ &mss_pil {
 	status = "okay";
 };
 
+&panel {
+	compatible = "samsung,s6e3fa3";
+};
+
 &slpi_pil {
 	firmware-name = "qcom/msm8996/oneplus3/slpi.mbn";
 	px-supply = <&vreg_lvs2a>;
diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
index 1d7b27c5aff6..ab47d95467db 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
@@ -40,6 +40,10 @@ &mss_pil {
 	status = "okay";
 };
 
+&panel {
+	compatible = "samsung,s6e3fa5";
+};
+
 &slpi_pil {
 	firmware-name = "qcom/msm8996/oneplus3t/slpi.mbn";
 	px-supply = <&vreg_lvs2a>;

-- 
2.56.1

