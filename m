From: Devon Openheim <devopenm@proton.me>
Date: Tue, 15 Dec 2026 08:36:39 +0100
Subject: [PATCH] regulator: qcom-labibb: disable OCP IRQ while regulator is
 disabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-labibb-ocp-irq-v1-1-93a9922dada2@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCMBBFr1Jm7UgTogGvIi4y6cSOSFonWoTSu
 5vY5Xv8/1YorMIFLt0KyosUmXIFc+ggjiHfGWWoDLa3Z2PNCcnhM5AQ4RRnFH0hpdQTe+ddYKi
 /WTnJ99+83nYuH3pwfLdQW1AojKQhx7GpxR8davTYPGzbD9hAoi+VAAAA
X-Change-ID: 20261215-b4-labibb-ocp-irq-bff0be7474ae
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797320198; l=9132;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=T3A9rAkNG30FUe2MeAjkaUcMT3F6kXpfcZebC9qZiOk=;
 b=+6vJ8xOWpX9kpDJHDaa6JJS8mZpR01+L2YtOPerraziRj6g+KOF0C5y8DZua3dWPtv3bV1jj6
 sUNQwsk0mV9AZ4qsQZHgjZlaYGIcJpJqlq6a8df6FdxC7BJP4OtV89f
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On PMI8950/PMI8998, the LAB over-current protection (OCP) interrupt is
configured as a level-low interrupt on VREG_OK (REG_LABIBB_STATUS1 bit 7).
Because qcom_labibb_set_ocp() leaves the OCP IRQ enabled across regulator
disable/enable transitions, VREG_OK drops to 0 whenever LAB is disabled
(for example when the display blanks) and the PMIC continuously asserts
the level-low OCP interrupt.

qcom_labibb_ocp_isr() sees !ops->is_enabled() and returns IRQ_HANDLED
without disabling the IRQ; because the IRQ is IRQF_ONESHOT, the SPMI
PMIC arbiter irqchip immediately re-unmasks INT_EN_SET on return, causing
an infinite interrupt storm that pins CPU0 out of idle and drains the
battery while the display is off.

Fix this by gating the Linux OCP IRQ (via IRQF_NO_AUTOEN and serialized
enable_irq()/disable_irq_nosync()) and the hardware OCP interrupt mask on
the regulator's enabled state:
- Request the OCP IRQ with IRQF_NO_AUTOEN and only enable it in
  qcom_labibb_set_ocp() if the regulator is already enabled.
- Disable the OCP IRQ and mask/clear the hardware latch before disabling
  the regulator in qcom_labibb_disable(), and defensively disable it in
  qcom_labibb_ocp_isr() and qcom_labibb_ocp_recovery_worker() if the
  regulator is disabled (including after an emergency disable).
- In qcom_labibb_enable(), wait for VREG_OK to settle (up to enable_time)
  before re-enabling the hardware OCP interrupt and Linux IRQ.

Verified on MSM8937/PMI8950 (Motorola Moto G5S) with LAB disabled during
display blanking: lab-over-current interrupts dropped from 60,800 to 0
over a 5-second window and CPU0 perf-spc idle residency recovered from
0% to 95.4% (4.77s/5s) with zero unbalanced IRQ warnings.

Fixes: 390af53e0411 ("regulator: qcom-labibb: Implement short-circuit and over-current IRQs")
Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/regulator/qcom-labibb-regulator.c | 121 +++++++++++++++++++++++++++---
 1 file changed, 109 insertions(+), 12 deletions(-)

diff --git a/drivers/regulator/qcom-labibb-regulator.c b/drivers/regulator/qcom-labibb-regulator.c
index 8641e69b5..0d9870059 100644
--- a/drivers/regulator/qcom-labibb-regulator.c
+++ b/drivers/regulator/qcom-labibb-regulator.c
@@ -2,6 +2,7 @@
 // Copyright (c) 2020, The Linux Foundation. All rights reserved.
 
 #include <linux/module.h>
+#include <linux/mutex.h>
 #include <linux/of_irq.h>
 #include <linux/of.h>
 #include <linux/of_device.h>
