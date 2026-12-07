From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 07 Dec 2026 14:50:43 +0100
Subject: [PATCH] regulator: qcom-rpmh: support XOB-configured LDO and SMPS
 rails via cmd-db
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-rpmh-regulator-xob-v1-1-be75eba9b1ba@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB2IAybYq5QuYjrVKdXoREUQ7
 960Lt/i/wMSq3CCW3GA8iZJ4phRlQWE3o8dozyzgQzZiozDOcQBdRp6VO7Wj1+i4h5btLW3rnH
 ka0OQ60n5Jfv/fH9cTmv75rD8dnCeX1iX3B97AAAA
X-Change-ID: 20261207-qcom-rpmh-regulator-xob-65a67972a502
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796651443; l=5340;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=o611fJUOE8CP8rxQM/VOyFez+8OeM3p+nat+TVLRofw=;
 b=AXJ8Z3SIDtGiA9ainHCcCOyYG0jlYeF1Sh0aCChji16FgjQh/Kt02dF4/c7Ul4rWrHSaIMRkg
 NHHftiVpaAQADVUFgI107na4oVaHmkG/yeLjSa2t+wwuKxTO5d7xDwv
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

As documented in qcom,rpmh-regulator.yaml, the RPMh Oscillator Buffer
(XOB) accelerator can manage the enable state of fixed-voltage and
fixed-mode LDO and SMPS rails in addition to clock buffers and
low-voltage switches. Because a multi-PMIC platform has more physical
PMIC rails than hardware VRM slots, board AOP Command DB firmware
assigns fixed-voltage rails to XOB slots on a per-board basis and
identifies the accelerator type in the Command DB VRM v1.0+ auxiliary
data word (1 for VRM, 2 for XOB).

Currently, qcom-rpmh-regulator hardcodes VRM hw_data for all LDO, SMPS,
and BOB entries in its static per-PMIC tables and never inspects Command
DB auxiliary data. Registering an XOB-backed LDO or SMPS rail (such as
smpc8, ldoc1, ldoc8, ldoe7, ldoe14, or ldoe15 on SC8180X Microsoft
Surface Pro X, where ldoe14 supplies the 1.8V WSA8815 speaker
amplifiers) issues RPMh TCS requests to non-existent VRM_VOLTAGE (+0x0)
and VRM_MODE (+0x8) offsets, hanging AMC TCS slots.

Read the Command DB auxiliary data in rpmh_regulator_init_vreg() and
switch vreg->hw_data to XOB operations when firmware marks the resource
as XOB (type 2). Also check vreg->hw_data rather than rpmh_data->hw_data
when populating voltage ranges and fixed_uV so XOB-overridden rails with
equal min/max microvolt constraints expose their fixed voltage cleanly.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/regulator/qcom-rpmh-regulator.c | 41 +++++++++++++++++++++++++++++----
 1 file changed, 36 insertions(+), 5 deletions(-)

diff --git a/drivers/regulator/qcom-rpmh-regulator.c b/drivers/regulator/qcom-rpmh-regulator.c
index 08e39499be86..474b88dabd13 100644
--- a/drivers/regulator/qcom-rpmh-regulator.c
+++ b/drivers/regulator/qcom-rpmh-regulator.c
@@ -4,6 +4,7 @@
 
 #define pr_fmt(fmt) "%s: " fmt, __func__
 
+#include <linux/bitfield.h>
 #include <linux/bits.h>
 #include <linux/err.h>
 #include <linux/kernel.h>
