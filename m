From: David Heidelberg <david@ixit.cz>
Date: Tue, 01 Dec 2026 11:07:05 +0100
Subject: [PATCH v5 8/9] arm64: dts: qcom: sdm845-samsung-starqltechn:
 Update panel compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-crosshatch-panel-v5-8-fe5a8c0a7fb2@ixit.cz>
References: <20261201-crosshatch-panel-v5-0-fe5a8c0a7fb2@ixit.cz>
In-Reply-To: <20261201-crosshatch-panel-v5-0-fe5a8c0a7fb2@ixit.cz>
To: Dzmitry Sankouski <dsankouski@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Marco Mattiolo <marco.mattiolo@hotmail.it>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Petr Vorel <petr.vorel@gmail.com>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, Abel Vesa <abel.vesa@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1497; i=david@ixit.cz;
 h=from:subject:message-id; bh=mkxVrIpbAVEtMAGbgohHi1tEOw9U/nu44YtOaqkhOKA=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDpxDE5dsuTbWRgXR9YYCdGy6V/zpUsaiGe6Wa
 kwi/fzdG3+JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaw6cQwAKCRBgAj/E00kg
 cjvcD/9i2/Ab9A0eOMJDNOfnzWW7/U0LyDfqfsudb54rn8MKE4TLT84WIscjMdhb5gU5FHkezvK
 GlUdAShufE08xCOQdNM8xAcoGzqRyPpunsApQOOZvGjrPlLcpnTdeIojy1zhu3AywpHu4Z4Uz3j
 mojA6yDgyJHQE1WN6Pj9n0MP1SK9O7Fupmlsov4IWf8D+ckmgdW2up8hecoHvsojvYKEJXYi2br
 P/fbgNf6yo+99gKosu/JWB9FiShacMIrLqlZfGz1ZQb+QDrb2JVUresW8n+vG0Z2Nr120ZKByuN
 XR0+XKto0eU9WqeQJ37f2sr1Sv+MmgrYI0KIVQh8QxPM9+dohmbAi/Kp60lgzZuN0s3/SAMvGev
 qbHNNNjW1dcOnj6KNXOZG2aHthDhxgTq09pGmW5H23Tdq+Qs2t9vbfojyZCmDxGK+nMybZZj7q9
 Iz/UWCwbg3QNcsE8oiz+FsA+C6OY6QuHir0/zr1LF2Tg6nfYmPj62+SdjdTKvS5zHXcj3MpNo3C
 TowTkJ7DEs3HkQnbj5w9XSjs10eJvWQzGfDEs9oE33yktnh50IkYXBHqFDOF0DJEtURSyern31n
 lEpecwVDG/552cmL8KH28MArT7ypS5eUt00JP/mo68vE0Koxrl58cBpukzt4b8z8yGzhA0vnsWJ
 HgaCvONOgmsrJzg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Original compatible describing only the DDIC used, but omit describing
the panel used (Samsung AMB577PX01), which we have no way to detect.

New compatible allows without breaking ABI fixing the inverted reset.

Reviewed-by: Petr Vorel <petr.vorel@gmail.com>
Reviewed-by: Abel Vesa <abel.vesa@oss.qualcomm.com>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-samsung-starqltechn.dts | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-samsung-starqltechn.dts b/arch/arm64/boot/dts/qcom/sdm845-samsung-starqltechn.dts
index bd59f1dcd96dc..c156ed3733b4e 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-samsung-starqltechn.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-samsung-starqltechn.dts
@@ -262,23 +262,23 @@ &mdss {
 	status = "okay";
 };
 
 &mdss_dsi0 {
 	vdda-supply = <&vreg_l26a_1p2>;
 	status = "okay";
 
 	panel@0 {
-		compatible = "samsung,s6e3ha8";
+		compatible = "samsung,s6e3ha8-amb577px01";
 		reg = <0>;
 		vci-supply = <&s2dos05_ldo4>;
 		vddr-supply = <&s2dos05_buck>;
 		vdd3-supply = <&s2dos05_ldo1>;
 		te-gpios = <&tlmm 10 GPIO_ACTIVE_HIGH>;
-		reset-gpios = <&tlmm 6 GPIO_ACTIVE_HIGH>;
+		reset-gpios = <&tlmm 6 GPIO_ACTIVE_LOW>;
 		pinctrl-0 = <&dsi_default &dsi_te>;
 		pinctrl-1 = <&dsi_suspend &dsi_te>;
 		pinctrl-names = "default", "suspend";
 
 		port {
 			panel_in: endpoint {
 				remote-endpoint = <&mdss_dsi0_out>;
 			};

-- 
2.55.0

