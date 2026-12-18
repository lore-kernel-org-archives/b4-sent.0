From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:10 +0200
Subject: [PATCH v16 44/70] pmdomain: qcom: cpr3-cpu: add MSM8996Pro support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-44-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=15728;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=PZgFvzPb7hHz7StzQeKmfgBenUiYXB9FcNnDQQhWSNc=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb27Z8Q3aL4fqD6EobdDovG1X/mJAewzWd5Dt
 sLTUuNpmjmJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9uwAKCRCLPIo+Aiko
 1ebnB/9CXmpMh1Q2MUKg+IykVCklxbpfWXWAMiQLm8AUsddZ7vbRyUqFJg7bk5GoQ2orHV/pyhM
 9gSwDOgC3SujcWCJxlTb/bPQhuayEBaJaTBQFnyvQ1MKLGMM4x1aOPOahhz9fcEECGniYp66OXp
 9cL8ikE+YBbnNQMaoPawhtKrazRi7uxuc5hA++JQTZzeFaZQHJQcLUSUMt7HpPETXKXiKJ+qORh
 c8d7Cd884ZAD1m5VCtXdMKjBEUEh/CnQj4KL+jRBePRH7PjYWEl8lJjccqhHESZyJb+3riMJA3L
 ZYPP3DX1xBFB3ULKAhfCq/0v3HQQ9qeUS9LulKCtkAzMyPLV
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CPU rail of MSM8996Pro stays at the voltage the bootloader left, as
the CPU CPR3 driver only knows the MSM8996 tables.

Add the Pro ones, from the vendor driver. Apart from the tables, Pro
differs in a few ways:

 - the MinSVS fuse corner spans more corners from fusing revision 2 on;
 - the TURBO fmax corner of the power cluster is not an operating point,
   and the top corner runs above it at a speed bin specific rate;
 - the CPU bus fabric has fused voltage offsets, from fusing revision 1
   on, which move both its open-loop voltages and its target quotients;
 - each cluster needs its own LDO headroom;
 - the TZ does not park and recalibrate the CPU clocks, the hardware
   recalibrates them after voltage changes once given the settling
   delays.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/cpr3-cpu.c | 314 ++++++++++++++++++++++++++++++++++++++-
 1 file changed, 312 insertions(+), 2 deletions(-)

diff --git a/drivers/pmdomain/qcom/cpr3-cpu.c b/drivers/pmdomain/qcom/cpr3-cpu.c
index af7799d58047..f27b66e925e4 100644
--- a/drivers/pmdomain/qcom/cpr3-cpu.c
+++ b/drivers/pmdomain/qcom/cpr3-cpu.c
@@ -43,6 +43,10 @@
 #define APCC_APM_SWITCH_TIMEOUT_US		10
 
 #define APCC_MEM_ACC				0xc0
+#define APCC_RECAL_CPR_DLY			0xc8
+#define APCC_RECAL_CPR_DLY_SETTING		0x00000000
+#define APCC_RECAL_VCTL_DLY			0xd0
+#define APCC_RECAL_VCTL_DLY_SETTING		0x800003ff
 
 #define QCOM_APCC_CLK_SMC			0xc4000020
 #define QCOM_APCC_CLK_ASSERT			0
@@ -52,6 +56,7 @@
 #define CPR3_CPU_NUM_FUSE_CORNERS		5
 #define CPR3_CPU_NUM_FUSE_REVS			8
 #define CPR3_CPU_NUM_SPEED_BINS			4
+#define CPR3_CPU_MAX_OFFSET_SEGMENTS		3
 
 #define CPR3_CPU_LIMITATION_UNSUPPORTED		2
 #define CPR3_CPU_LIMITATION_NO_CPR		3
