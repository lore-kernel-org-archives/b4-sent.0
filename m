From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:11:59 +0200
Subject: [PATCH v16 33/70] pmdomain: qcom: cprh: add SDM660 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-33-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=8366;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=95EvHBQSsZREby5ne+gHsEnx/2xFPE2FuT3ftQ1oC+w=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb21N673ipVcLSRkXNBkqoHZLrR2ntpFaNvQm
 /gkB78Gy8yJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9tQAKCRCLPIo+Aiko
 1TdQCACfDOLrMy12zz8bVtiInJyZinZcTwuiQih7M+m1aunGi4Wm83IhK9MVxQtbxK0ENX6Smve
 MHdWOicttwpc8bwq/dhdJrq9qWA35u2tcK0R1xTZZUX//kvbSTsPJnaYZhMsTFci9X7237krmQI
 S8EKDhyNcy0XJIKzda1/2dkNxWZ85d2yB9ff/IgkMWChGHjVPeh2Us/tPi9LtO4Q8xJH0oFOxMD
 X/D3LqbI6VFXgLcd2Eu3xmSnnLfeUXy8iGk3mFSntyeuYjxQQTaGfNp6St1o4umKLnxge1XHuOu
 7aoc3DMEil7Zcde4c01AIBv4TC0JNqkkF+dG+0qK5wz84djJ
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

SDM660 has the same CPRh as SDM630, but with five fuse corners on both
clusters and its own reference voltages, adjustments and performance
level to fuse corner maps, voltage limits and fmax frequencies. The RO
scaling factors are the SDM630 ones.

Add the SDM660 description, taken from the vendor configuration.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/Kconfig |   2 +-
 drivers/pmdomain/qcom/cprh.c  | 243 ++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 244 insertions(+), 1 deletion(-)

diff --git a/drivers/pmdomain/qcom/Kconfig b/drivers/pmdomain/qcom/Kconfig
index eaf847b42bcc..04ea5b918afd 100644
--- a/drivers/pmdomain/qcom/Kconfig
+++ b/drivers/pmdomain/qcom/Kconfig
@@ -32,7 +32,7 @@ config QCOM_CPRH
 	select QCOM_CPR_COMMON
 	help
 	  Say Y here to enable support for the CPR-Hardened controllers of
-	  the CPU clusters on MSM8998 and SDM630.
+	  the CPU clusters on MSM8998, SDM630 and SDM660.
 
 	  This driver computes the CPU corner voltages from the fuses, writes
 	  them into the CPU OPP tables and hands the CPRh over to the OSM. If
diff --git a/drivers/pmdomain/qcom/cprh.c b/drivers/pmdomain/qcom/cprh.c
index f1ec892fa8c3..7c5aa6c0fc84 100644
--- a/drivers/pmdomain/qcom/cprh.c
+++ b/drivers/pmdomain/qcom/cprh.c
@@ -1632,6 +1632,248 @@ static const struct cpr_desc sdm630_cpr_desc = {
 	},
 };
 
