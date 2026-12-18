From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:11 +0200
Subject: [PATCH v16 45/70] pmdomain: qcom: cpr3-cpu: compensate for silicon
 aging
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-45-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=12991;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=HPTqDakKXdDcQopGn1jaJTtckcB4f8Dp/wFjZiVYkCk=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7bq3t2M36eeL5nK9eD8vPx3kne1AuLX8hhXaLCW669yf
 pk+iaGmk9GYhYGRi0FWTJHFp6Blasym5LAPO6bWwwxiZQKZwsDFKQAT6bzFwdD+ufpU4ereTAcm
 q73lPwuKW8zlfWLqMjjcd2tuvBd2z9Jyf8Hl23dKVxkL3/KSbqvbpLf7pIsGt+WWv5FMYTubFIP
 jXR9unN5js6Gl5qxag2CnyjWXJX5sJqw/v89osFyarJT867Xb5VUF58KMGGJbVR+lLRRU/cBooe
 9+0DMnUyRC6YztbflmI1PO60sbf9dVW+sui7smtN7y/qy4wp45vX/r2Oa39cjoegTHP13rzNp7o
 6PoQtC9vHOz4hJU7LNs5W3+tJ2Tyyxjyn55rW9CGFOWu/hM7R1H1f1n14i6G77rrfQpt3G8z7Xu
 zeXIp0p7yk9MFXM/ejP53/Lltz0+GkV535vm2r2+PxcA
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CPU CPR targets the quotients fused at the factory, so as the part
ages the closed loop settles closer to the edge than the vendor driver
lets it.

Measure the aging sensor once, like the vendor driver: as soon as every
domain has voted for a corner up to its NOM fmax one and no ceiling is
above the 905 mV aging reference, move the rail there and compare the
sensor with its fused initial difference. The difference, capped at
15 mV, raises the target quotients of every corner, and on MSM8996Pro the
open-loop voltages, floors and ceilings too. Until the measurement is
done, or if it fails, the corners carry the largest margin. MSM8996 only
compensates from fusing revision 3 on.

The rail is forced to PWM for the measurement, as the vendor driver
does. In AUTO the FTS2 drops to PFM and the ripple swamps the reading:
on a db820c it ranged from -6 to +26 in AUTO and from 7 to 10 in PWM.
If the mode cannot be changed, the full margin is kept.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/cpr3-cpu.c | 249 ++++++++++++++++++++++++++++++++++++---
 1 file changed, 232 insertions(+), 17 deletions(-)

diff --git a/drivers/pmdomain/qcom/cpr3-cpu.c b/drivers/pmdomain/qcom/cpr3-cpu.c
index f27b66e925e4..b6271b8e2e51 100644
--- a/drivers/pmdomain/qcom/cpr3-cpu.c
+++ b/drivers/pmdomain/qcom/cpr3-cpu.c
@@ -57,6 +57,7 @@
 #define CPR3_CPU_NUM_FUSE_REVS			8
 #define CPR3_CPU_NUM_SPEED_BINS			4
 #define CPR3_CPU_MAX_OFFSET_SEGMENTS		3
+#define CPR3_CPU_AGING_TRIES			5
 
 #define CPR3_CPU_LIMITATION_UNSUPPORTED		2
 #define CPR3_CPU_LIMITATION_NO_CPR		3
@@ -163,6 +164,28 @@ struct cpr3_cpu_ldo_desc {
 	int max_uV;
 };
 