@@ -121,6 +126,7 @@ struct cpr3_cpu_vadj {
  * @cluster:           index of the cluster in the APCC
  * @mem_acc_mask:      accelerator selector bits of the cluster memories
  * @mem_acc_low:       their value below the threshold
+ * @voltage_offset:    the fused voltage offsets apply to the domain
  */
 struct cpr3_cpu_domain_desc {
 	unsigned int thread;
@@ -142,6 +148,7 @@ struct cpr3_cpu_domain_desc {
 	unsigned int cluster;
 	u32 mem_acc_mask;
 	u32 mem_acc_low;
+	bool voltage_offset;
 };
 
 /**
@@ -184,6 +191,14 @@ struct cpr3_cpu_ldo_desc {
  * @mem_acc_low:        accelerator selector value below the threshold
  * @tz_clk_ctrl:        the CPU clocks must be parked by the TZ across APM
  *                      switches and recalibrated after voltage changes
+ * @hw_recal:           the hardware recalibrates the CPU clocks after voltage
+ *                      changes once given the settling delays
+ * @voltage_offset_bits: per fuse corner bit-widths of the segments of the
+ *                      fused voltage offset, least significant first, NULL
+ *                      for none
+ * @voltage_offset_min_rev: lowest fusing revision with voltage offsets
+ * @voltage_offset_step: voltage in uV per step of the fused voltage offsets
+ * @voltage_offset_width: bit-width of the fused voltage offsets
  * @ldo:                CPU cluster LDO parameters
  */
 struct cpr3_cpu_desc {
@@ -213,6 +228,11 @@ struct cpr3_cpu_desc {
 	u32 mem_acc_mask;
 	u32 mem_acc_low;
 	bool tz_clk_ctrl;
+	bool hw_recal;
+	const u8 (*voltage_offset_bits)[CPR3_CPU_MAX_OFFSET_SEGMENTS];
+	u32 voltage_offset_min_rev;
+	int voltage_offset_step;
+	int voltage_offset_width;
 	struct cpr3_cpu_ldo_desc ldo;
 };
 
@@ -275,6 +295,7 @@ struct cpr3_cpu_drv {
 	u32 fusing_rev;
 	u32 limitation;
 	u32 partial_binning;
+	int voltage_offset_uV[CPR3_CPU_NUM_FUSE_CORNERS];
 
 	struct cpr3_cpu_thread *threads;
 	struct cpr3_cpu_domain *domains;
@@ -762,6 +783,10 @@ static void cpr3_cpu_corner_voltages(struct cpr3_cpu_domain *dom,
 					  cpr3_cpu_ref_uV(drv, i)) +
 			     ddesc->oloop_fuse_adjust[drv->fusing_rev][i];
 
+	if (ddesc->voltage_offset)
+		for (i = 0; i < CPR3_CPU_NUM_FUSE_CORNERS; i++)
+			fuse_uV[i] += drv->voltage_offset_uV[i];
+
 	fuse_uV[CPR3_CPU_FC_LOWSVS] = fuse_uV[CPR3_CPU_FC_SVS];
 	for (i = 1; i < CPR3_CPU_NUM_FUSE_CORNERS; i++)
 		fuse_uV[i] = max(fuse_uV[i], fuse_uV[i - 1]);
@@ -828,15 +853,19 @@ static void cpr3_cpu_corner_quots(struct cpr3_cpu_domain *dom, const int *fmax,
 	const struct cpr3_cpu_desc *desc = drv->desc;
 	const struct cpr3_cpu_domain_desc *ddesc = dom->desc;
 	const struct cpr3_cpu_fuses *f = &drv->threads[ddesc->thread].fuses;
-	const int *adj = ddesc->cloop_fuse_adjust[drv->fusing_rev];
+	int adj[CPR3_CPU_NUM_FUSE_CORNERS];
 	int quot_low[CPR3_CPU_NUM_FUSE_CORNERS], quot_high[CPR3_CPU_NUM_FUSE_CORNERS];
 	int scale[CPR3_CPU_NUM_FUSE_CORNERS];
 	struct cpr3_cpu_corner *c = dom->corners;
 	unsigned int i, j, n = dom->num_corners;
 	int quot;
 
-	for (i = 0; i < CPR3_CPU_NUM_FUSE_CORNERS; i++)
+	for (i = 0; i < CPR3_CPU_NUM_FUSE_CORNERS; i++) {
 		scale[i] = desc->ro_scale[i][f->ro_sel[i]];
+		adj[i] = ddesc->cloop_fuse_adjust[drv->fusing_rev][i];
+		if (ddesc->voltage_offset)
+			adj[i] += drv->voltage_offset_uV[i];
+	}
 
 	quot_high[CPR3_CPU_FC_MINSVS] = f->quot[CPR3_CPU_FC_MINSVS] +
 		cpr_quot_adjustment(scale[CPR3_CPU_FC_MINSVS],
@@ -1395,6 +1424,52 @@ static int cpr3_cpu_read_fuses(struct cpr3_cpu_drv *drv, unsigned int tid,
 	return 0;
 }
 
+/*
+ * The voltage offsets are sign-magnitude numbers whose bits are scattered
+ * over several fuse rows.
+ */
+static int cpr3_cpu_read_voltage_offsets(struct cpr3_cpu_drv *drv)
+{
+	const struct cpr3_cpu_desc *desc = drv->desc;
+	unsigned int fc, i;
+	int ret;
+
+	if (!desc->voltage_offset_bits ||
+	    drv->fusing_rev < desc->voltage_offset_min_rev)
+		return 0;
+
+	for (fc = 0; fc < CPR3_CPU_NUM_FUSE_CORNERS; fc++) {
+		unsigned int shift = 0;
+		u32 val = 0;
+
+		for (i = 0; i < CPR3_CPU_MAX_OFFSET_SEGMENTS; i++) {
+			unsigned int bits = desc->voltage_offset_bits[fc][i];
+			char name[32];
+			u32 seg;
+
+			if (!bits)
+				break;
+
+			snprintf(name, sizeof(name), "cpr_voltage_offset%u_%u",
+				 fc + 1, i);
+			ret = nvmem_cell_read_variable_le_u32(drv->dev, name, &seg);
+			if (ret)
+				return ret;
+
+			val |= (seg & GENMASK(bits - 1, 0)) << shift;
+			shift += bits;
+		}
+
+		drv->voltage_offset_uV[fc] = cpr_fused_uV(val,
+							  desc->voltage_offset_width,
+							  desc->voltage_offset_step, 0);
+		dev_dbg(drv->dev, "fuse corner %u voltage offset %d uV\n", fc,
+			drv->voltage_offset_uV[fc]);
+	}
+
+	return 0;
+}
+
 static int cpr3_cpu_read_hw_state(struct cpr3_cpu_drv *drv)
 {
 	const struct cpr3_cpu_desc *desc = drv->desc;
@@ -1468,6 +1543,11 @@ static int cpr3_cpu_debug_state_show(struct seq_file *s, void *unused)
 	seq_printf(s, "speed bin %u, fusing rev %u, limitation %u, partial binning %u\n",
 		   drv->speed_bin, drv->fusing_rev, drv->limitation,
 		   drv->partial_binning);
+	if (drv->desc->voltage_offset_bits)
+		seq_printf(s, "voltage offsets %d %d %d %d %d uV\n",
+			   drv->voltage_offset_uV[0], drv->voltage_offset_uV[1],
+			   drv->voltage_offset_uV[2], drv->voltage_offset_uV[3],
+			   drv->voltage_offset_uV[4]);
 
 	for (t = 0; t < drv->desc->loop.num_threads; t++) {
 		const struct cpr3_cpu_fuses *f = &drv->threads[t].fuses;
@@ -1671,10 +1751,21 @@ static int cpr3_cpu_probe(struct platform_device *pdev)
 			return ret;
 	}
 
+	ret = cpr3_cpu_read_voltage_offsets(drv);
+	if (ret)
+		return ret;
+
 	ret = cpr3_cpu_read_hw_state(drv);
 	if (ret)
 		return ret;
 
+	if (desc->hw_recal) {
+		regmap_write(drv->apcc, APCC_RECAL_CPR_DLY,
+			     APCC_RECAL_CPR_DLY_SETTING);
+		regmap_write(drv->apcc, APCC_RECAL_VCTL_DLY,
+			     APCC_RECAL_VCTL_DLY_SETTING);
+	}
+
 	if (drv->limitation != CPR3_CPU_LIMITATION_NO_CPR) {
 		ret = cpr3_cpu_cl_init(pdev, drv, base);
 		if (ret)
@@ -1979,8 +2070,227 @@ static const struct cpr3_cpu_desc msm8996_cpu_desc = {
 	},
 };
 
+static const int msm8996pro_pwrcl_oloop_fuse_adjust[][CPR3_CPU_NUM_FUSE_CORNERS] = {
+	{ -45000, 0, 0, -25000, 0 },
+	{ }, { }, { }, { }, { }, { }, { },
+};
+
+static const int msm8996pro_pwrcl_cloop_fuse_adjust[][CPR3_CPU_NUM_FUSE_CORNERS] = {
+	{ -55000, -25000,  -5000, -20000, -15000 },
+	{      0, -15000, -15000, -15000, -15000 },
+	{      0, -15000, -15000, -15000, -15000 },
+	{      0, -15000, -15000, -15000, -15000 },
+	{      0, -15000, -15000, -15000, -15000 },
+	{      0, -15000, -15000, -15000, -15000 },
+	{      0, -15000, -15000, -15000, -15000 },
+	{      0, -15000, -15000, -15000, -15000 },
+};
+
+static const int msm8996pro_perfcl_oloop_fuse_adjust[][CPR3_CPU_NUM_FUSE_CORNERS] = {
+	{ -45000, 0, 15000, -20000, 0 },
+	{ }, { }, { }, { }, { }, { }, { },
+};
+
+static const int msm8996pro_perfcl_cloop_fuse_adjust[][CPR3_CPU_NUM_FUSE_CORNERS] = {
+	{ -55000, -20000,  15000, -15000, -10000 },
+	{      0, -10000, -15000,      0, -10000 },
+	{      0, -10000, -15000,      0, -10000 },
+	{      0, -10000, -15000,      0, -10000 },
+	{      0, -10000, -15000,      0, -10000 },
+	{      0, -10000, -15000,      0, -10000 },
+	{      0, -10000, -15000,      0, -10000 },
+	{      0, -10000, -15000,      0, -10000 },
+};
+
+static const int msm8996pro_cbf_oloop_fuse_adjust[][CPR3_CPU_NUM_FUSE_CORNERS] = {
+	{ -40000, 0, 0, -10000, -50000 },
+	{      0, 0, 0,  15000,      0 },
+	{      0, 0, 0,  15000,      0 },
+	{      0, 0, 0,  15000,      0 },
+	{      0, 0, 0,  15000,      0 },
+	{      0, 0, 0,  15000,      0 },
+	{      0, 0, 0,  15000,      0 },
+	{      0, 0, 0,  15000,      0 },
+};
+
+static const int msm8996pro_cbf_cloop_fuse_adjust[][CPR3_CPU_NUM_FUSE_CORNERS] = {
+	{ -45000, -25000, 10000, -10000, -40000 },
+	{ -15000, -10000,  5000,  20000,      0 },
+	{ -15000, -10000,  5000,  20000,      0 },
+	{ -15000, -10000,  5000,  20000,      0 },
+	{ -15000, -10000,  5000,  20000,      0 },
+	{ -15000, -10000,  5000,  20000,      0 },
+	{ -15000, -10000,  5000,  20000,      0 },
+	{ -15000, -10000,  5000,  20000,      0 },
+};
+
+/* The MinSVS fuse corner spans several corners from fusing revision 2 on */
+static const struct cpr3_cpu_fmax_map msm8996pro_pwrcl_fmax_maps[] = {
+	{
+		.bins = BIT(0) | BIT(1) | BIT(2),
+		.fmax = { 1, 6, 9, 14, 19 },
+		.turbo_hz = 1785600000,
+	}, {
+		.bins = BIT(0) | BIT(1) | BIT(2),
+		.min_rev = 2,
+		.fmax = { 3, 6, 9, 14, 19 },
+		.turbo_hz = 1785600000,
+	},
+};
+
+static const struct cpr3_cpu_fmax_map msm8996pro_perfcl_fmax_maps[] = {
+	{ .bins = BIT(0), .fmax = { 1, 7, 10, 15, 27 } },
+	{ .bins = BIT(0), .min_rev = 2, .fmax = { 4, 7, 10, 15, 27 } },
+	{
+		.bins = BIT(1) | BIT(2),
+		.fmax = { 1, 7, 10, 15, 25 },
+		.turbo_hz = 2150400000,
+	}, {
+		.bins = BIT(1) | BIT(2),
+		.min_rev = 2,
+		.fmax = { 4, 7, 10, 15, 25 },
+		.turbo_hz = 2150400000,
+	},
+};
+
+static const struct cpr3_cpu_fmax_map msm8996pro_cbf_fmax_maps[] = {
+	{ .bins = BIT(0) | BIT(1) | BIT(2), .fmax = { 1, 4, 7, 14, 19 } },
+};
+
+static const int msm8996pro_pwrcl_vadj[] = {
+	-15000, -15000, -15000, -15000, -15000, -15000, -15000, -15000,
+	-15000, -17000, -19000, -21000, -23000, -25000, -26000, -27000,
+	-27000, -28000, -30000,
+};
+
+/* The top corner is above the TURBO fmax, at a speed bin specific rate */
+static const struct cpr3_cpu_vadj msm8996pro_pwrcl_bin_vadj[] = {
+	{ .bins = BIT(0), .level = 20, .oloop = 120000, .cloop = 110000 },
+	{ .bins = BIT(1), .level = 20, .oloop = 70000, .cloop = 60000 },
+};
+
+static const int msm8996pro_perfcl_vadj[] = {
+	-15000, -15000, -15000, -15000, -15000, -15000, -15000, -15000,
+	-15000, -15000, -17000, -19000, -21000, -23000, -25000, -25000,
+	-26000, -26000, -27000, -27000, -28000, -28000, -29000, -29000,
+	-30000, -30000, -30000,
+};
+
+static const struct cpr3_cpu_domain_desc msm8996pro_cpu_domains[] = {
+	/* Power cluster */
+	{
+		.thread = 0,
+		.pd_bypass_mask = 0x07,
+		.max_corners = { 20, 20, 19 },
+		.fmax_maps = msm8996pro_pwrcl_fmax_maps,
+		.num_fmax_maps = ARRAY_SIZE(msm8996pro_pwrcl_fmax_maps),
+		.vadj = msm8996pro_pwrcl_vadj,
+		.num_vadj = ARRAY_SIZE(msm8996pro_pwrcl_vadj),
+		.bin_vadj = msm8996pro_pwrcl_bin_vadj,
+		.num_bin_vadj = ARRAY_SIZE(msm8996pro_pwrcl_bin_vadj),
+		.oloop_fuse_adjust = msm8996pro_pwrcl_oloop_fuse_adjust,
+		.cloop_fuse_adjust = msm8996pro_pwrcl_cloop_fuse_adjust,
+		.oloop_min_diff = msm8996_cpu_oloop_min_diff,
+		.num_oloop_min_diff = ARRAY_SIZE(msm8996_cpu_oloop_min_diff),
+		.ldo_supply = "pwrcl-ldo",
+		.ldo_min_headroom_uV = 80000,
+		.cluster = 0,
+		.mem_acc_mask = GENMASK(1, 0),
+		.mem_acc_low = 2,
+	},
+	/* Performance cluster */
+	{
+		.thread = 1,
+		.pd_bypass_mask = 0xe0,
+		.max_corners = { 27, 25, 25 },
+		.fmax_maps = msm8996pro_perfcl_fmax_maps,
+		.num_fmax_maps = ARRAY_SIZE(msm8996pro_perfcl_fmax_maps),
+		.vadj = msm8996pro_perfcl_vadj,
+		.num_vadj = ARRAY_SIZE(msm8996pro_perfcl_vadj),
+		.oloop_fuse_adjust = msm8996pro_perfcl_oloop_fuse_adjust,
+		.cloop_fuse_adjust = msm8996pro_perfcl_cloop_fuse_adjust,
+		.oloop_min_diff = msm8996_cpu_oloop_min_diff,
+		.num_oloop_min_diff = ARRAY_SIZE(msm8996_cpu_oloop_min_diff),
+		.dynamic_floor_level = 1,
+		.ldo_supply = "perfcl-ldo",
+		.ldo_min_headroom_uV = 130000,
+		.cluster = 1,
+		.mem_acc_mask = GENMASK(3, 2),
+		.mem_acc_low = 2 << 2,
+	},
+	/* CPU bus fabric */
+	{
+		.thread = 0,
+		.pd_bypass_mask = 0x18,
+		.max_corners = { 19, 19, 19 },
+		.fmax_maps = msm8996pro_cbf_fmax_maps,
+		.num_fmax_maps = ARRAY_SIZE(msm8996pro_cbf_fmax_maps),
+		.oloop_fuse_adjust = msm8996pro_cbf_oloop_fuse_adjust,
+		.cloop_fuse_adjust = msm8996pro_cbf_cloop_fuse_adjust,
+		.voltage_offset = true,
+	},
+};
+
+static const u8 msm8996pro_voltage_offset_bits[][CPR3_CPU_MAX_OFFSET_SEGMENTS] = {
+	{ 3, 1 },
+	{ 2, 1, 1 },
+	{ 2, 2 },
+	{ 1, 3 },
+	{ 4 },
+};
+
+static const struct cpr3_cpu_desc msm8996pro_cpu_desc = {
+	.num_domains = ARRAY_SIZE(msm8996pro_cpu_domains),
+	.domains = msm8996pro_cpu_domains,
+	.num_speed_bins = 3,
+
+	.loop = {
+		.clock_rate = 19200000,
+		.sensor_time = 1000,
+		.loop_time = 5000000,
+		.up_down_delay = 3000,
+		.idle_clocks = 15,
+		.step_quot_min = 11,
+		.step_quot_max = 13,
+		.count_mode = CPR3_CPR_CTL_COUNT_MODE_ALL_AT_ONCE_MIN,
+		.count_repeat = 25,
+		.num_threads = ARRAY_SIZE(msm8996_cpu_threads),
+		.threads = msm8996_cpu_threads,
+	},
+	.clock_throttle = 0x20,
+
+	.init_voltage_step = 10000,
+	.init_voltage_width = 6,
+	.quot_offset_scale = 5,
+	.ref_uV = { 605000, 745000, 745000, 905000, 1140000 },
+	.ceiling_uV = { 670000, 670000, 745000, 905000, 1140000 },
+	.floor_uV = {
+		470000, 470000, 470000, 470000,
+		470000, 470000, 470000, 470000,
+	},
+	.range_uV = { 80000, 80000, 80000, 80000, 80000 },
+	.ro_scale = msm8996_cpu_ro_scale,
+
+	.vreg_step = 5000,
+	.apm_threshold_uV = 850000,
+	.mem_acc_threshold_uV = 700000,
+	.mem_acc_mask = GENMASK(4, 0),
+	.mem_acc_low = BIT(4) | (2 << 2) | 2,
+	.hw_recal = true,
+	.voltage_offset_bits = msm8996pro_voltage_offset_bits,
+	.voltage_offset_min_rev = 1,
+	.voltage_offset_step = 10000,
+	.voltage_offset_width = 4,
+	.ldo = {
+		.max_headroom_uV = 470000,
+		.min_uV = 545000,
+		.max_uV = 890000,
+	},
+};
+
 static const struct of_device_id cpr3_cpu_match_table[] = {
 	{ .compatible = "qcom,msm8996-cpr3-cpu", .data = &msm8996_cpu_desc },
+	{ .compatible = "qcom,msm8996pro-cpr3-cpu", .data = &msm8996pro_cpu_desc },
 	{ }
 };
 MODULE_DEVICE_TABLE(of, cpr3_cpu_match_table);

-- 
2.47.3

