From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:11:57 +0200
Subject: [PATCH v16 31/70] pmdomain: qcom: cpr-common: add the CPR3 aging
 measurement
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-31-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=10774;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=GDljfCEv+bDdffP0nkc5YL7ZaMo9HBCNV2T+9fUQPnk=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb20YEV3/RE+gyCoWg8KqHCMsFg2qHKOHVtlo
 +eWcVGK6TCJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9tAAKCRCLPIo+Aiko
 1SFuB/4o9IYDzh7x4+wGpD2za2ti+J/yqhLuBo8J226mWFyNa71IE/ZWQMcPg649L8DTZMITQLz
 6q8FDHajB93r2VMcOu1HSPTgV9asUiuqHP2t8py/xvwXCtdaGfKb+5sOiH+n7T6KDR2tYWuUUDA
 cWLHQADQNpr16hVF7oQN6yUxHNwTC8tpovbCBPhC4t2Q5vK9BoO+XAAtxTw28rkDYhow7FB+7hy
 C0e1KYNxSVu2QvN4GQp3gOSEMjVORmDcg5lxZ4/jT8dRp/0CTRRAhSNxM10TLv5/ipKlNLSfsBB
 kW9rgXmWyQbl0nkxKCsizuTPO7QNLYruyKAiXgXsxLOTkKzb
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Silicon slows down as it ages, and the CPR ring oscillators do not age
like the critical paths, so the closed loop gradually loses margin.
CPR3 controllers carry an aging sensor to measure it.

Add the measurement the vendor driver does, for the GFX and CPU CPR3
drivers that follow: route the aging sensor alone to thread 0, run
sixteen measurements in the aging count mode at a scaled gate count,
drop the three lowest and three highest results and average the rest,
then restore the loop configuration. The quotient difference is scaled
back to the gate count of the fused value.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/cpr-common.c | 191 +++++++++++++++++++++++++++++++++++++
 drivers/pmdomain/qcom/cpr-common.h |  19 ++++
 drivers/pmdomain/qcom/cpr3-regs.h  |   4 +
 3 files changed, 214 insertions(+)

diff --git a/drivers/pmdomain/qcom/cpr-common.c b/drivers/pmdomain/qcom/cpr-common.c
index d028dadabef7..107bc3fe3c40 100644
--- a/drivers/pmdomain/qcom/cpr-common.c
+++ b/drivers/pmdomain/qcom/cpr-common.c
@@ -12,6 +12,7 @@
 #include <linux/init.h>
 #include <linux/interrupt.h>
 #include <linux/io.h>
+#include <linux/iopoll.h>
 #include <linux/kernel.h>
 #include <linux/list.h>
 #include <linux/mfd/syscon.h>
@@ -25,6 +26,7 @@
 #include <linux/regmap.h>
 #include <linux/regulator/consumer.h>
 #include <linux/slab.h>
+#include <linux/sort.h>
 #include <linux/string.h>
 
 #include "cpr-common.h"
