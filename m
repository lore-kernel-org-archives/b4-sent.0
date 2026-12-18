From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:02 +0200
Subject: [PATCH v16 36/70] pmdomain: qcom: cpr3-gfx: compensate for silicon
 aging
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-36-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=13418;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=5ZB0ndCl4ZeM74nt75lI/oSTe5UVQjUFrwnSIJ8Hxro=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb22bF1zPmTG5a0xZm+t9nCs4MBVlSn/BdHL7
 Wwv3qUBMDuJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9tgAKCRCLPIo+Aiko
 1RAvB/9yG8qj37drxDTzvLKPvXpqyC23QRqmbuyLuxgFCdQ1Gqe42qYzVhTEPP2Frs7PLpeYs15
 b52o1Vqot2vFn3O6BxvU2tvyM3SRDiOsgQfTp+ESzolDvKxJJXE2TWiXqZE7eb2a7A7DDpKApGg
 8Jh0OuoN85NPkDCPA9Yfw5pGh9tf7O0Mmzdw3s5O01BPBKkjo6qasqRk1jw1q48fX2F0L+aT6j8
 nAhNDNTs923u7Z5bi//4B9P2YARLq6zO5vh0lUfoxCnNKhmJK1J9+ripPMVOvF33W/iEdeuaCX7
 LPeBOSQHmX7EwLWtXep7Mp7RtF7gQluoC6y3ieBrvXYfbdBq
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GFX CPR targets the quotients the part had at the factory. As the
part ages, the closed loop settles closer to the edge than the vendor
driver allows.

Measure the aging sensor once, as the vendor driver does. The first
time the GPU runs a corner up to the 510 MHz one whose ceiling is not
above 905 mV, force the rail to PWM, move it to 905 mV and compare the
sensor reading with the fused initial difference. The resulting margin,
capped at 15 mV, raises the target quotients of every corner. On
MSM8996Pro it also raises the open-loop voltages and the closed-loop
floors. Until the measurement is done, or if it fails, the corners
carry the largest margin. MSM8996 compensates only from fusing revision
3 on. Without the closed loop the sensor cannot be measured, and only
the open-loop part of the full margin applies.

The rail is moved outside a corner switch for the measurement, so the
voltage and mem-acc sequencing is split out of the corner commit. The
margin is applied by rebuilding the corners, so the corner init clears
the table and frees its temporary data, which makes it safe to run
again.

On a db820c (fusing revision 4, fused difference 12) two boots measured
19 and 20, giving margins of 2.4 and 2.7 mV.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/cpr3-gfx.c | 277 +++++++++++++++++++++++++++++++++++----
 1 file changed, 251 insertions(+), 26 deletions(-)

