From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:06 +0200
Subject: [PATCH v16 40/70] pmdomain: qcom: cpr3-gfx: interpolate the
 MSM8996 open-loop voltages
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-40-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2308;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=ZHpuTdWUEWSvOTssEkaLAtYdDobOrYVB/S56gkGcxQk=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb25y+1MhXLYtf3IkAZS0oZ0puLy631NkmbPf
 aRC6+egu12JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9uQAKCRCLPIo+Aiko
 1XVfB/0XhnztIloqsY6gvYFbZSHFc+9d02sukZ7GHxMvUqiE1AYJQA81vBj76KjSX+d9UPBipIf
 3AtEH9p/H55mtoeML7Reb+dpqjndH7DW9p3LgPLESRvOByVvUeNROapPiOILdaeL7ez57J08aLX
 HUxuZgil1qTn/+YKi20y8FeARCaq3vOhBAw4nbsBkM2YefwsZP4IbfyKPbFhWAYKc8exqWkDTw8
 1YwiTMRFb/3IdWDMxaO2NjlNX3COMxwJy05zskaWTFNZDS7HPUIpI2V/Uv0EMR/jNzpFROGIAjI
 z4BCAP4lVS0tmGGBSfsdeSPk8fH5B7yWflU7ItcL0aM68oFN
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MSM8996 and MSM8996Pro run every corner at the open-loop voltage of the
highest corner of its fuse corner, with the fuse corner limit as the
ceiling. The corners below the top of a fuse corner run too high: at
214 MHz the voltage may reach 745 mV, where the vendor kernel never
goes above 670 mV.

The vendor kernel interpolates the open-loop voltages between the fuse
corners on both, and caps each corner with its own ceiling, the same as
on MSM8998. Do the same, with the vendor ceilings.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/cpr3-gfx.c | 17 +++++++++++++++++
 1 file changed, 17 insertions(+)

diff --git a/drivers/pmdomain/qcom/cpr3-gfx.c b/drivers/pmdomain/qcom/cpr3-gfx.c
index d0322ac87121..e45c3fed4984 100644
--- a/drivers/pmdomain/qcom/cpr3-gfx.c
+++ b/drivers/pmdomain/qcom/cpr3-gfx.c
@@ -928,6 +928,17 @@ static const int msm8996_gfx_oloop_adjust[][CPR_GFX_NUM_FUSE_CORNERS] = {
 	{ -70000,      0,      0,      0 },
 };
 
+/* One row per fusing revision group */
+static const int msm8996_gfx_ceiling[] = {
+	670000, 670000, 745000, 825000, 905000, 960000, 1015000,
+	670000, 670000, 745000, 825000, 905000, 960000, 1015000,
+	670000, 670000, 745000, 825000, 905000, 960000, 1015000,
+};
+
+static const int msm8996pro_gfx_ceiling[] = {
+	670000, 670000, 745000, 825000, 905000, 960000, 1015000, 1065000,
+};
+
 static const int msm8996pro_gfx_oloop_adjust[][CPR_GFX_NUM_FUSE_CORNERS] = {
 	{ -85000, -15000, -15000, -40000 },
 };
@@ -1098,6 +1109,9 @@ static const struct cpr_desc msm8996_gfx_cpr_desc = {
 	.vreg_step_fixed = 5000,
 	.oloop_adjust = msm8996_gfx_oloop_adjust,
 	.rev_group = { 0, 1, 1, 2, 2, 2, 2, 2 },
+	.num_corners = ARRAY_SIZE(msm8996_gfx_level_fuse_corner),
+	.ceiling = msm8996_gfx_ceiling,
+	.interpolate = true,
 	.cl = &msm8996_gfx_cl_desc,
 	.aging = {
 		.sensor = {
@@ -1202,6 +1216,9 @@ static const struct cpr_desc msm8996pro_gfx_cpr_desc = {
 	.cpr_max_voltage = 1065000,
 	.vreg_step_fixed = 5000,
 	.oloop_adjust = msm8996pro_gfx_oloop_adjust,
+	.num_corners = ARRAY_SIZE(msm8996pro_gfx_level_fuse_corner),
+	.ceiling = msm8996pro_gfx_ceiling,
+	.interpolate = true,
 	.cl = &msm8996pro_gfx_cl_desc,
 	.aging = {
 		.sensor = {

-- 
2.47.3