@@ -446,6 +448,7 @@ void cpr3_loop_init(struct cpr3_loop *loop, void __iomem *base,
 	/* GCNT == 0 means one reference clock cycle */
 	temp = (u64)desc->clock_rate * desc->sensor_time;
 	gcnt = DIV_ROUND_UP_ULL(temp, NSEC_PER_SEC) - 1;
+	loop->gcnt = gcnt;
 	for (i = 0; i < CPR3_RO_COUNT; i++)
 		if (ro_used & BIT(i))
 			cpr3_write(loop, CPR3_REG_GCNT(i), gcnt);
@@ -628,5 +631,193 @@ void cpr3_loop_ack(struct cpr3_loop *loop, bool up, bool stepped,
 }
 EXPORT_SYMBOL_GPL(cpr3_loop_ack);
 
+#define CPR3_AGING_ITERATIONS		16
+#define CPR3_AGING_FILTER		3
+#define CPR3_AGING_TIMEOUT_US		5000
+
+static int cpr3_loop_wait_idle(struct cpr3_loop *loop)
+{
+	u32 sts;
+
+	return read_poll_timeout(readl, sts, !(sts & CPR3_CPR_STATUS_BUSY),
+				 100, CPR3_AGING_TIMEOUT_US, true,
+				 loop->base + CPR3_REG_CPR_STATUS);
+}
+
+static int cpr3_cmp_int(const void *a, const void *b)
+{
+	return *(const int *)a - *(const int *)b;
+}
+
+static unsigned int cpr3_loop_num_sensors(const struct cpr3_loop_desc *desc)
+{
+	unsigned int t, n = 0;
+
+	for (t = 0; t < desc->num_threads; t++)
+		n = max_t(unsigned int, n, desc->threads[t].sensor_last + 1);
+
+	return n;
+}
+
+static unsigned int cpr3_loop_sensor_owner(const struct cpr3_loop_desc *desc,
+					   unsigned int sensor)
+{
+	unsigned int t;
+
+	for (t = 0; t < desc->num_threads; t++)
+		if (sensor >= desc->threads[t].sensor_first &&
+		    sensor <= desc->threads[t].sensor_last)
+			return t;
+
+	return 0;
+}
+
+/**
+ * cpr3_loop_measure_aging() - measure the aging of the silicon
+ * @loop:      loop state, with the loop stopped
+ * @aging:     aging sensor parameters
+ * @quot_diff: measured quotient difference of the aging sensor ROs
+ *
+ * The aging sensor compares a stressed RO with a reference one. Each
+ * CONT_CMD NACK runs one measurement on thread 0 with only the aging sensor
+ * left, and the extremes of the results are dropped before averaging them,
+ * like the vendor driver does. The rail must be at the aging reference
+ * voltage. The loop is left stopped, with its configuration restored.
+ *
+ * Return: 0 on success, -EAGAIN if the sensor is masked, -EBUSY if too few
+ * measurements completed, or another negative error code
+ */
+int cpr3_loop_measure_aging(struct cpr3_loop *loop,
+			    const struct cpr3_aging_desc *aging, int *quot_diff)
+{
+	const struct cpr3_loop_desc *desc = loop->desc;
+	unsigned int bank = aging->sensor / 32, nbanks, i, count = 0;
+	unsigned int sensors = cpr3_loop_num_sensors(desc);
+	int results[CPR3_AGING_ITERATIONS];
+	u32 gcnt, gcnt_restore[2], val;
+	int sum = 0, ret;
+
+	if (cpr3_read(loop, CPR3_REG_SENSOR_MASK_READ(bank)) &
+	    BIT(aging->sensor % 32))
+		return -EAGAIN;
+
+	nbanks = DIV_ROUND_UP(sensors, 32);
+	gcnt = loop->gcnt * aging->gcnt_scale / 1000;
+	gcnt_restore[0] = cpr3_read(loop, CPR3_REG_GCNT(0));
+	gcnt_restore[1] = cpr3_read(loop, CPR3_REG_GCNT(1));
+
+	cpr3_write(loop, CPR3_REG_IRQ_EN,
+		   CPR3_IRQ_UP | CPR3_IRQ_DOWN | CPR3_IRQ_MID);
+	cpr3_write(loop, CPR3_REG_SENSOR_OWNER(aging->sensor), 0);
+	cpr3_write(loop, CPR3_REG_GCNT(0), gcnt);
+	cpr3_write(loop, CPR3_REG_GCNT(1), gcnt);
+	cpr3_write(loop, CPR3_REG_RO_MASK(0), 0);
+
+	for (i = 0; i < nbanks; i++) {
+		u32 mask = GENMASK(min(31U, sensors - 1 - i * 32), 0);
+
+		if (i == bank)
+			mask &= ~BIT(aging->sensor % 32);
+		cpr3_write(loop, CPR3_REG_SENSOR_MASK_WRITE(i), mask);
+		cpr3_write(loop, CPR3_REG_SENSOR_BYPASS_WRITE(i),
+			   i < CPR3_AGING_BANKS ? aging->bypass_mask[i] : 0);
+	}
+
+	if (desc->up_down_delay) {
+		cpr3_write(loop, CPR3_REG_CPR_TIMER_MID_CONT, 0);
+		cpr3_write(loop, CPR3_REG_CPR_TIMER_UP_DN_CONT, 0);
+	} else {
+		cpr3_write(loop, CPR3_REG_CPR_TIMER_AUTO_CONT, 0);
+	}
+
+	val = cpr3_read(loop, CPR3_REG_CPR_CTL);
+	val &= ~(CPR3_CPR_CTL_COUNT_MODE | CPR3_CPR_CTL_COUNT_REPEAT);
+	val |= FIELD_PREP(CPR3_CPR_CTL_COUNT_MODE,
+			  CPR3_CPR_CTL_COUNT_MODE_ALL_AT_ONCE_MIN);
+	cpr3_write(loop, CPR3_REG_CPR_CTL, val);
+	cpr3_loop_enable(loop, true);
+
+	ret = cpr3_loop_wait_idle(loop);
+	if (ret)
+		goto restore;
+
+	val = cpr3_read(loop, CPR3_REG_CPR_CTL);
+	val &= ~CPR3_CPR_CTL_COUNT_MODE;
+	val |= FIELD_PREP(CPR3_CPR_CTL_COUNT_MODE,
+			  CPR3_CPR_CTL_COUNT_MODE_ALL_AT_ONCE_AGE);
+	cpr3_write(loop, CPR3_REG_CPR_CTL, val);
+
+	for (i = 0; i < CPR3_AGING_ITERATIONS; i++) {
+		u32 res, qmin, qmax;
+
+		cpr3_write(loop, CPR3_REG_CONT_CMD, CPR3_CONT_CMD_NACK);
+		ret = cpr3_loop_wait_idle(loop);
+		if (ret)
+			goto restore;
+
+		if (!(cpr3_read(loop, CPR3_REG_CPR_STATUS) &
+		      CPR3_CPR_STATUS_PAGE_IS_AGE))
+			continue;
+
+		/* Scale the quotients to the gate count of the fused value */
+		res = cpr3_read(loop, CPR3_REG_RESULT1(0));
+		qmin = FIELD_GET(CPR3_RESULT1_QUOT_MIN, res) *
+		       (loop->gcnt + 1) / (gcnt + 1);
+		qmax = FIELD_GET(CPR3_RESULT1_QUOT_MAX, res) *
+		       (loop->gcnt + 1) / (gcnt + 1);
+
+		if (FIELD_GET(CPR3_RESULT1_RO_MAX, res) == 1)
+			results[count++] = qmax - qmin;
+		else
+			results[count++] = qmin - qmax;
+	}
+
+	if (count <= 2 * CPR3_AGING_FILTER) {
+		ret = -EBUSY;
+		goto restore;
+	}
+
+	sort(results, count, sizeof(*results), cpr3_cmp_int, NULL);
+	for (i = CPR3_AGING_FILTER; i < count - CPR3_AGING_FILTER; i++)
+		sum += results[i];
+	*quot_diff = sum / (int)(count - 2 * CPR3_AGING_FILTER);
+
+restore:
+	cpr3_loop_enable(loop, false);
+	cpr3_write(loop, CPR3_REG_IRQ_EN, loop->irq_en);
+	cpr3_write(loop, CPR3_REG_RO_MASK(0), loop->ro_mask[0]);
+	cpr3_write(loop, CPR3_REG_GCNT(0), gcnt_restore[0]);
+	cpr3_write(loop, CPR3_REG_GCNT(1), gcnt_restore[1]);
+
+	val = div_u64((u64)desc->clock_rate * desc->loop_time, NSEC_PER_SEC);
+	if (desc->up_down_delay) {
+		cpr3_write(loop, CPR3_REG_CPR_TIMER_MID_CONT, val);
+		cpr3_write(loop, CPR3_REG_CPR_TIMER_UP_DN_CONT,
+			   div_u64((u64)desc->clock_rate * desc->up_down_delay,
+				   NSEC_PER_SEC));
+	} else {
+		cpr3_write(loop, CPR3_REG_CPR_TIMER_AUTO_CONT, val);
+	}
+
+	for (i = 0; i < nbanks; i++) {
+		cpr3_write(loop, CPR3_REG_SENSOR_MASK_WRITE(i), 0);
+		cpr3_write(loop, CPR3_REG_SENSOR_BYPASS_WRITE(i), 0);
+	}
+
+	val = cpr3_read(loop, CPR3_REG_CPR_CTL);
+	val &= ~(CPR3_CPR_CTL_COUNT_MODE | CPR3_CPR_CTL_COUNT_REPEAT);
+	val |= FIELD_PREP(CPR3_CPR_CTL_COUNT_MODE, desc->count_mode) |
+	       FIELD_PREP(CPR3_CPR_CTL_COUNT_REPEAT, desc->count_repeat);
+	cpr3_write(loop, CPR3_REG_CPR_CTL, val);
+
+	cpr3_write(loop, CPR3_REG_SENSOR_OWNER(aging->sensor),
+		   cpr3_loop_sensor_owner(desc, aging->sensor));
+	cpr3_write(loop, CPR3_REG_IRQ_CLEAR,
+		   CPR3_IRQ_UP | CPR3_IRQ_DOWN | CPR3_IRQ_MID);
+
+	return ret;
+}
+EXPORT_SYMBOL_GPL(cpr3_loop_measure_aging);
+
 MODULE_DESCRIPTION("Core Power Reduction (CPR) common");
 MODULE_LICENSE("GPL");
diff --git a/drivers/pmdomain/qcom/cpr-common.h b/drivers/pmdomain/qcom/cpr-common.h
index f01bf0dd8358..7ec82b9a099b 100644
--- a/drivers/pmdomain/qcom/cpr-common.h
+++ b/drivers/pmdomain/qcom/cpr-common.h
@@ -206,10 +206,12 @@ struct cpr3_loop_desc {
  * @irq_en:  armed step requests
  * @ro_mask: per thread programmed RO mask
  * @quot:    per thread programmed target quotients
+ * @gcnt:    gate count of the measurements
  */
 struct cpr3_loop {
 	void __iomem *base;
 	const struct cpr3_loop_desc *desc;
+	u32 gcnt;
 	bool on;
 	u32 irq_en;
 	u32 ro_mask[CPR3_LOOP_MAX_THREADS];
@@ -231,3 +233,20 @@ void cpr3_loop_arm(struct cpr3_loop *loop, bool can_up, bool can_down);
 enum cpr3_loop_request cpr3_loop_request(struct cpr3_loop *loop);
 void cpr3_loop_ack(struct cpr3_loop *loop, bool up, bool stepped,
 		   bool can_up, bool can_down);
+
+#define CPR3_AGING_BANKS	2
+
+/**
+ * struct cpr3_aging_desc - CPR3 aging sensor parameters
+ * @sensor:      the aging sensor
+ * @bypass_mask: per bank sensors to bypass while measuring
+ * @gcnt_scale:  per mille scaling of the gate count while measuring
+ */
+struct cpr3_aging_desc {
+	unsigned int sensor;
+	u32 bypass_mask[CPR3_AGING_BANKS];
+	unsigned int gcnt_scale;
+};
+
+int cpr3_loop_measure_aging(struct cpr3_loop *loop,
+			    const struct cpr3_aging_desc *aging, int *quot_diff);
diff --git a/drivers/pmdomain/qcom/cpr3-regs.h b/drivers/pmdomain/qcom/cpr3-regs.h
index 0ae220076af1..bdd9c0c1af4a 100644
--- a/drivers/pmdomain/qcom/cpr3-regs.h
+++ b/drivers/pmdomain/qcom/cpr3-regs.h
@@ -25,6 +25,7 @@
 
 #define CPR3_REG_CPR_STATUS			0x8
 #define CPR3_CPR_STATUS_BUSY			BIT(0)
+#define CPR3_CPR_STATUS_PAGE_IS_AGE		BIT(1)
 
 /* Absent on controllers supporting HW closed loop, but for CPR4 APSS */
 #define CPR3_REG_CPR_TIMER_AUTO_CONT		0xc
@@ -34,7 +35,10 @@
 #define CPR3_CPR_STEP_QUOT_MAX			GENMASK(11, 6)
 
 #define CPR3_REG_GCNT(ro)			(0xa0 + 0x4 * (ro))
+#define CPR3_REG_SENSOR_BYPASS_WRITE(bank)	(0xe0 + 0x4 * (bank))
 #define CPR3_REG_PD_THROTTLE			0xe8
+#define CPR3_REG_SENSOR_MASK_WRITE(bank)	(0x120 + 0x4 * (bank))
+#define CPR3_REG_SENSOR_MASK_READ(bank)		(0x140 + 0x4 * (bank))
 #define CPR3_REG_SENSOR_OWNER(sensor)		(0x200 + 0x4 * (sensor))
 
 #define CPR3_REG_LAST_MEASUREMENT		0x7f8

-- 
2.47.3