@@ -70,6 +71,10 @@ static const struct resource_name_formats vreg_rsc_name_lookup[NUM_REGULATOR_TYP
 #define RPMH_REGULATOR_REG_VRM_MODE		0x8
 #define RPMH_REGULATOR_MODE_MASK		GENMASK(2, 0)
 
+#define RPMH_REGULATOR_AUX_TYPE_MASK		GENMASK(3, 0)
+#define RPMH_REGULATOR_AUX_TYPE_VRM		1
+#define RPMH_REGULATOR_AUX_TYPE_XOB		2
+
 #define PMIC4_LDO_MODE_RETENTION		4
 #define PMIC4_LDO_MODE_LPM			5
 #define PMIC4_LDO_MODE_HPM			7
@@ -481,6 +486,11 @@ static const struct regulator_ops rpmh_regulator_xob_ops = {
 	.is_enabled		= rpmh_regulator_is_enabled,
 };
 
+static const struct rpmh_vreg_hw_data rpmh_vreg_xob_hw_data = {
+	.regulator_type = XOB,
+	.ops = &rpmh_regulator_xob_ops,
+};
+
 /**
  * rpmh_regulator_init_vreg() - initialize all attributes of an rpmh-regulator
  * @vreg:		Pointer to the individual rpmh-regulator resource
@@ -504,6 +514,8 @@ static int rpmh_regulator_init_vreg(struct rpmh_vreg *vreg, struct device *dev,
 	const struct rpmh_vreg_init_data *rpmh_data;
 	struct regulator_init_data *init_data;
 	struct regulator_dev *rdev;
+	const __le32 *aux_data;
+	size_t aux_len = 0;
 	int ret;
 
 	vreg->dev = dev;
@@ -539,14 +551,33 @@ static int rpmh_regulator_init_vreg(struct rpmh_vreg *vreg, struct device *dev,
 	vreg->rdesc.supply_name = rpmh_data->supply_name;
 	vreg->hw_data = rpmh_data->hw_data;
 
+	/*
+	 * In Command DB VRM v1.0+, auxiliary data indicates whether a PMIC
+	 * rail is assigned a full VRM slot (1) or an enable-only XOB slot (2)
+	 * on this board. Switch to XOB ops when firmware assigns an XOB slot
+	 * to avoid unacknowledged TCS accesses to VRM_VOLTAGE or VRM_MODE.
+	 */
+	aux_data = cmd_db_read_aux_data(rpmh_resource_name, &aux_len);
+	if (!IS_ERR(aux_data) && aux_len >= sizeof(*aux_data)) {
+		u32 aux_type = FIELD_GET(RPMH_REGULATOR_AUX_TYPE_MASK,
+					 le32_to_cpup(aux_data));
+
+		if (aux_type == RPMH_REGULATOR_AUX_TYPE_XOB &&
+		    vreg->hw_data->regulator_type != XOB) {
+			dev_dbg(dev, "%pOFn: using XOB for %s per cmd-db\n",
+				node, rpmh_resource_name);
+			vreg->hw_data = &rpmh_vreg_xob_hw_data;
+		}
+	}
+
 	vreg->enabled = -EINVAL;
 	vreg->voltage_selector = -ENOTRECOVERABLE;
 	vreg->mode = REGULATOR_MODE_INVALID;
 
-	if (rpmh_data->hw_data->n_voltages) {
-		vreg->rdesc.linear_ranges = rpmh_data->hw_data->voltage_ranges;
-		vreg->rdesc.n_linear_ranges = rpmh_data->hw_data->n_linear_ranges;
-		vreg->rdesc.n_voltages = rpmh_data->hw_data->n_voltages;
+	if (vreg->hw_data->n_voltages) {
+		vreg->rdesc.linear_ranges = vreg->hw_data->voltage_ranges;
+		vreg->rdesc.n_linear_ranges = vreg->hw_data->n_linear_ranges;
+		vreg->rdesc.n_voltages = vreg->hw_data->n_voltages;
 	}
 
 	vreg->always_wait_for_ack = of_property_read_bool(node,
@@ -561,7 +592,7 @@ static int rpmh_regulator_init_vreg(struct rpmh_vreg *vreg, struct device *dev,
 	if (!init_data)
 		return -ENOMEM;
 
-	if (rpmh_data->hw_data->regulator_type == XOB &&
+	if (vreg->hw_data->regulator_type == XOB &&
 	    init_data->constraints.min_uV &&
 	    init_data->constraints.min_uV == init_data->constraints.max_uV) {
 		vreg->rdesc.fixed_uV = init_data->constraints.min_uV;

---
base-commit: 4843f6873f7c4835e62f2c73ba0fd538e57a2f22
change-id: 20261207-qcom-rpmh-regulator-xob-65a67972a502

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

