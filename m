From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:30:01 +0800
Subject: [PATCH v2 2/2] soc: qcom: spm: Mask STS1 VLVL and propagate v1.1
 voltage errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-07-qcom-spm-fixes-v2-2-777c60a4705f@gmail.com>
References: <20261227-lumia-07-qcom-spm-fixes-v2-0-777c60a4705f@gmail.com>
In-Reply-To: <20261227-lumia-07-qcom-spm-fixes-v2-0-777c60a4705f@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: linux-kernel@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-arm-msm@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798309801; l=5987;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=GqA5Z6SJYagJCoXP8s8euRywmip6PnnRNQ7gjV/UOKE=;
 b=E45SQxAtg8FkQWQuzOqOdajeMBoIhQgoHa4G1B4ij2v0DBV4QacdQXEeympK4A1mp+XDspo50
 QFahGA8FfPGBCudeHWQjwZ+g5kwH51UQVfnEIGgKSZxzdrBG6K0P+E/
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

smp_set_vdd_v1_1() compares the entire SPM_REG_STS1 register against
vlevel instead of masking the SPM_VCTL_VLVL field (bits 7:0), which
causes false timeouts if any upper status bits are set. When a timeout
occurs, smp_set_vdd_v1_1() only logs a message and never reports the
error back to spm_set_voltage_sel() or spm_register_regulator(), leaving
drv->volt_sel updated to the failed selector.

Mask STS1 with SPM_VCTL_VLVL, revert SPM_REG_VCTL, SPM_REG_PMIC_DATA_0,
and SPM_REG_PMIC_DATA_1 on timeout so hardware stays consistent with
the previous voltage level, record -ETIMEDOUT in drv->voltage_error, and
introduce a shared spm_set_voltage() helper that rolls back drv->volt_sel
on failure.

In spm_register_regulator(), check the return value of spm_set_voltage()
except for -ENXIO (when the target CPU is offline at boot, e.g. under
maxcpus=1), in which case keep init_sel cached and continue registering
the regulator so cpuidle and the SAW2 device remain bound.

Tested on Nokia Lumia 1020 (MSM8960 SAW2 v1.1 Krait CPUFreq).

Fixes: 6496dba142f4 ("soc: qcom: spm: add support for voltage regulator")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
 drivers/soc/qcom/spm.c | 51 +++++++++++++++++++++++++++++++++++++-------------
 1 file changed, 38 insertions(+), 13 deletions(-)

diff --git a/drivers/soc/qcom/spm.c b/drivers/soc/qcom/spm.c
index 8247ccc33..14b55470a 100644
--- a/drivers/soc/qcom/spm.c
+++ b/drivers/soc/qcom/spm.c
@@ -84,6 +84,7 @@ struct spm_driver_data {
 	const struct spm_reg_data *reg_data;
 	struct device *dev;
 	unsigned int volt_sel;
+	int voltage_error;
 	int reg_cpu;
 };
 
@@ -302,14 +303,27 @@ void spm_set_low_power_mode(struct spm_driver_data *drv,
 	spm_register_write_sync(drv, SPM_REG_SPM_CTL, ctl_val);
 }
 
-static int spm_set_voltage_sel(struct regulator_dev *rdev, unsigned int selector)
+static int spm_set_voltage(struct spm_driver_data *drv, unsigned int selector)
 {
-	struct spm_driver_data *drv = rdev_get_drvdata(rdev);
+	unsigned int previous = drv->volt_sel;
+	int ret;
 
 	drv->volt_sel = selector;
+	drv->voltage_error = 0;
 
 	/* Always do the SAW register writes on the corresponding CPU */
-	return smp_call_function_single(drv->reg_cpu, drv->reg_data->set_vdd, drv, true);
+	ret = smp_call_function_single(drv->reg_cpu, drv->reg_data->set_vdd,
+				       drv, true);
+	ret = ret ?: drv->voltage_error;
+	if (ret)
+		drv->volt_sel = previous;
+
+	return ret;
+}
+
+static int spm_set_voltage_sel(struct regulator_dev *rdev, unsigned int selector)
+{
+	return spm_set_voltage(rdev_get_drvdata(rdev), selector);
 }
 
 static int spm_get_voltage_sel(struct regulator_dev *rdev)