+/**
+ * struct cpr3_cpu_aging_desc - silicon aging compensation parameters
+ * @sensor:      aging sensor parameters
+ * @min_rev:     lowest fusing revision compensating aging
+ * @ref_uV:      rail voltage of the aging measurement
+ * @max_uV:      largest aging margin, 0 for no aging compensation
+ * @ro_scale:    aging sensor RO scaling factor in quotient per V
+ * @diff_step:   quotient per step of the fused initial aging difference
+ * @diff_width:  bit-width of the fused initial aging difference
+ * @oloop:       the aging margin also raises the open-loop voltages
+ */
+struct cpr3_cpu_aging_desc {
+	struct cpr3_aging_desc sensor;
+	u32 min_rev;
+	int ref_uV;
+	int max_uV;
+	int ro_scale;
+	int diff_step;
+	int diff_width;
+	bool oloop;
+};
+
 /**
  * struct cpr3_cpu_desc - CPR controller description
  * @min_soc_version:    lowest SoC version the parameters apply to, 0 for any
@@ -199,6 +222,7 @@ struct cpr3_cpu_ldo_desc {
  * @voltage_offset_min_rev: lowest fusing revision with voltage offsets
  * @voltage_offset_step: voltage in uV per step of the fused voltage offsets
  * @voltage_offset_width: bit-width of the fused voltage offsets
+ * @aging:              silicon aging compensation parameters
  * @ldo:                CPU cluster LDO parameters
  */
 struct cpr3_cpu_desc {
@@ -233,6 +257,7 @@ struct cpr3_cpu_desc {
 	u32 voltage_offset_min_rev;
 	int voltage_offset_step;
 	int voltage_offset_width;
+	struct cpr3_cpu_aging_desc aging;
 	struct cpr3_cpu_ldo_desc ldo;
 };
 
@@ -267,6 +292,7 @@ struct cpr3_cpu_domain {
 	int *oloop_vadj;
 	int *cloop_vadj;
 	struct cpr3_cpu_corner *corner;
+	int fmax[CPR3_CPU_NUM_FUSE_CORNERS];
 	bool voted;
 
 	struct cpumask cpus;
@@ -296,6 +322,9 @@ struct cpr3_cpu_drv {
 	u32 limitation;
 	u32 partial_binning;
 	int voltage_offset_uV[CPR3_CPU_NUM_FUSE_CORNERS];
+	bool aging_pending;
+	int aging_uV;
+	int aging_init_diff;
 
 	struct cpr3_cpu_thread *threads;
 	struct cpr3_cpu_domain *domains;
@@ -640,6 +669,88 @@ static void cpr3_cpu_program_quots(struct cpr3_cpu_drv *drv)
 	}
 }
 
+static int cpr3_cpu_corner_init(struct cpr3_cpu_domain *dom);
+static int cpr3_cpu_corner_compute(struct cpr3_cpu_domain *dom);
+
+/*
+ * The aging sensor is measured once, at the aging reference voltage, when no
+ * domain needs more: every domain has voted for a corner up to its NOM fmax
+ * one and no ceiling is above the reference.
+ */
+static bool cpr3_cpu_aging_ready(struct cpr3_cpu_drv *drv)
+{
+	unsigned int i;
+
+	if (!drv->aging_pending || !cpr3_cpu_all_voted(drv))
+		return false;
+
+	for (i = 0; i < drv->desc->num_domains; i++) {
+		struct cpr3_cpu_domain *dom = &drv->domains[i];
+
+		if (!dom->corner ||
+		    dom->corner - dom->corners > dom->fmax[CPR3_CPU_FC_NOM] ||
+		    dom->corner->ceiling_uV > drv->desc->aging.ref_uV)
+			return false;
+	}
+
+	return true;
+}
+
+static void cpr3_cpu_aging(struct cpr3_cpu_drv *drv)
+{
+	const struct cpr3_cpu_aging_desc *aging = &drv->desc->aging;
+	unsigned int sensor = aging->sensor.sensor, i, tries, mode;
+	int diff, ret;
+
+	if (cpr_read(drv, CPR3_REG_SENSOR_MASK_READ(sensor / 32)) &
+	    BIT(sensor % 32))
+		return;
+
+	ret = regulator_get_mode(drv->vdd);
+	mode = ret;
+	if (ret > 0)
+		ret = regulator_set_mode(drv->vdd, REGULATOR_MODE_NORMAL);
+	if (ret) {
+		dev_warn(drv->dev, "cannot force PWM, keeping the full aging margin: %d\n",
+			 ret);
+		drv->aging_pending = false;
+		return;
+	}
+
+	ret = cpr3_cpu_scale_vdd(drv, aging->ref_uV);
+	if (ret) {
+		regulator_set_mode(drv->vdd, mode);
+		return;
+	}
+
+	for (tries = 0; tries < CPR3_CPU_AGING_TRIES; tries++) {
+		ret = cpr3_loop_measure_aging(&drv->loop, &aging->sensor, &diff);
+		if (!ret || ret == -EAGAIN)
+			break;
+	}
+
+	regulator_set_mode(drv->vdd, mode);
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
+		 diff, drv->aging_init_diff,
+		 min(drv->aging_uV, aging->max_uV));
+
+	for (i = 0; i < drv->desc->num_domains; i++)
+		if (drv->domains[i].num_corners)
+			cpr3_cpu_corner_compute(&drv->domains[i]);
+}
+
 /*
  * Aggregate the corners of all the voting domains on the shared rail: the
  * highest floor, ceiling and settled voltage win. Until each domain has
@@ -656,6 +767,9 @@ static int cpr3_cpu_update(struct cpr3_cpu_drv *drv)
 	if (drv->cloop)
 		cpr3_loop_enable(&drv->loop, false);
 
+	if (drv->cloop && cpr3_cpu_aging_ready(drv))
+		cpr3_cpu_aging(drv);
+
 	for (i = 0; i < desc->num_domains; i++) {
 		struct cpr3_cpu_corner *corner = drv->domains[i].corner;
 
@@ -700,8 +814,6 @@ static int cpr3_cpu_update(struct cpr3_cpu_drv *drv)
 	return 0;
 }
 
-static int cpr3_cpu_corner_init(struct cpr3_cpu_domain *dom);
-
 static int cpr3_cpu_set_performance_state(struct generic_pm_domain *pd,
 					  unsigned int state)
 {
@@ -992,7 +1104,6 @@ static int cpr3_cpu_corner_init(struct cpr3_cpu_domain *dom)
 	const struct cpr3_cpu_domain_desc *ddesc = dom->desc;
 	const struct cpr3_cpu_fmax_map *map;
 	unsigned int bin = drv->speed_bin;
-	int *oloop_vadj = dom->oloop_vadj, *cloop_vadj = dom->cloop_vadj;
 	int fmax[CPR3_CPU_NUM_FUSE_CORNERS];
 	unsigned int i, fc, n;
 	struct dev_pm_opp *opp;
@@ -1014,11 +1125,10 @@ static int cpr3_cpu_corner_init(struct cpr3_cpu_domain *dom)
 		return -EINVAL;
 	}
 
-	memset(oloop_vadj, 0, n * sizeof(*oloop_vadj));
-	memset(cloop_vadj, 0, n * sizeof(*cloop_vadj));
-
-	for (fc = 0; fc < CPR3_CPU_NUM_FUSE_CORNERS; fc++)
-		fmax[fc] = map->fmax[fc] - 1;
+	for (fc = 0; fc < CPR3_CPU_NUM_FUSE_CORNERS; fc++) {
+		dom->fmax[fc] = map->fmax[fc] - 1;
+		fmax[fc] = dom->fmax[fc];
+	}
 
 	for (i = 0, fc = 0; i < n; i++) {
 		u64 freq;
@@ -1051,10 +1161,54 @@ static int cpr3_cpu_corner_init(struct cpr3_cpu_domain *dom)
 
 		dom->corners[i].freq = freq;
 		dom->corners[i].fuse_corner = fc;
-		if (i < ddesc->num_vadj) {
-			oloop_vadj[i] = ddesc->vadj[i];
-			cloop_vadj[i] = ddesc->vadj[i];
-		}
+	}
+
+	dom->num_corners = n;
+
+	return cpr3_cpu_corner_compute(dom);
+}
+
+static void cpr3_cpu_corner_aging(struct cpr3_cpu_domain *dom)
+{
+	struct cpr3_cpu_drv *drv = dom->drv;
+	const struct cpr3_cpu_desc *desc = drv->desc;
+	const struct cpr3_cpu_aging_desc *aging = &desc->aging;
+	int margin = min(drv->aging_uV, aging->max_uV), oloop = 0;
+	unsigned int i;
+
+	if (margin <= 0)
+		return;
+
+	if (aging->oloop)
+		oloop = roundup(margin, desc->vreg_step);
+
+	for (i = 0; i < dom->num_corners; i++) {
+		struct cpr3_cpu_corner *c = &dom->corners[i];
+		unsigned int fc = c->fuse_corner;
+
+		c->quot += cpr_quot_adjustment(desc->ro_scale[fc][c->ro], margin);
+		if (!oloop)
+			continue;
+
+		c->ceiling_uV = min(c->ceiling_uV + oloop, desc->ceiling_uV[fc]);
+		c->floor_uV = min(c->floor_uV + oloop, c->ceiling_uV);
+		c->open_uV = min(c->open_uV + oloop, c->ceiling_uV);
+	}
+}
+
+static int cpr3_cpu_corner_compute(struct cpr3_cpu_domain *dom)
+{
+	struct cpr3_cpu_drv *drv = dom->drv;
+	const struct cpr3_cpu_domain_desc *ddesc = dom->desc;
+	unsigned int i, n = dom->num_corners, bin = drv->speed_bin;
+	int *oloop_vadj = dom->oloop_vadj, *cloop_vadj = dom->cloop_vadj;
+
+	memset(oloop_vadj, 0, n * sizeof(*oloop_vadj));
+	memset(cloop_vadj, 0, n * sizeof(*cloop_vadj));
+
+	for (i = 0; i < n && i < ddesc->num_vadj; i++) {
+		oloop_vadj[i] = ddesc->vadj[i];
+		cloop_vadj[i] = ddesc->vadj[i];
 	}
 
 	for (i = 0; i < ddesc->num_bin_vadj; i++) {
@@ -1066,11 +1220,10 @@ static int cpr3_cpu_corner_init(struct cpr3_cpu_domain *dom)
 		}
 	}
 
-	dom->num_corners = n;
-
-	cpr3_cpu_corner_voltages(dom, fmax, oloop_vadj);
-	cpr3_cpu_corner_quots(dom, fmax, cloop_vadj);
-	cpr3_cpu_partial_binning(dom, fmax);
+	cpr3_cpu_corner_voltages(dom, dom->fmax, oloop_vadj);
+	cpr3_cpu_corner_quots(dom, dom->fmax, cloop_vadj);
+	cpr3_cpu_partial_binning(dom, dom->fmax);
+	cpr3_cpu_corner_aging(dom);
 
 	for (i = 0; i < dom->num_corners; i++) {
 		struct cpr3_cpu_corner *c = &dom->corners[i];
@@ -1470,6 +1623,33 @@ static int cpr3_cpu_read_voltage_offsets(struct cpr3_cpu_drv *drv)
 	return 0;
 }
 
+/*
+ * Until the aging sensor is measured, the corners carry the largest aging
+ * margin.
+ */
+static int cpr3_cpu_aging_init(struct cpr3_cpu_drv *drv)
+{
+	const struct cpr3_cpu_aging_desc *aging = &drv->desc->aging;
+	u32 val;
+	int ret;
+
+	if (!aging->max_uV || drv->fusing_rev < aging->min_rev ||
+	    drv->limitation == CPR3_CPU_LIMITATION_NO_CPR)
+		return 0;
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
 static int cpr3_cpu_read_hw_state(struct cpr3_cpu_drv *drv)
 {
 	const struct cpr3_cpu_desc *desc = drv->desc;
@@ -1543,6 +1723,11 @@ static int cpr3_cpu_debug_state_show(struct seq_file *s, void *unused)
 	seq_printf(s, "speed bin %u, fusing rev %u, limitation %u, partial binning %u\n",
 		   drv->speed_bin, drv->fusing_rev, drv->limitation,
 		   drv->partial_binning);
+	if (drv->desc->aging.max_uV)
+		seq_printf(s, "aging margin %d uV%s, fused difference %d\n",
+			   min(drv->aging_uV, drv->desc->aging.max_uV),
+			   drv->aging_pending ? " (not measured)" : "",
+			   drv->aging_init_diff);
 	if (drv->desc->voltage_offset_bits)
 		seq_printf(s, "voltage offsets %d %d %d %d %d uV\n",
 			   drv->voltage_offset_uV[0], drv->voltage_offset_uV[1],
@@ -1755,6 +1940,10 @@ static int cpr3_cpu_probe(struct platform_device *pdev)
 	if (ret)
 		return ret;
 
+	ret = cpr3_cpu_aging_init(drv);
+	if (ret)
+		return ret;
+
 	ret = cpr3_cpu_read_hw_state(drv);
 	if (ret)
 		return ret;
@@ -2063,6 +2252,19 @@ static const struct cpr3_cpu_desc msm8996_cpu_desc = {
 	.mem_acc_mask = GENMASK(4, 0),
 	.mem_acc_low = BIT(4) | (2 << 2) | 2,
 	.tz_clk_ctrl = true,
+	.aging = {
+		.sensor = {
+			.sensor = 11,
+			.bypass_mask = { GENMASK(7, 0) & ~BIT(3) },
+			.gcnt_scale = 1500,
+		},
+		.min_rev = 3,
+		.ref_uV = 905000,
+		.max_uV = 15000,
+		.ro_scale = 3200,
+		.diff_step = 2,
+		.diff_width = 6,
+	},
 	.ldo = {
 		.max_headroom_uV = 470000,
 		.min_uV = 545000,
@@ -2281,6 +2483,19 @@ static const struct cpr3_cpu_desc msm8996pro_cpu_desc = {
 	.voltage_offset_min_rev = 1,
 	.voltage_offset_step = 10000,
 	.voltage_offset_width = 4,
+	.aging = {
+		.sensor = {
+			.sensor = 11,
+			.bypass_mask = { GENMASK(7, 0) & ~BIT(3) },
+			.gcnt_scale = 1500,
+		},
+		.ref_uV = 905000,
+		.max_uV = 15000,
+		.ro_scale = 3200,
+		.diff_step = 2,
+		.diff_width = 6,
+		.oloop = true,
+	},
 	.ldo = {
 		.max_headroom_uV = 470000,
 		.min_uV = 545000,

-- 
2.47.3