+static const u8 sdm660_gold_level_fuse_corner[] = {
+	0, 0, 1, 2, 3, 3, 4,
+};
+
+static const int sdm660_gold_ceiling_uV[] = {
+	724000, 724000, 788000, 868000, 988000, 988000, 1068000,
+};
+
+static const int sdm660_gold_floor_uV[] = {
+	588000, 596000, 652000, 712000, 744000, 784000, 844000,
+};
+
+static const int sdm660_gold_range_uV[] = {
+	40000, 40000, 40000, 40000, 66000, 66000, 40000,
+};
+
+static const struct cprh_speed_bin sdm660_gold_speed_bins[] = {
+	{
+		.bins = BIT(0),
+		.fmax_khz = { 1113600, 1401600, 1747200, 2150400, 2457600 },
+	}, {
+		.bins = BIT(1) | BIT(3) | BIT(4),
+		.fmax_khz = { 1113600, 1401600, 1747200, 2150400, 2208000 },
+	},
+};
+
+static const struct cpr_thread_desc sdm660_thread_gold = {
+	.level_fuse_corner = sdm660_gold_level_fuse_corner,
+	.num_levels = ARRAY_SIZE(sdm660_gold_level_fuse_corner),
+	.ceiling_uV = sdm660_gold_ceiling_uV,
+	.floor_uV = sdm660_gold_floor_uV,
+	.range_uV = sdm660_gold_range_uV,
+	.speed_bins = sdm660_gold_speed_bins,
+	.num_speed_bins = ARRAY_SIZE(sdm660_gold_speed_bins),
+	.controller_id = 0,
+	.hw_tid = 0,
+	.ro_scaling_factor = sdm630_gold_scaling_factor,
+	.ro_scaling_factor_common = true,
+	.sensor_range_start = 0,
+	.sensor_range_end = 9,
+	.init_voltage_step = 10000,
+	.init_voltage_width = 6,
+	.step_quot_init_min = 12,
+	.step_quot_init_max = 14,
+	.num_fuse_corners = 5,
+	.fuse_corner_data = (struct fuse_corner_data[]){
+		{
+			.ref_uV = 724000,
+			.max_uV = 724000,
+			.min_uV = 596000,
+			.volt_cloop_adjust = -22000,
+			.volt_oloop_adjust = 16000,
+			.quot_offset = 0,
+			.quot_scale = 1,
+			.quot_adjust = 0,
+			.quot_offset_scale = 5,
+			.quot_offset_adjust = 0,
+		},
+		{
+			.ref_uV = 788000,
+			.max_uV = 788000,
+			.min_uV = 652000,
+			.volt_cloop_adjust = -9000,
+			.volt_oloop_adjust = 27000,
+			.quot_offset = 0,
+			.quot_scale = 1,
+			.quot_adjust = 0,
+			.quot_offset_scale = 5,
+			.quot_offset_adjust = 0,
+		},
+		{
+			.ref_uV = 868000,
+			.max_uV = 868000,
+			.min_uV = 712000,
+			.volt_cloop_adjust = -7000,
+			.volt_oloop_adjust = 39000,
+			.quot_offset = 0,
+			.quot_scale = 1,
+			.quot_adjust = 0,
+			.quot_offset_scale = 5,
+			.quot_offset_adjust = 0,
+		},
+		{
+			.ref_uV = 988000,
+			.max_uV = 988000,
+			.min_uV = 784000,
+			.volt_cloop_adjust = -2000,
+			.volt_oloop_adjust = 39000,
+			.quot_offset = 0,
+			.quot_scale = 1,
+			.quot_adjust = 0,
+			.quot_offset_scale = 5,
+			.quot_offset_adjust = 0,
+		},
+		{
+			.ref_uV = 1068000,
+			.max_uV = 1068000,
+			.min_uV = 844000,
+			.volt_cloop_adjust = 11000,
+			.volt_oloop_adjust = 20000,
+			.quot_offset = 0,
+			.quot_scale = 1,
+			.quot_adjust = 0,
+			.quot_offset_scale = 5,
+			.quot_offset_adjust = 0,
+		},
+	},
+};
+
+static const u8 sdm660_silver_level_fuse_corner[] = {
+	0, 0, 1, 2, 3, 4, 4, 4,
+};
+
+static const int sdm660_silver_ceiling_uV[] = {
+	724000, 724000, 724000, 788000, 868000, 1068000, 1068000, 1068000,
+};
+
+static const int sdm660_silver_floor_uV[] = {
+	588000, 588000, 596000, 652000, 712000, 744000, 784000, 844000,
+};
+
+static const int sdm660_silver_range_uV[] = {
+	32000, 32000, 32000, 40000, 44000, 40000, 40000, 40000,
+};
+
+static const struct cprh_speed_bin sdm660_silver_speed_bins[] = {
+	{
+		.bins = BIT(0) | BIT(1) | BIT(3) | BIT(4),
+		.fmax_khz = { 633600, 902400, 1113600, 1401600, 1843200 },
+	},
+};
+
+static const struct cpr_thread_desc sdm660_thread_silver = {
+	.level_fuse_corner = sdm660_silver_level_fuse_corner,
+	.num_levels = ARRAY_SIZE(sdm660_silver_level_fuse_corner),
+	.ceiling_uV = sdm660_silver_ceiling_uV,
+	.floor_uV = sdm660_silver_floor_uV,
+	.range_uV = sdm660_silver_range_uV,
+	.speed_bins = sdm660_silver_speed_bins,
+	.num_speed_bins = ARRAY_SIZE(sdm660_silver_speed_bins),
+	.controller_id = 1,
+	.hw_tid = 0,
+	.ro_scaling_factor = sdm630_silver_scaling_factor,
+	.ro_scaling_factor_common = true,
+	.sensor_range_start = 0,
+	.sensor_range_end = 6,
+	.init_voltage_step = 10000,
+	.init_voltage_width = 6,
+	.step_quot_init_min = 12,
+	.step_quot_init_max = 14,
+	.num_fuse_corners = 5,
+	.fuse_corner_data = (struct fuse_corner_data[]){
+		{
+			.ref_uV = 644000,
+			.max_uV = 724000,
+			.min_uV = 588000,
+			.volt_cloop_adjust = -32000,
+			.volt_oloop_adjust = -4000,
+			.quot_offset = 0,
+			.quot_scale = 1,
+			.quot_adjust = 0,
+			.quot_offset_scale = 5,
+			.quot_offset_adjust = 0,
+		},
+		{
+			.ref_uV = 724000,
+			.max_uV = 724000,
+			.min_uV = 596000,
+			.volt_cloop_adjust = -30000,
+			.volt_oloop_adjust = 4000,
+			.quot_offset = 0,
+			.quot_scale = 1,
+			.quot_adjust = 0,
+			.quot_offset_scale = 5,
+			.quot_offset_adjust = 0,
+		},
+		{
+			.ref_uV = 788000,
+			.max_uV = 788000,
+			.min_uV = 652000,
+			.volt_cloop_adjust = -29000,
+			.volt_oloop_adjust = 7000,
+			.quot_offset = 0,
+			.quot_scale = 1,
+			.quot_adjust = 0,
+			.quot_offset_scale = 5,
+			.quot_offset_adjust = 0,
+		},
+		{
+			.ref_uV = 868000,
+			.max_uV = 868000,
+			.min_uV = 712000,
+			.volt_cloop_adjust = -23000,
+			.volt_oloop_adjust = 19000,
+			.quot_offset = 0,
+			.quot_scale = 1,
+			.quot_adjust = 0,
+			.quot_offset_scale = 5,
+			.quot_offset_adjust = 0,
+		},
+		{
+			.ref_uV = 1068000,
+			.max_uV = 1068000,
+			.min_uV = 844000,
+			.volt_cloop_adjust = -21000,
+			.volt_oloop_adjust = -8000,
+			.quot_offset = 0,
+			.quot_scale = 1,
+			.quot_adjust = 0,
+			.quot_offset_scale = 5,
+			.quot_offset_adjust = 0,
+		},
+	},
+};
+
+static const struct cpr_desc sdm660_cpr_desc = {
+	.num_threads = 2,
+	.apm_threshold = 872000,
+	.apm_crossover = 872000,
+	.apm_hysteresis = 20000,
+	.cpr_base_voltage = 400000,
+	.timer_delay_us = 5000,
+	.timer_cons_up = 0,
+	.timer_cons_down = 2,
+	.up_threshold = 2,
+	.down_threshold = 2,
+	.idle_clocks = 15,
+	.count_mode = CPR3_CPR_CTL_COUNT_MODE_ALL_AT_ONCE_MIN,
+	.count_repeat = 14,
+	.gcnt_us = 1,
+	.vreg_step = 4000,
+	.vreg_step_up_limit = 1,
+	.vreg_step_down_limit = 1,
+	.vdd_settle_time_us = 33,
+	.corner_settle_time_us = 5,
+	.reset_step_quot_loop_en = true,
+	.threads = (const struct cpr_thread_desc *[]) {
+		&sdm660_thread_gold,
+		&sdm660_thread_silver,
+	},
+};
+
 static void cpr_pd_detach_dev(struct generic_pm_domain *domain,
 			      struct device *dev)
 {
@@ -2097,6 +2339,7 @@ static DEFINE_SIMPLE_DEV_PM_OPS(cprh_pm_ops, cpr_suspend, cpr_resume);
 static const struct of_device_id cprh_match_table[] = {
 	{ .compatible = "qcom,msm8998-cprh", .data = &msm8998_cpr_desc },
 	{ .compatible = "qcom,sdm630-cprh", .data = &sdm630_cpr_desc },
+	{ .compatible = "qcom,sdm660-cprh", .data = &sdm660_cpr_desc },
 	{ }
 };
 MODULE_DEVICE_TABLE(of, cprh_match_table);

-- 
2.47.3

