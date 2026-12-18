From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:05 +0200
Subject: [PATCH v16 39/70] pmdomain: qcom: cpr3-gfx: add MSM8998 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-39-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=19336;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=m6v2Zphd6N2H6ahLhsrriiWvkUU8tt8/3PuKSt7Zi/Y=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb246Oy2boPNlvPgGs3rQEStFmEMsxpJdsZgr
 tWP7PVwAJ6JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9uAAKCRCLPIo+Aiko
 1cpXB/4v28LllpR0AZ+DYQcXW5pmYwAuhOy+cF73V+bJw1Tu4PeJnUmvuuCVJkpjJposwfp+qmV
 Et1EJ0GjraDzORVy0g70OW81947T2B5ji7G7EY5bl92KQGWRiTcCpt3u6J1Ia1eqahO7VqUHyrt
 BgNX3Bqf3RQL5l24zle7eGkn2ecpyEARvlAkwj0xT6hMkt3am+miEv2d3Vz99WVqoD2zuxpPjrF
 NAqZDOVGHnyfaKazMeAI2dhzjM8T0qxVng8QxGX0V+vPuJJf8aFB39dRg8c3G3R3RDGOSYdZe7+
 JNKRVCd1DcClLmTkI4ALoews8iH3bncVZojokTn/9FlBjyS+
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MSM8998 GPU rail (PM8005 S1) is regulated by a CPR4 controller in
software closed loop. The vendor kernel drives it with the same driver
as the MSM8996 GFX CPR3, but it differs in a few ways:

- the fuse reference voltages depend on the fusing revision;
- the open-loop voltages are interpolated between the fuse corners;
- every corner has its own floor and ceiling, and the ceiling depends
  on the fusing revision;
- fused closed-loop offsets adjust the target quotients of the upper
  corners;
- parts whose limitation fuse rules the closed loop out also run
  without interpolation;
- partially binned parts flag their lowest fuse corners in the init
  voltage fuses, which then borrow the data of a higher fuse corner.
  Other parts are forced to run every corner as the highest one. A
  flagged fuse corner is given the lowest voltage its fuse can encode,
  so that it cannot raise the corners above it;
- the sensors count in another mode and repeat each measurement once;
- there is no speed bin.

Add those, following the vendor algorithm, together with the MSM8998
data. The data is that of MSM8998 v2, so refuse older parts.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/Kconfig    |  14 +-
 drivers/pmdomain/qcom/cpr3-gfx.c | 333 +++++++++++++++++++++++++++++++++++++--
 2 files changed, 325 insertions(+), 22 deletions(-)

diff --git a/drivers/pmdomain/qcom/Kconfig b/drivers/pmdomain/qcom/Kconfig
index 58a1703b3216..a2b6d8ba24d5 100644
--- a/drivers/pmdomain/qcom/Kconfig
+++ b/drivers/pmdomain/qcom/Kconfig
@@ -25,19 +25,19 @@ config QCOM_CPR3_GFX
 	tristate "Qualcomm Core Power Reduction v3 (GFX) driver"
 	depends on (ARCH_QCOM || COMPILE_TEST) && HAS_IOMEM
 	depends on QCOM_SMEM
-	default MSM_MMCC_8996
+	default MSM_MMCC_8996 || MSM_GPUCC_8998
 	select MFD_SYSCON
 	select PM_GENERIC_DOMAINS
 	select PM_GENERIC_DOMAINS_OF
 	select PM_OPP
 	select QCOM_CPR_COMMON
 	help