@@ -87,6 +88,7 @@ struct labibb_regulator {
 	struct labibb_current_limits	uA_limits;
 	struct delayed_work		ocp_recovery_work;
 	struct delayed_work		sc_recovery_work;
+	struct mutex			ocp_lock; /* serializes ocp_irq enable/disable */
 	u16				base;
 	u8				type;
 	u8				dischg_sel;
@@ -96,6 +98,8 @@ struct labibb_regulator {
 	int				ocp_irq;
 	int				ocp_irq_count;
 	int				fatal_count;
+	bool				ocp_configured;
+	bool				ocp_irq_enabled;
 };
 
 struct labibb_regulator_data {
@@ -126,12 +130,39 @@ static int qcom_labibb_ocp_hw_enable(struct regulator_dev *rdev)
 static int qcom_labibb_ocp_hw_disable(struct regulator_dev *rdev)
 {
 	struct labibb_regulator *vreg = rdev_get_drvdata(rdev);
+	int ret;
+
+	ret = regmap_update_bits(rdev->regmap,
+				 vreg->base + REG_LABIBB_INT_EN_CLR,
+				 LABIBB_INT_VREG_OK, 1);
+	if (ret)
+		return ret;
 
 	return regmap_update_bits(rdev->regmap,
-				  vreg->base + REG_LABIBB_INT_EN_CLR,
+				  vreg->base + REG_LABIBB_INT_LATCHED_CLR,
 				  LABIBB_INT_VREG_OK, 1);
 }
 
+static void qcom_labibb_ocp_irq_enable(struct labibb_regulator *vreg)
+{
+	mutex_lock(&vreg->ocp_lock);
+	if (vreg->ocp_configured && !vreg->ocp_irq_enabled) {
+		vreg->ocp_irq_enabled = true;
+		enable_irq(vreg->ocp_irq);
+	}
+	mutex_unlock(&vreg->ocp_lock);
+}
+
+static void qcom_labibb_ocp_irq_disable(struct labibb_regulator *vreg)
+{
+	mutex_lock(&vreg->ocp_lock);
+	if (vreg->ocp_configured && vreg->ocp_irq_enabled) {
+		vreg->ocp_irq_enabled = false;
+		disable_irq_nosync(vreg->ocp_irq);
+	}
+	mutex_unlock(&vreg->ocp_lock);
+}
+
 /**
  * qcom_labibb_check_ocp_status - Check the Over-Current Protection status
  * @vreg: Main driver structure
@@ -186,6 +217,14 @@ static void qcom_labibb_ocp_recovery_worker(struct work_struct *work)
 			    ocp_recovery_work.work);
 	ops = vreg->rdev->desc->ops;
 
+	if (!ops->is_enabled(vreg->rdev)) {
+		qcom_labibb_ocp_irq_disable(vreg);
+		qcom_labibb_ocp_hw_disable(vreg->rdev);
+		vreg->ocp_irq_count = 0;
+		vreg->fatal_count = 0;
+		return;
+	}
+
 	if (vreg->ocp_irq_count >= LABIBB_MAX_OCP_COUNT) {
 		/*
 		 * If we tried to disable the regulator multiple times but
@@ -205,7 +244,6 @@ static void qcom_labibb_ocp_recovery_worker(struct work_struct *work)
 			vreg->fatal_count++;
 			goto reschedule;
 		}
-		enable_irq(vreg->ocp_irq);
 		vreg->fatal_count = 0;
 		return;
 	}
@@ -224,7 +262,7 @@ static void qcom_labibb_ocp_recovery_worker(struct work_struct *work)
 		goto reschedule;
 	}
 
-	enable_irq(vreg->ocp_irq);
+	qcom_labibb_ocp_irq_enable(vreg);
 	/* Everything went fine: reset the OCP count! */
 	vreg->ocp_irq_count = 0;
 	return;
@@ -259,8 +297,11 @@ static irqreturn_t qcom_labibb_ocp_isr(int irq, void *chip)
 	int ret;
 
 	/* If the regulator is not enabled, this is a fake event */
-	if (!ops->is_enabled(vreg->rdev))
+	if (!ops->is_enabled(vreg->rdev)) {
+		qcom_labibb_ocp_irq_disable(vreg);
+		qcom_labibb_ocp_hw_disable(vreg->rdev);
 		return IRQ_HANDLED;
+	}
 
 	/* If we tried to recover for too many times it's not getting better */
 	if (vreg->ocp_irq_count > LABIBB_MAX_OCP_COUNT)
@@ -283,7 +324,7 @@ static irqreturn_t qcom_labibb_ocp_isr(int irq, void *chip)
 	 * Disable the interrupt temporarily, or it will fire continuously;
 	 * we will re-enable it in the recovery worker function.
 	 */
-	disable_irq_nosync(irq);
+	qcom_labibb_ocp_irq_disable(vreg);
 
 	/* Warn the user for overcurrent */
 	dev_warn(vreg->dev, "Over-Current interrupt fired!\n");
@@ -312,7 +353,7 @@ static int qcom_labibb_set_ocp(struct regulator_dev *rdev, int lim,
 {
 	struct labibb_regulator *vreg = rdev_get_drvdata(rdev);
 	char *ocp_irq_name;
-	u32 irq_flags = IRQF_ONESHOT;
+	u32 irq_flags = IRQF_ONESHOT | IRQF_NO_AUTOEN;
 	int irq_trig_low, ret;
 
 	/*
@@ -365,13 +406,26 @@ static int qcom_labibb_set_ocp(struct regulator_dev *rdev, int lim,
 	if (ret)
 		return ret;
 
-	ret = qcom_labibb_ocp_hw_enable(rdev);
+	ret = qcom_labibb_ocp_hw_disable(rdev);
 	if (ret)
 		return ret;
 
-	return devm_request_threaded_irq(vreg->dev, vreg->ocp_irq, NULL,
-					 qcom_labibb_ocp_isr, irq_flags,
-					 ocp_irq_name, vreg);
+	ret = devm_request_threaded_irq(vreg->dev, vreg->ocp_irq, NULL,
+					qcom_labibb_ocp_isr, irq_flags,
+					ocp_irq_name, vreg);
+	if (ret)
+		return ret;
+
+	vreg->ocp_configured = true;
+	if (regulator_is_enabled_regmap(rdev) > 0) {
+		ret = qcom_labibb_ocp_hw_enable(rdev);
+		if (ret)
+			return ret;
+
+		qcom_labibb_ocp_irq_enable(vreg);
+	}
+
+	return 0;
 }
 
 /**
@@ -672,9 +726,51 @@ static int qcom_labibb_of_parse_cb(struct device_node *np,
 	return 0;
 }
 
+static int qcom_labibb_enable(struct regulator_dev *rdev)
+{
+	struct labibb_regulator *vreg = rdev_get_drvdata(rdev);
+	unsigned int status;
+	int ret;
+
+	ret = regulator_enable_regmap(rdev);
+	if (ret)
+		return ret;
+
+	if (vreg->ocp_configured) {
+		/*
+		 * Wait for VREG_OK to assert during soft-start before
+		 * re-enabling the level-low OCP interrupt; if it times out,
+		 * enabling OCP will still catch a real fault.
+		 */
+		regmap_read_poll_timeout(rdev->regmap,
+					 vreg->base + REG_LABIBB_STATUS1,
+					 status,
+					 status & LABIBB_STATUS1_VREG_OK_BIT,
+					 200, vreg->desc.enable_time);
+		ret = qcom_labibb_ocp_hw_enable(rdev);
+		if (ret)
+			return ret;
+		qcom_labibb_ocp_irq_enable(vreg);
+	}
+
+	return 0;
+}
+
+static int qcom_labibb_disable(struct regulator_dev *rdev)
+{
+	struct labibb_regulator *vreg = rdev_get_drvdata(rdev);
+
+	if (vreg->ocp_configured) {
+		qcom_labibb_ocp_irq_disable(vreg);
+		qcom_labibb_ocp_hw_disable(rdev);
+	}
+
+	return regulator_disable_regmap(rdev);
+}
+
 static const struct regulator_ops qcom_labibb_ops = {
-	.enable			= regulator_enable_regmap,
-	.disable		= regulator_disable_regmap,
+	.enable			= qcom_labibb_enable,
+	.disable		= qcom_labibb_disable,
 	.is_enabled		= regulator_is_enabled_regmap,
 	.set_voltage_sel	= regulator_set_voltage_sel_regmap,
 	.get_voltage_sel	= regulator_get_voltage_sel_regmap,
@@ -836,6 +932,7 @@ static int qcom_labibb_regulator_probe(struct platform_device *pdev)
 		vreg->dev = dev;
 		vreg->base = reg_data->base;
 		vreg->type = reg_data->type;
+		mutex_init(&vreg->ocp_lock);
 		INIT_DELAYED_WORK(&vreg->sc_recovery_work,
 				  qcom_labibb_sc_recovery_worker);
 

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261215-b4-labibb-ocp-irq-bff0be7474ae

Best regards,
--  
Devon Openheim <devopenm@proton.me>

