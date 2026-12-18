From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:24 +0200
Subject: [PATCH v16 58/70] arm64: dts: qcom: apq8096sg-db820c: raise the
 GPU rail limit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-58-34de6f321794@oss.qualcomm.com>
References: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
In-Reply-To: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jordan Crouse <jordan@cosmicpenguin.net>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Oleksij Rempel <o.rempel@pengutronix.de>, 
 Jon Hunter <jonathanh@nvidia.com>, 
 Romain Gantois <romain.gantois@bootlin.com>, 
 Robert Marko <robimarko@gmail.com>, Bjorn Andersson <andersson@kernel.org>, 
 Lee Jones <lee@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Ulf Hansson <ulfh@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Ilia Lin <ilia.lin@kernel.org>, Harry Austen <hpausten@protonmail.com>, 
 Yassine Oudjana <y.oudjana@protonmail.com>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, mfd@lists.linux.dev, 
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1022;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=tZE135czk4qdE6TGoGH6D4PaJSXr4Gt+uryovdPVmtw=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb3Ca9y/I61zdFYFt7GIPtdLLsmfIeDtpoP6A
 O+AxPn3S9OJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9wgAKCRCLPIo+Aiko
 1ViPB/9y93WMlF1BunOo3LQn2hh3TWzeFnHZNfGuokT2E3WYAkrwjzscXQCgEjHJEjCsO9JIqG1
 4KD5i+7ig7/8NT/5IpHfhOHSF9gf7rjRDsd2Wgq/0hTbyHkMHrGeR9HWDR9GoSBd9teKxm7lApi
 hVVo2aLFT9lqnDWiW0r0yDn15bCtPY/MyZgmHLfIJrg65kPl30AbETO4Ffm+YHbA+dB9u/IZOc/
 rTRu+H7uLMVoUb9lqZJlXbgfKYBzgZJ3vi/IoBy4mKy2HK/i6FVeMSzsRhaOV/lDcsNBu5kn0R3
 cG9+Sx1jUEb3pkCpOvD1sPYBKQW6R3nqfMIi7rSTBjF054/0
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SG variant inherits the 1015 mV VDD_GFX limit of the APQ8096 board,
but the MSM8996 Pro GPU is characterized up to 1065 mV for its 652.8 MHz
corner, the limit the vendor DT uses for that SoC. Once the GFX CPR
scales the rail, the top corner can ask for more than the regulator
allows.

Raise the limit to 1065 mV, as the Xiaomi MSM8996 Pro boards already do.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/apq8096sg-db820c.dts | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/apq8096sg-db820c.dts b/arch/arm64/boot/dts/qcom/apq8096sg-db820c.dts
index f3ab5a7c6e53..0ac7e9e20517 100644
--- a/arch/arm64/boot/dts/qcom/apq8096sg-db820c.dts
+++ b/arch/arm64/boot/dts/qcom/apq8096sg-db820c.dts
@@ -13,3 +13,7 @@ / {
 	compatible = "arrow,apq8096sg-db820c", "arrow,apq8096-db820c",
 		"qcom,apq8096-sbc", "qcom,apq8096sg", "qcom,apq8096";
 };
+
+&vdd_gfx {
+	regulator-max-microvolt = <1065000>;
+};

-- 
2.47.3