@@ -329,6 +343,7 @@ static const struct regulator_ops spm_reg_ops = {
 static void smp_set_vdd_v1_1(void *data)
 {
 	struct spm_driver_data *drv = data;
+	unsigned int orig_vctl, orig_data0, orig_data1;
 	unsigned int vctl, data0, data1, avs_ctl, sts;
 	unsigned int vlevel, volt_sel;
 	bool avs_enabled;
@@ -337,9 +352,9 @@ static void smp_set_vdd_v1_1(void *data)
 	vlevel = volt_sel | 0x80; /* band */
 
 	avs_ctl = spm_register_read(drv, SPM_REG_AVS_CTL);
-	vctl = spm_register_read(drv, SPM_REG_VCTL);
-	data0 = spm_register_read(drv, SPM_REG_PMIC_DATA_0);
-	data1 = spm_register_read(drv, SPM_REG_PMIC_DATA_1);
+	orig_vctl = spm_register_read(drv, SPM_REG_VCTL);
+	orig_data0 = spm_register_read(drv, SPM_REG_PMIC_DATA_0);
+	orig_data1 = spm_register_read(drv, SPM_REG_PMIC_DATA_1);
 
 	avs_enabled = avs_ctl & SPM_1_1_AVS_CTL_AVS_ENABLED;
 
@@ -352,9 +367,9 @@ static void smp_set_vdd_v1_1(void *data)
 	/* Kick the state machine back to idle */
 	spm_register_write(drv, SPM_REG_RST, 1);
 
-	vctl = FIELD_SET(vctl, SPM_VCTL_VLVL, vlevel);
-	data0 = FIELD_SET(data0, SPM_PMIC_DATA_0_VLVL, vlevel);
-	data1 = FIELD_SET(data1, SPM_PMIC_DATA_1_MIN_VSEL, volt_sel);
+	vctl = FIELD_SET(orig_vctl, SPM_VCTL_VLVL, vlevel);
+	data0 = FIELD_SET(orig_data0, SPM_PMIC_DATA_0_VLVL, vlevel);
+	data1 = FIELD_SET(orig_data1, SPM_PMIC_DATA_1_MIN_VSEL, volt_sel);
 	data1 = FIELD_SET(data1, SPM_PMIC_DATA_1_MAX_VSEL, volt_sel);
 
 	spm_register_write(drv, SPM_REG_VCTL, vctl);
@@ -362,9 +377,13 @@ static void smp_set_vdd_v1_1(void *data)
 	spm_register_write(drv, SPM_REG_PMIC_DATA_1, data1);
 
 	if (read_poll_timeout_atomic(spm_register_read,
-				     sts, sts == vlevel,
+				     sts, (sts & SPM_VCTL_VLVL) == vlevel,
 				     1, 200, false,
 				     drv, SPM_REG_STS1)) {
+		spm_register_write(drv, SPM_REG_VCTL, orig_vctl);
+		spm_register_write(drv, SPM_REG_PMIC_DATA_0, orig_data0);
+		spm_register_write(drv, SPM_REG_PMIC_DATA_1, orig_data1);
+		drv->voltage_error = -ETIMEDOUT;
 		dev_err_ratelimited(drv->dev, "timeout setting the voltage (%x %x)!\n", sts, vlevel);
 		goto enable_avs;
 	}
@@ -419,6 +438,7 @@ static int spm_register_regulator(struct device *dev, struct spm_driver_data *dr
 	};
 	struct regulator_desc *rdesc;
 	struct regulator_dev *rdev;
+	unsigned int init_sel;
 	int ret;
 	bool found;
 
@@ -453,15 +473,20 @@ static int spm_register_regulator(struct device *dev, struct spm_driver_data *dr
 	 */
 	ret = linear_range_get_selector_high(drv->reg_data->range,
 					     drv->reg_data->init_uV,
-					     &drv->volt_sel,
+					     &init_sel,
 					     &found);
 	if (ret) {
 		dev_err(dev, "Initial uV value out of bounds\n");
 		return ret;
 	}
 
-	/* Always do the SAW register writes on the corresponding CPU */
-	smp_call_function_single(drv->reg_cpu, drv->reg_data->set_vdd, drv, true);
+	ret = spm_set_voltage(drv, init_sel);
+	if (ret == -ENXIO) {
+		/* Target CPU is currently offline; keep init_sel cached. */
+		drv->volt_sel = init_sel;
+	} else if (ret) {
+		return dev_err_probe(dev, ret, "failed to initialize SAW voltage\n");
+	}
 
 	rdev = devm_regulator_register(dev, rdesc, &config);
 	if (IS_ERR(rdev)) {

-- 
2.52.1

