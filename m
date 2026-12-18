From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:20 +0200
Subject: [PATCH v16 54/70] arm64: dts: qcom: msm8996-oneplus3t: use the
 MSM8996 Pro SoC description
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-54-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2420;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=9bq4yZIERQKp3P+qfZAiqYkIxSi8p/uSyJ1t0BDJF8Q=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb3AaQXyxu+2xpdxyoUK9ow4SGcuC51E27M7q
 t08oqNfC2qJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9wAAKCRCLPIo+Aiko
 1T3IB/4s5c5LuYAghOqemyC7+sar6r89/cQnn2SpJ642dXEMfyRPadw7shyTj4bqofOzA5a0HaI
 RD1SEqt249IzG1VxhCLQAcE0N4SDIU2OmHmKpDy4L84jCCZVzC4NXo/KvruIghk+28VAR9LD3Ly
 NYofAPTKrBgXVauGU1cFXybHv80iiUCYA467M6f4txW06a9cRb/co3OVDM5s6y9FJeri5vAlpCj
 XBPsaA7jh8GbdGl9haxX7bICLV2ubWPeYhX+ZXalazXvKmxsQ2rODXMBdWhoQrriHuZmEHIOq9V
 Jz6RuOZpMUaEI52lL9uUSB8D7mlGyrq8ulpawmY3TgwetyN8
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OnePlus 3T has an MSM8996 Pro (MSM8996SG), but both OnePlus boards
include msm8996.dtsi through the common file. On the SG SoC IDs
qcom-cpufreq-nvmem puts the speed bin in bits 4-6 of the supported
hardware mask, and no MSM8996 cluster OPP has those bits set, so the 3T
ends up with no CPU OPPs at all. The non-Pro CBF, GPU and CPR tables
are wrong for that silicon as well.

Include the SoC dtsi from the board files, as the Xiaomi boards do, and
have the 3T use msm8996pro.dtsi with the matching compatible. The
OnePlus 3 output is unchanged.

Fixes: 5a134c940cd3 ("arm64: dts: qcom: msm8996: add support for oneplus3(t)")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi | 1 -
 arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts        | 1 +
 arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts       | 3 ++-
 3 files changed, 3 insertions(+), 2 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
index 546ca9fcd9af..fcf5ee35396f 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
@@ -3,7 +3,6 @@
  * Copyright (c) 2022, Harry Austen <hpausten@protonmail.com>
  */
 
-#include "msm8996.dtsi"
 #include "pm8994.dtsi"
 #include "pmi8994.dtsi"
 #include "pmi8996.dtsi"
diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts b/arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts
index 0bb9e3d8f714..3ad5b3f8db27 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts
@@ -5,6 +5,7 @@
 
 /dts-v1/;
 
+#include "msm8996.dtsi"
 #include "msm8996-oneplus-common.dtsi"
 
 / {
diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
index 1d7b27c5aff6..711a757505d0 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
@@ -5,11 +5,12 @@
 
 /dts-v1/;
 
+#include "msm8996pro.dtsi"
 #include "msm8996-oneplus-common.dtsi"
 
 / {
 	model = "OnePlus 3T";
-	compatible = "oneplus,oneplus3t", "qcom,msm8996";
+	compatible = "oneplus,oneplus3t", "qcom,msm8996pro", "qcom,msm8996";
 	chassis-type = "handset";
 	qcom,board-id = <8 0 15811 26>,
 			<8 0 15811 27>,

-- 
2.47.3