-	  Say Y here to enable support for the CPR3 controller of the GPU
-	  rail on MSM8996 and MSM8996Pro. It sets the GFX supply voltage of
-	  each GPU performance level from the open-loop voltages fused into
-	  the part, keeping the memory accelerator setting in step with it,
-	  and lowers it further in closed loop when the controller clocks and
-	  interrupt are described.
+	  Say Y here to enable support for the CPR3 and CPR4 controllers of
+	  the GPU rail on MSM8996, MSM8996Pro and MSM8998. It sets the GFX
+	  supply voltage of each GPU performance level from the open-loop
+	  voltages fused into the part, keeping the memory accelerator setting
+	  in step with it, and lowers it further in closed loop when the
+	  controller clocks and interrupt are described.
 
 config QCOM_CPRH
 	tristate "Qualcomm Core Power Reduction Hardened (CPRh) support"
diff --git a/drivers/pmdomain/qcom/cpr3-gfx.c b/drivers/pmdomain/qcom/cpr3-gfx.c
index 6fb4435f3e64..d0322ac87121 100644
--- a/drivers/pmdomain/qcom/cpr3-gfx.c
+++ b/drivers/pmdomain/qcom/cpr3-gfx.c
@@ -70,6 +70,10 @@ struct cpr_thread_desc {
 
 #define CPR_GFX_OFFSET_FUSE_STEP		10000
 
+#define CPR_GFX_BINNING_NEXT_CORNER		0xf
+#define CPR_GFX_BINNING_SAFE_CORNER		0xe
+#define CPR_GFX_BINNING_MAX_FUSE_CORNER		1
+
 #define CPR_GFX_AGING_TRIES			5
 
 struct cpr_cl_corner_data {
@@ -135,7 +139,19 @@ struct cpr_gfx_aging_desc {
  * @vreg_step_fixed:      regulator step in uV when it cannot be queried
  * @threads:              per-thread parameters
  * @oloop_adjust:         per fusing-revision-group open-loop adjustments
- * @rev_group:            fusing revision to @oloop_adjust row
+ * @ref_uV:               per fusing-revision-group fuse reference voltages,
+ *                        NULL to use the ones of the thread
+ * @rev_group:            fusing revision to @oloop_adjust, @ref_uV and
+ *                        @ceiling row
+ * @num_corners:          number of corners in @ceiling and @floor
+ * @ceiling:              per rev-group, per corner ceiling voltages, NULL to
+ *                        use the fuse corner maximum
+ * @floor:                per corner floor voltages, NULL to use the fuse
+ *                        corner minimum
+ * @interpolate:          interpolate the open-loop voltages between fuse
+ *                        corners
+ * @partial_binning:      the lowest init voltage fuses flag partially binned
+ *                        parts
  * @cl:                   closed-loop parameters, NULL for open-loop only
  * @aging:                silicon aging compensation parameters
  */
@@ -143,13 +159,19 @@ struct cpr_desc {
 	u32			min_soc_version;
 	unsigned int		num_threads;
 	const int		(*oloop_adjust)[CPR_GFX_NUM_FUSE_CORNERS];
+	const int		(*ref_uV)[CPR_GFX_NUM_FUSE_CORNERS];
 	u8			rev_group[CPR_GFX_NUM_FUSE_REVS];
+	unsigned int		num_corners;
+	const int		*ceiling;
+	const int		*floor;
 	u32			cpr_base_voltage;
 	u32			cpr_max_voltage;
 	u16			vreg_step_fixed;
 	const struct cpr_thread_desc **threads;
 	const struct cpr_cl_desc *cl;
 	struct cpr_gfx_aging_desc aging;
+	bool			interpolate;
+	bool			partial_binning;
 };
 
 struct cpr_drv;
@@ -175,6 +197,8 @@ struct cpr_drv {
 	struct regmap		*tcsr;
 	u32			fusing_rev;
 	u32			limitation;
+	u32			force_highest_corner;
+	u32			init_fuse[CPR_GFX_NUM_FUSE_CORNERS];
 	int			offset_uV[CPR_GFX_NUM_FUSE_CORNERS];
 	u32			last_uV;
 	int			fuse_level_set;
@@ -478,6 +502,14 @@ static int cpr_set_performance_state(struct generic_pm_domain *domain,
 	return ret;
 }
 
+static bool cpr_gfx_partially_binned(struct cpr_drv *drv, unsigned int fnum)
+{
+	return drv->desc->partial_binning &&
+	       fnum <= CPR_GFX_BINNING_MAX_FUSE_CORNER &&
+	       (drv->init_fuse[fnum] == CPR_GFX_BINNING_NEXT_CORNER ||
+		drv->init_fuse[fnum] == CPR_GFX_BINNING_SAFE_CORNER);
+}
+
 /**
  * cpr_fuse_corner_init() - Calculate fuse corner table
  * @thread: Structure holding CPR thread-specific parameters
@@ -513,6 +545,25 @@ static int cpr_fuse_corner_init(struct cpr_thread *thread)
 		if (ret)
 			return ret;
 
+		ret = nvmem_cell_read_variable_le_u32(drv->dev,
+						      cpr_fuse->init_voltage,
+						      &drv->init_fuse[i]);
+		if (ret)
+			return ret;
+
+		/*
+		 * A partial binning flag would otherwise raise the higher fuse
+		 * corners through the monotonicity below: use the lowest
+		 * voltage the fuse can encode instead.
+		 */
+		if (cpr_gfx_partially_binned(drv, i)) {
+			fuse->fused_uV = fdata->ref_uV + fdata->volt_oloop_adjust -
+				(BIT(desc->init_voltage_width - 1) - 1) *
+				desc->init_voltage_step;
+			fuse->uV = clamp(roundup(fuse->fused_uV, (int)drv->vreg_step),
+					 fuse->min_uV, fuse->max_uV);
+		}
+
 		/* Re-check if corner voltage range is supported by regulator */
 		ret = cpr_check_vreg_constraints(drv->dev, drv->vreg, fuse);
 		if (ret)
@@ -521,6 +572,8 @@ static int cpr_fuse_corner_init(struct cpr_thread *thread)
 		/* Open-loop voltages must not decrease with the corner */
 		if (fuse->uV < prev_fuse->uV)
 			fuse->uV = prev_fuse->uV;
+		if (fuse->fused_uV < prev_fuse->fused_uV)
+			fuse->fused_uV = prev_fuse->fused_uV;
 
 		prev_fuse = fuse;
 
@@ -622,6 +675,82 @@ static void cpr_cl_apply_offsets(struct cpr_thread *thread)
 	}
 }
 
+/*
+ * Copy the voltages, target quotients and fuse corner, which selects the
+ * mem-acc setting, of corner @src over corner @dst, keeping its frequency.
+ */
+static void cpr_gfx_copy_corner(struct cpr_corner *dst,
+				const struct cpr_corner *src)
+{
+	dst->corner.fuse_corner = src->corner.fuse_corner;
+	dst->corner.uV = src->corner.uV;
+	dst->corner.min_uV = src->corner.min_uV;
+	dst->corner.max_uV = src->corner.max_uV;
+	dst->last_uV = src->last_uV;
+	dst->cl_floor_uV = src->cl_floor_uV;
+	dst->ro_mask = src->ro_mask;
+	memcpy(dst->quot, src->quot, sizeof(dst->quot));
+}
+
+/*
+ * Parts which cannot run at the lowest voltages either run every corner
+ * with the parameters of the highest one, or flag the lowest fuse corners
+ * in their init voltage fuses: NEXT takes the quotients of the next fuse
+ * corner, SAFE those of the next one without a flag, and both take the
+ * voltages of the latter.
+ */
+static void cpr_gfx_binning_override(struct cpr_thread *thread,
+				     const unsigned int *fmax)
+{
+	struct cpr_drv *drv = thread->drv;
+	struct cpr_corner *corners = thread->corners;
+	unsigned int f, j, low, high, safe, src, c, max_fc;
+
+	if (drv->force_highest_corner) {
+		for (c = 0; c < thread->num_corners - 1; c++)
+			cpr_gfx_copy_corner(&corners[c],
+					    &corners[thread->num_corners - 1]);
+		return;
+	}
+
+	if (!drv->desc->partial_binning)
+		return;
+
+	max_fc = min_t(unsigned int, CPR_GFX_BINNING_MAX_FUSE_CORNER,
+		       thread->desc->num_fuse_corners - 2);
+
+	for (f = 0; f <= max_fc; f++) {
+		if (!cpr_gfx_partially_binned(drv, f))
+			continue;
+
+		for (j = f + 1; j <= max_fc; j++)
+			if (!cpr_gfx_partially_binned(drv, j))
+				break;
+		safe = j;
+		src = drv->init_fuse[f] == CPR_GFX_BINNING_NEXT_CORNER ?
+		      f + 1 : safe;
+
+		/* The OPP table stops before the corners to copy from */
+		if (!fmax[f + 1] || !fmax[safe])
+			break;
+
+		low = f ? fmax[f] : 0;
+		high = fmax[f + 1] - 1;
+
+		dev_info(drv->dev, "partial binning: corners %u-%u use quotients of %u, voltages of %u\n",
+			 low, high, fmax[src], fmax[safe]);
+
+		for (c = low; c <= high; c++) {
+			cpr_gfx_copy_corner(&corners[c], &corners[fmax[src]]);
+			corners[c].corner.uV = corners[fmax[safe]].corner.uV;
+			corners[c].corner.min_uV = corners[fmax[safe]].corner.min_uV;
+			corners[c].corner.max_uV = corners[fmax[safe]].corner.max_uV;
+			corners[c].last_uV = corners[fmax[safe]].last_uV;
+			corners[c].cl_floor_uV = corners[fmax[safe]].cl_floor_uV;
+		}
+	}
+}
+
 static void cpr_gfx_corner_aging(struct cpr_thread *thread)
 {
 	struct cpr_drv *drv = thread->drv;
@@ -659,14 +788,16 @@ static int cpr3_corner_init(struct cpr_thread *thread)
 {
 	struct cpr_drv *drv = thread->drv;
 	const struct cpr_desc *desc = drv->desc;
-	struct fuse_corner *fuse;
+	struct fuse_corner *fuse, *prev_fuse;
 	struct cpr_corner *corner, *prev_corner, *end;
 	struct corner_data *cdata __free(kfree) = NULL;
+	unsigned int fmax[CPR_GFX_NUM_FUSE_CORNERS] = { };
 	const struct cpr_thread_desc *tdesc = thread->desc;
 	struct dev_pm_opp *opp;
 	unsigned long freq;
-	unsigned int fnum;
-	int i, level;
+	unsigned int fnum, group;
+	int i, level, prev_uV = 0;
+	bool interpolate;
 
 	corner = thread->corners;
 	prev_corner = &thread->corners[0];
@@ -721,24 +852,50 @@ static int cpr3_corner_init(struct cpr_thread *thread)
 		return -EINVAL;
 	}
 
+	if (desc->num_corners && thread->num_corners > desc->num_corners) {
+		dev_err(drv->dev, "%d corners, only %u described\n",
+			thread->num_corners, desc->num_corners);
+		return -EINVAL;
+	}
+
+	group = desc->rev_group[min_t(u32, drv->fusing_rev,
+				      CPR_GFX_NUM_FUSE_REVS - 1)];
+	interpolate = desc->interpolate &&
+		      drv->limitation != CPR_GFX_LIMITATION_NO_CPR;
+
 	for (i = 0; corner <= end; corner++, i++) {
+		int uV, floor, ceiling;
+
 		fnum = cdata[i].fuse_corner;
 		fuse = &thread->fuse_corners[fnum];
+		prev_fuse = fnum ? &thread->fuse_corners[fnum - 1] : NULL;
+		fmax[fnum] = i;
 
 		corner->corner.fuse_corner = fuse;
 		corner->corner.freq = cdata[i].freq;
-		corner->corner.uV = fuse->uV;
 
-		corner->corner.max_uV = fuse->max_uV;
-		corner->corner.min_uV = fuse->min_uV;
-		corner->corner.uV = clamp(corner->corner.uV,
-					  corner->corner.min_uV,
-					  corner->corner.max_uV);
+		if (interpolate && prev_fuse)
+			uV = cpr_interpolate_linear(prev_fuse->max_freq,
+						    prev_fuse->fused_uV,
+						    fuse->max_freq, fuse->fused_uV,
+						    corner->corner.freq);
+		else
+			uV = fuse->fused_uV;
 
 		/* Open-loop voltages must not decrease with the corner */
-		if (corner->corner.uV < prev_corner->corner.uV)
-			corner->corner.uV = prev_corner->corner.uV;
-
+		if (i)
+			uV = max(uV, prev_uV);
+		prev_uV = uV;
+
+		floor = desc->floor ? desc->floor[i] : fuse->min_uV;
+		ceiling = desc->ceiling ?
+			  desc->ceiling[group * desc->num_corners + i] :
+			  fuse->max_uV;
+
+		corner->corner.min_uV = floor;
+		corner->corner.max_uV = ceiling;
+		corner->corner.uV = clamp(roundup(uV, (int)drv->vreg_step),
+					  floor, ceiling);
 		corner->last_uV = corner->corner.uV;
 
 		if (desc->cl)
@@ -754,6 +911,7 @@ static int cpr3_corner_init(struct cpr_thread *thread)
 	if (desc->cl && desc->cl->offset_map)
 		cpr_cl_apply_offsets(thread);
 
+	cpr_gfx_binning_override(thread, fmax);
 	cpr_gfx_corner_aging(thread);
 
 	return 0;
@@ -1069,6 +1227,142 @@ static const struct cpr_acc_desc msm8996pro_gfx_cpr_acc_desc = {
 	.acc_desc = &msm8996_gfx_acc_desc,
 };
 
+/* Rows: fusing rev 0, revs 1+ */
+static const int msm8998_gfx_ref_uV[][CPR_GFX_NUM_FUSE_CORNERS] = {
+	{ 616000, 740000, 828000, 1024000 },
+	{ 516000, 628000, 752000,  924000 },
+};
+
+static const int msm8998_gfx_oloop_adjust[][CPR_GFX_NUM_FUSE_CORNERS] = {
+	{ 60000, 0, 0, 0 },
+	{ 60000, 0, 0, 0 },
+};
+
+static const int msm8998_gfx_ceiling[] = {
+	716000, 716000, 772000, 880000, 908000, 948000, 1016000, 1088000,
+	724000, 724000, 772000, 832000, 916000, 968000, 1024000, 1088000,
+};
+
+static const int msm8998_gfx_floor[] = {
+	524000, 524000, 532000, 584000, 632000, 672000, 712000, 756000,
+};
+
+static const u8 msm8998_gfx_level_fuse_corner[] = { 0, 1, 1, 2, 2, 3, 3, 3 };
+
+static const struct cpr_thread_desc msm8998_gfx_thread_gfx = {
+	.level_fuse_corner = msm8998_gfx_level_fuse_corner,
+	.num_levels = ARRAY_SIZE(msm8998_gfx_level_fuse_corner),
+	.init_voltage_step = 10000,
+	.init_voltage_width = 5,
+	.num_fuse_corners = 4,
+	.fuse_corner_data = (struct gfx_fuse_corner_data[]){
+		{ .fcd = { .min_uV = 524000, .max_uV = 1088000, .quot_scale = 1 } },
+		{ .fcd = { .min_uV = 524000, .max_uV = 1088000, .quot_scale = 1 } },
+		{ .fcd = { .min_uV = 524000, .max_uV = 1088000, .quot_scale = 1 } },
+		{ .fcd = { .min_uV = 524000, .max_uV = 1088000, .quot_scale = 1 } },
+	},
+};
+
+static const struct cpr_cl_corner_data msm8998_gfx_cl_corners[] = {
+	/* 180 MHz */
+	{ { [4] = 331, [5] = 357, [14] = 115 } },
+	/* 257 MHz */
+	{ { [4] = 467, [5] = 500, [14] = 199 } },
+	/* 342 MHz */
+	{ { [4] = 628, [5] = 665, [14] = 290 } },
+	/* 414 MHz */
+	{ { [4] = 762, [5] = 805, [14] = 397 } },
+	/* 515 MHz */
+	{ { [4] = 964, [5] = 1013, [10] = 1143, [12] = 1138, [13] = 1055 } },
+	/* 596 MHz */
+	{ { [10] = 1306, [12] = 1289, [13] = 1168 } },
+	/* 670 MHz */
+	{ { [10] = 1468, [12] = 1429, [13] = 1256 } },
+	/* 710 MHz */
+	{ { [10] = 1627, [12] = 1578, [13] = 1353 } },
+};
+
+static const int msm8998_gfx_cl_ro_scale[CPR3_RO_COUNT] = {
+	[4] = 2377, [5] = 2571, [10] = 2168, [12] = 2209, [13] = 1849, [14] = 1997,
+};
+
+static const int msm8998_gfx_cl_volt_adjust[] = {
+	90000, 38000, 28000, 8000, 0, 29000, 11000, 0,
+};
+
+static const u8 msm8998_gfx_cl_rev_group[CPR_GFX_NUM_FUSE_REVS] = { };
+
+static const int msm8998_gfx_cl_floor_range[] = {
+	40000, 40000, 40000, 40000, 40000, 40000, 50000, 50000,
+};
+
+static const u8 msm8998_gfx_cl_offset_map[] = {
+	0, 0, 0, 0, 1, 2, 3, 4,
+};
+
+static const struct cpr3_loop_desc msm8998_gfx_cl_loop = {
+	.clock_rate = 19200000,
+	.sensor_time = 1000,
+	.loop_time = 5000000,
+	.idle_clocks = 15,
+	.step_quot_min = 8,
+	.step_quot_max = 12,
+	.count_mode = CPR3_CPR_CTL_COUNT_MODE_ALL_AT_ONCE_MIN,
+	.count_repeat = 1,
+	.num_threads = 1,
+	.threads = &cpr_gfx_cl_thread,
+};
+
+static const struct cpr_cl_desc msm8998_gfx_cl_desc = {
+	.loop = &msm8998_gfx_cl_loop,
+	.corners = msm8998_gfx_cl_corners,
+	.num_corners = ARRAY_SIZE(msm8998_gfx_cl_corners),
+	.ro_scale = msm8998_gfx_cl_ro_scale,
+	.volt_adjust = msm8998_gfx_cl_volt_adjust,
+	.rev_group = msm8998_gfx_cl_rev_group,
+	.floor_range = msm8998_gfx_cl_floor_range,
+	.offset_map = msm8998_gfx_cl_offset_map,
+	.offset_width = { 4, 4, 4, 4 },
+};
+
+static const struct cpr_desc msm8998_gfx_cpr_desc = {
+	.min_soc_version = SOCINFO_VERSION(2, 0),
+	.num_threads = 1,
+	.cpr_base_voltage = 524000,
+	.cpr_max_voltage = 1088000,
+	.vreg_step_fixed = 4000,
+	.oloop_adjust = msm8998_gfx_oloop_adjust,
+	.ref_uV = msm8998_gfx_ref_uV,
+	.rev_group = { 0, 1, 1, 1, 1, 1, 1, 1 },
+	.num_corners = ARRAY_SIZE(msm8998_gfx_floor),
+	.ceiling = msm8998_gfx_ceiling,
+	.floor = msm8998_gfx_floor,
+	.interpolate = true,
+	.partial_binning = true,
+	.cl = &msm8998_gfx_cl_desc,
+	.threads = (const struct cpr_thread_desc *[]) {
+		&msm8998_gfx_thread_gfx,
+	},
+};
+
+/* GFX mem-acc selector bit, TCSR offset 0xf004 (0x1fcf004) */
+static const struct reg_sequence msm8998_gfx_acc_settings[] = {
+	{ 0xf004, 0x1 },	/* fuse corner 0 */
+	{ 0xf004, 0x1 },	/* fuse corner 1 */
+	{ 0xf004, 0x0 },	/* fuse corner 2 */
+	{ 0xf004, 0x0 },	/* fuse corner 3 */
+};
+
+static const struct acc_desc msm8998_gfx_acc_desc = {
+	.settings = msm8998_gfx_acc_settings,
+	.num_regs_per_fuse = 1,
+};
+
+static const struct cpr_acc_desc msm8998_gfx_cpr_acc_desc = {
+	.cpr_desc = &msm8998_gfx_cpr_desc,
+	.acc_desc = &msm8998_gfx_acc_desc,
+};
+
 static void cpr_pd_detach_dev(struct generic_pm_domain *domain,
 			      struct device *dev)
 {
@@ -1209,9 +1503,12 @@ static int cpr_thread_init(struct cpr_drv *drv, int tid)
 
 	rev_group = desc->rev_group[min_t(u32, drv->fusing_rev,
 					  CPR_GFX_NUM_FUSE_REVS - 1)];
-	for (i = 0; i < tdesc->num_fuse_corners; i++)
+	for (i = 0; i < tdesc->num_fuse_corners; i++) {
 		fdata[i].fcd.volt_oloop_adjust =
 			desc->oloop_adjust[rev_group][i];
+		if (desc->ref_uV)
+			fdata[i].fcd.ref_uV = desc->ref_uV[rev_group][i];
+	}
 
 	thread->fdata = fdata;
 	thread->fuse_corners = devm_kcalloc(drv->dev,
@@ -1521,6 +1818,11 @@ static int cpr_probe(struct platform_device *pdev)
 	if (drv->limitation == CPR_GFX_LIMITATION_UNSUPPORTED)
 		return dev_err_probe(dev, -EPERM, "unsupported part\n");
 
+	ret = nvmem_cell_read_variable_le_u32(dev, "cpr_force_highest_corner",
+					      &drv->force_highest_corner);
+	if (ret && ret != -ENOENT)
+		return ret;
+
 	if (desc->cl && desc->cl->offset_map) {
 		ret = cpr_gfx_read_offsets(drv);
 		if (ret)
@@ -1560,6 +1862,7 @@ static int cpr_probe(struct platform_device *pdev)
 static const struct of_device_id cpr3_match_table[] = {
 	{ .compatible = "qcom,msm8996-cpr3-gfx", .data = &msm8996_gfx_cpr_acc_desc },
 	{ .compatible = "qcom,msm8996pro-cpr3-gfx", .data = &msm8996pro_gfx_cpr_acc_desc },
+	{ .compatible = "qcom,msm8998-cpr4-gfx", .data = &msm8998_gfx_cpr_acc_desc },
 	{ }
 };
 MODULE_DEVICE_TABLE(of, cpr3_match_table);
@@ -1579,5 +1882,5 @@ static int __init cpr3_init(void)
 }
 arch_initcall(cpr3_init);
 
-MODULE_DESCRIPTION("MSM8996 GFX Core Power Reduction (CPR3) driver");
+MODULE_DESCRIPTION("MSM8996/MSM8998 GFX Core Power Reduction (CPR3/CPR4) driver");
 MODULE_LICENSE("GPL");

-- 
2.47.3