diff --git a/drivers/pmdomain/qcom/cpr3-gfx.c b/drivers/pmdomain/qcom/cpr3-gfx.c
index ea4d04f38318..765b133b6d65 100644
--- a/drivers/pmdomain/qcom/cpr3-gfx.c
+++ b/drivers/pmdomain/qcom/cpr3-gfx.c
@@ -68,6 +68,8 @@ struct cpr_thread_desc {
 #define CPR_GFX_LIMITATION_UNSUPPORTED		2
 #define CPR_GFX_LIMITATION_NO_CPR		3
 
+#define CPR_GFX_AGING_TRIES			5
+
 struct cpr_cl_corner_data {
 	u16 quot[CPR3_RO_COUNT];
 };
@@ -92,6 +94,30 @@ struct cpr_cl_desc {
 	const int *floor_range;
 };
 
+/**
+ * struct cpr_gfx_aging_desc - silicon aging compensation parameters
+ * @sensor:      aging sensor parameters
+ * @min_rev:     lowest fusing revision compensating aging
+ * @level:       highest corner level the aging sensor is measured at
+ * @ref_uV:      rail voltage of the aging measurement
+ * @max_uV:      largest aging margin, 0 for no aging compensation
+ * @ro_scale:    aging sensor RO scaling factor in quotient per V
+ * @diff_step:   quotient per step of the fused initial aging difference
+ * @diff_width:  bit-width of the fused initial aging difference
+ * @oloop:       the aging margin also raises the open-loop voltages
+ */
+struct cpr_gfx_aging_desc {
+	struct cpr3_aging_desc sensor;
+	u8 min_rev;
+	u8 level;
+	int ref_uV;
+	int max_uV;
+	int ro_scale;
+	int diff_step;
+	int diff_width;
+	bool oloop;
+};
+
 /**
  * struct cpr_desc - CPR controller description
  * @min_soc_version:      lowest SoC version the parameters apply to, 0 for any
@@ -103,6 +129,7 @@ struct cpr_cl_desc {
  * @oloop_adjust:         per fusing-revision-group open-loop adjustments
  * @rev_group:            fusing revision to @oloop_adjust row
  * @cl:                   closed-loop parameters, NULL for open-loop only
+ * @aging:                silicon aging compensation parameters
  */
 struct cpr_desc {
 	u32			min_soc_version;
@@ -114,6 +141,7 @@ struct cpr_desc {
 	u16			vreg_step_fixed;
 	const struct cpr_thread_desc **threads;
 	const struct cpr_cl_desc *cl;
+	struct cpr_gfx_aging_desc aging;
 };
 
 struct cpr_drv;
@@ -147,6 +175,9 @@ struct cpr_drv {
 	struct clk_bulk_data	clks[3];
 	int			irq;
 	bool			cloop;
+	bool			aging_pending;
+	int			aging_uV;
+	int			aging_init_diff;
 
 	struct cpr_thread	*threads;
 
@@ -219,6 +250,42 @@ static int cpr_post_voltage(struct cpr_thread *thread,
 	return 0;
 }
 
+static int cpr_gfx_set_vdd(struct cpr_thread *thread, int new_uV,
+			   int fuse_level)
+{
+	struct cpr_drv *drv = thread->drv;
+	enum voltage_change_dir dir;
+	int ret;
+
+	if (new_uV == drv->last_uV && fuse_level == drv->fuse_level_set)
+		return 0;
+
+	dir = new_uV < drv->last_uV ? DOWN : UP;
+
+	ret = cpr_pre_voltage(thread, dir, fuse_level);
+	if (ret)
+		return ret;
+
+	ret = regulator_set_voltage(drv->vreg, new_uV, new_uV);
+	if (ret) {
+		int now_uV = regulator_get_voltage(drv->vreg);
+
+		dev_err_ratelimited(drv->dev, "failed to set voltage %d: %d\n",
+				    new_uV, ret);
+		if (now_uV > 0)
+			drv->last_uV = now_uV;
+		return ret;
+	}
+
+	ret = cpr_post_voltage(thread, dir, fuse_level);
+	if (ret)
+		return ret;
+
+	drv->last_uV = new_uV;
+
+	return 0;
+}
+
 /**
  * cpr_commit_state() - apply the currently selected corner
  * @thread: CPR thread
@@ -233,7 +300,6 @@ static int cpr_commit_state(struct cpr_thread *thread)
 {
 	struct cpr_drv *drv = thread->drv;
 	struct cpr_corner *corner = thread->corner;
-	enum voltage_change_dir dir;
 	int fuse_level, new_uV, ret;
 
 	fuse_level = corner->corner.fuse_corner - &thread->fuse_corners[0];
@@ -254,36 +320,91 @@ static int cpr_commit_state(struct cpr_thread *thread)
 	if (drv->cloop)
 		cpr3_loop_enable(&drv->loop, false);
 
-	if (new_uV != drv->last_uV || fuse_level != drv->fuse_level_set) {
-		dir = new_uV < drv->last_uV ? DOWN : UP;
+	ret = cpr_gfx_set_vdd(thread, new_uV, fuse_level);
+	if (ret)
+		return ret;
 
-		ret = cpr_pre_voltage(thread, dir, fuse_level);
-		if (ret)
-			return ret;
+	if (drv->cloop)
+		cpr_cl_start(thread);
 
-		ret = regulator_set_voltage(drv->vreg, new_uV, new_uV);
-		if (ret) {
-			int now_uV = regulator_get_voltage(drv->vreg);
+	return 0;
+}
 
-			dev_err_ratelimited(drv->dev,
-					    "failed to set voltage %d: %d\n",
-					    new_uV, ret);
-			if (now_uV > 0)
-				drv->last_uV = now_uV;
-			return ret;
-		}
+static int cpr3_corner_init(struct cpr_thread *thread);
 
-		ret = cpr_post_voltage(thread, dir, fuse_level);
-		if (ret)
-			return ret;
+/*
+ * The aging sensor is measured once, at the aging reference voltage, the
+ * first time the GPU runs a corner up to the aging one whose ceiling is not
+ * above the reference.
+ */
+static bool cpr_gfx_aging_ready(struct cpr_thread *thread)
+{
+	struct cpr_drv *drv = thread->drv;
+	const struct cpr_gfx_aging_desc *aging = &drv->desc->aging;
+
+	return drv->aging_pending && thread->corner &&
+	       thread->corner - thread->corners < aging->level &&
+	       aging->level <= thread->num_corners &&
+	       thread->corner->corner.uV <= aging->ref_uV;
+}
 
-		drv->last_uV = new_uV;
+static void cpr_gfx_aging(struct cpr_thread *thread)
+{
+	struct cpr_drv *drv = thread->drv;
+	const struct cpr_gfx_aging_desc *aging = &drv->desc->aging;
+	struct cpr_corner *ref = &thread->corners[aging->level - 1];
+	unsigned int sensor = aging->sensor.sensor, tries, mode;
+	int diff, ret;
+
+	if (readl(drv->loop.base + CPR3_REG_SENSOR_MASK_READ(sensor / 32)) &
+	    BIT(sensor % 32))
+		return;
+
+	ret = regulator_get_mode(drv->vreg);
+	mode = ret;
+	if (ret > 0)
+		ret = regulator_set_mode(drv->vreg, REGULATOR_MODE_NORMAL);
+	if (ret) {
+		dev_warn(drv->dev, "cannot force PWM, keeping the full aging margin: %d\n",
+			 ret);
+		drv->aging_pending = false;
+		return;
 	}
 
-	if (drv->cloop)
-		cpr_cl_start(thread);
+	cpr3_loop_enable(&drv->loop, false);
 
-	return 0;
+	ret = cpr_gfx_set_vdd(thread, aging->ref_uV,
+			      ref->corner.fuse_corner - thread->fuse_corners);
+	if (ret) {
+		regulator_set_mode(drv->vreg, mode);
+		return;
+	}
+
+	for (tries = 0; tries < CPR_GFX_AGING_TRIES; tries++) {
+		ret = cpr3_loop_measure_aging(&drv->loop, &aging->sensor, &diff);
+		if (!ret || ret == -EAGAIN)
+			break;
+	}
+
+	regulator_set_mode(drv->vreg, mode);
+
+	if (ret == -EAGAIN)
+		return;
+
+	drv->aging_pending = false;
+	if (ret) {
+		dev_err(drv->dev, "aging measurement failed: %d\n", ret);
+		return;
+	}
+
+	drv->aging_uV = max_t(s64, div_s64((s64)(diff - drv->aging_init_diff) *
+					   1000000, aging->ro_scale), 0);
+	dev_info(drv->dev, "aging quotient difference %d (fused %d), margin %d uV\n",
+		 diff, drv->aging_init_diff, min(drv->aging_uV, aging->max_uV));
+
+	ret = cpr3_corner_init(thread);
+	if (ret)
+		dev_err(drv->dev, "failed to apply the aging margin: %d\n", ret);
 }
 
 static unsigned int cpr_get_cur_perf_state(struct cpr_thread *thread)
@@ -330,6 +451,9 @@ static int cpr_set_performance_state(struct generic_pm_domain *domain,
 
 	thread->corner = corner;
 
+	if (cpr_gfx_aging_ready(thread))
+		cpr_gfx_aging(thread);
+
 	ret = cpr_commit_state(thread);
 	if (ret) {
 		thread->corner = old;
@@ -448,13 +572,46 @@ static void cpr_cl_corner_init(struct cpr_drv *drv, struct cpr_corner *corner,
 	}
 }
 
+static void cpr_gfx_corner_aging(struct cpr_thread *thread)
+{
+	struct cpr_drv *drv = thread->drv;
+	const struct cpr_desc *desc = drv->desc;
+	const struct cpr_gfx_aging_desc *aging = &desc->aging;
+	int margin = min(drv->aging_uV, aging->max_uV), oloop = 0;
+	unsigned int c, i;
+
+	if (margin <= 0)
+		return;
+
+	if (aging->oloop)
+		oloop = roundup(margin, (int)drv->vreg_step);
+
+	for (c = 0; c < thread->num_corners; c++) {
+		struct cpr_corner *corner = &thread->corners[c];
+
+		for (i = 0; desc->cl && i < CPR3_RO_COUNT; i++)
+			if (!(corner->ro_mask & BIT(i)))
+				corner->quot[i] +=
+					cpr_quot_adjustment(desc->cl->ro_scale[i],
+							    margin);
+		if (!oloop)
+			continue;
+
+		corner->corner.uV = min(corner->corner.uV + oloop,
+					corner->corner.max_uV);
+		corner->cl_floor_uV = min(corner->cl_floor_uV + oloop,
+					  corner->corner.uV);
+		corner->last_uV = corner->corner.uV;
+	}
+}
+
 static int cpr3_corner_init(struct cpr_thread *thread)
 {
 	struct cpr_drv *drv = thread->drv;
 	const struct cpr_desc *desc = drv->desc;
 	struct fuse_corner *fuse;
 	struct cpr_corner *corner, *prev_corner, *end;
-	struct corner_data *cdata;
+	struct corner_data *cdata __free(kfree) = NULL;
 	const struct cpr_thread_desc *tdesc = thread->desc;
 	struct dev_pm_opp *opp;
 	unsigned long freq;
@@ -465,11 +622,12 @@ static int cpr3_corner_init(struct cpr_thread *thread)
 	prev_corner = &thread->corners[0];
 	end = &corner[thread->num_corners - 1];
 
-	cdata = devm_kcalloc(drv->dev, thread->num_corners,
-			     sizeof(struct corner_data), GFP_KERNEL);
+	cdata = kcalloc(thread->num_corners, sizeof(*cdata), GFP_KERNEL);
 	if (!cdata)
 		return -ENOMEM;
 
+	memset(thread->corners, 0, thread->num_corners * sizeof(*thread->corners));
+
 	for (level = 1; level <= thread->num_corners; level++) {
 		opp = dev_pm_opp_find_level_exact(&thread->pd.dev, level);
 		if (IS_ERR(opp))
@@ -543,6 +701,8 @@ static int cpr3_corner_init(struct cpr_thread *thread)
 		prev_corner = corner;
 	}
 
+	cpr_gfx_corner_aging(thread);
+
 	return 0;
 }
 
@@ -703,6 +863,20 @@ static const struct cpr_desc msm8996_gfx_cpr_desc = {
 	.oloop_adjust = msm8996_gfx_oloop_adjust,
 	.rev_group = { 0, 1, 1, 2, 2, 2, 2, 2 },
 	.cl = &msm8996_gfx_cl_desc,
+	.aging = {
+		.sensor = {
+			.sensor = 29,
+			.bypass_mask = { GENMASK(23, 0) },
+			.gcnt_scale = 1500,
+		},
+		.min_rev = 3,
+		.level = 5,
+		.ref_uV = 905000,
+		.max_uV = 15000,
+		.ro_scale = 2950,
+		.diff_step = 2,
+		.diff_width = 6,
+	},
 	.threads = (const struct cpr_thread_desc *[]) {
 		&msm8996_gfx_thread_gfx,
 	},
@@ -792,6 +966,20 @@ static const struct cpr_desc msm8996pro_gfx_cpr_desc = {
 	.cpr_max_voltage = 1065000,
 	.vreg_step_fixed = 5000,
 	.oloop_adjust = msm8996pro_gfx_oloop_adjust,
+	.aging = {
+		.sensor = {
+			.sensor = 29,
+			.bypass_mask = { GENMASK(23, 0) },
+			.gcnt_scale = 1500,
+		},
+		.level = 5,
+		.ref_uV = 905000,
+		.max_uV = 15000,
+		.ro_scale = 2950,
+		.diff_step = 2,
+		.diff_width = 6,
+		.oloop = true,
+	},
 	.threads = (const struct cpr_thread_desc *[]) {
 		&msm8996pro_gfx_thread_gfx,
 	},
@@ -1102,6 +1290,39 @@ static int cpr_cl_init(struct platform_device *pdev, struct cpr_drv *drv)
 	return 0;
 }
 
+/*
+ * Until the aging sensor is measured, the corners carry the largest aging
+ * margin. Without the closed loop there is no measurement, and only the
+ * open-loop part of that margin applies.
+ */
+static int cpr_gfx_aging_init(struct cpr_drv *drv)
+{
+	const struct cpr_gfx_aging_desc *aging = &drv->desc->aging;
+	u32 val;
+	int ret;
+
+	if (!aging->max_uV || drv->fusing_rev < aging->min_rev)
+		return 0;
+
+	if (!drv->cloop) {
+		if (aging->oloop)
+			drv->aging_uV = aging->max_uV;
+		return 0;
+	}
+
+	ret = nvmem_cell_read_variable_le_u32(drv->dev, "cpr_aging_quot_diff",
+					      &val);
+	if (ret)
+		return ret;
+
+	drv->aging_init_diff = cpr_fused_uV(val, aging->diff_width,
+					    aging->diff_step, 0);
+	drv->aging_uV = aging->max_uV;
+	drv->aging_pending = true;
+
+	return 0;
+}
+
 static int cpr_check_soc_version(struct device *dev, u32 min_version)
 {
 	u32 version;
@@ -1202,6 +1423,10 @@ static int cpr_probe(struct platform_device *pdev)
 			return ret;
 	}
 
+	ret = cpr_gfx_aging_init(drv);
+	if (ret)
+		return ret;
+
 	/* Initialize all threads */
 	for (i = 0; i < desc->num_threads; i++) {
 		ret = cpr_thread_init(drv, i);

-- 
2.47.3

