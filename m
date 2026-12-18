From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:11:55 +0200
Subject: [PATCH v16 29/70] pmdomain: qcom: cpr-common: add the CPR3
 software closed loop
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-29-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=11825;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=iX66bo/X0sWrgVAP2vHfE4q8Ul0jSlh6WhwpUT4SyFs=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb2zvUvWdLwdyaFCLZZPLk1GNB+e5F1A/rve4
 IDhhQ3pW1KJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9swAKCRCLPIo+Aiko
 1bgUB/oDssyFEndXCWI59sRpK8x7u5xPCTcQdHtlPQ0WQP2p5BtJh9vN5FM30NAs2IgGYQHpQoG
 MQm3RQpEpDUMj3i9n/RfXSKMtNati/sDwlyg1E4PZsrW988aelfurOm0d4edafLdHIeHMzZ/Fib
 SXDo/hRBU+YR0iGq8SxDzLe8QsOelNAhzHPnY9As2tTBTcZqm+z5C0T7cVd3UkvPWeM9jjcR/zD
 MSie9q+kqwLqzWDrVUtxbz1mzQOhaP65FsCqQ4fVu9MyoxmiEH3HofCHmb1G95zCJ8LTVXbIdFr
 k7EQqeWImUeK6f8Whi9MBdVJuMf8H0msiIOwp1In8JzLUl1A
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GFX and CPU CPR3 drivers that follow both run a software closed
loop on their controllers: the controller setup, the target
programming, the arming of the step requests and the CONT_CMD
handshake. Only the number of threads and the timers of the controllers
capable of HW closed loop differ, and a single implementation means
fixes are made once.

Add the loop to cpr-common, described by the controller timing and the
per-thread sensor ranges and thresholds, and leave the choice of the
voltage step and its limits to the drivers.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/cpr-common.c | 216 +++++++++++++++++++++++++++++++++++++
 drivers/pmdomain/qcom/cpr-common.h |  85 +++++++++++++++
 2 files changed, 301 insertions(+)

diff --git a/drivers/pmdomain/qcom/cpr-common.c b/drivers/pmdomain/qcom/cpr-common.c
index 7bb5457683dc..7a44cd6ee00a 100644
--- a/drivers/pmdomain/qcom/cpr-common.c
+++ b/drivers/pmdomain/qcom/cpr-common.c
@@ -4,6 +4,7 @@
  * Copyright (c) 2019, Linaro Limited
  */
 
+#include <linux/bitfield.h>
 #include <linux/bitops.h>
 #include <linux/clk.h>
 #include <linux/debugfs.h>
@@ -395,5 +396,220 @@ int cpr_check_vreg_constraints(struct device *dev, struct regulator *vreg,
 }
 EXPORT_SYMBOL_GPL(cpr_check_vreg_constraints);
 
+static void cpr3_write(struct cpr3_loop *loop, u32 offset, u32 value)
+{
+	writel(value, loop->base + offset);
+}
+
+static u32 cpr3_read(struct cpr3_loop *loop, u32 offset)
+{
+	return readl(loop->base + offset);
+}
+
+/**
+ * cpr3_loop_init() - set a CPR3 controller up for a software closed loop
+ * @loop:    loop state
+ * @base:    controller registers
+ * @desc:    loop parameters
+ * @ro_used: mask of the ROs any corner may use
+ *
+ * Controllers capable of HW closed loop time the loop with their mid and
+ * up/down timers and get their HW closed loop disabled.
+ */
+void cpr3_loop_init(struct cpr3_loop *loop, void __iomem *base,
+		    const struct cpr3_loop_desc *desc, u32 ro_used)
+{
+	unsigned int t, i;
+	u64 temp;
+	u32 gcnt;
+
+	loop->base = base;
+	loop->desc = desc;
+
+	/* GCNT == 0 means one reference clock cycle */
+	temp = (u64)desc->clock_rate * desc->sensor_time;
+	gcnt = DIV_ROUND_UP_ULL(temp, NSEC_PER_SEC) - 1;
+	for (i = 0; i < CPR3_RO_COUNT; i++)
+		if (ro_used & BIT(i))
+			cpr3_write(loop, CPR3_REG_GCNT(i), gcnt);
+
+	temp = div_u64((u64)desc->clock_rate * desc->loop_time, NSEC_PER_SEC);
+	if (desc->up_down_delay) {
+		cpr3_write(loop, CPR3_REG_CPR_TIMER_MID_CONT, temp);
+		temp = div_u64((u64)desc->clock_rate * desc->up_down_delay,
+			       NSEC_PER_SEC);
+		cpr3_write(loop, CPR3_REG_CPR_TIMER_UP_DN_CONT, temp);
+	} else {
+		cpr3_write(loop, CPR3_REG_CPR_TIMER_AUTO_CONT, temp);
+	}
+
+	cpr3_write(loop, CPR3_REG_CPR_CTL,
+		   FIELD_PREP(CPR3_CPR_CTL_IDLE_CLOCKS, desc->idle_clocks) |
+		   FIELD_PREP(CPR3_CPR_CTL_COUNT_MODE, desc->count_mode) |
+		   FIELD_PREP(CPR3_CPR_CTL_COUNT_REPEAT, desc->count_repeat));
+
+	cpr3_write(loop, CPR3_REG_CPR_STEP_QUOT,
+		   FIELD_PREP(CPR3_CPR_STEP_QUOT_MIN, desc->step_quot_min) |
+		   FIELD_PREP(CPR3_CPR_STEP_QUOT_MAX, desc->step_quot_max));
+
+	for (t = 0; t < desc->num_threads; t++) {
+		const struct cpr3_loop_thread_desc *tdesc = &desc->threads[t];
+
+		for (i = tdesc->sensor_first; i <= tdesc->sensor_last; i++)
+			cpr3_write(loop, CPR3_REG_SENSOR_OWNER(i), t);
+
+		cpr3_write(loop, CPR3_REG_THRESH(t),
+			   FIELD_PREP(CPR3_THRESH_CONS_DOWN, tdesc->consecutive_down) |
+			   FIELD_PREP(CPR3_THRESH_CONS_UP, tdesc->consecutive_up) |
+			   FIELD_PREP(CPR3_THRESH_DOWN_THRESH, tdesc->down_threshold) |
+			   FIELD_PREP(CPR3_THRESH_UP_THRESH, tdesc->up_threshold));
+
+		cpr3_write(loop, CPR3_REG_RO_MASK(t), CPR3_RO_MASK);
+		loop->ro_mask[t] = CPR3_RO_MASK;
+	}
+
+	if (desc->up_down_delay)
+		cpr3_write(loop, CPR3_REG_HW_CLOSED_LOOP,
+			   CPR3_HW_CLOSED_LOOP_DISABLE);
+
+	cpr3_write(loop, CPR3_REG_IRQ_EN, 0);
+	cpr3_write(loop, CPR3_REG_IRQ_CLEAR, CPR3_IRQ_UP | CPR3_IRQ_DOWN);
+}
+EXPORT_SYMBOL_GPL(cpr3_loop_init);
+
+void cpr3_loop_enable(struct cpr3_loop *loop, bool enable)
+{
+	u32 val = cpr3_read(loop, CPR3_REG_CPR_CTL);
+
+	val &= ~CPR3_CPR_CTL_LOOP_EN;
+	if (enable)
+		val |= CPR3_CPR_CTL_LOOP_EN;
+	cpr3_write(loop, CPR3_REG_CPR_CTL, val);
+	loop->on = enable;
+}
+EXPORT_SYMBOL_GPL(cpr3_loop_enable);
+
+/**
+ * cpr3_loop_set_targets() - program the measurement targets of a thread
+ * @loop:    loop state
+ * @thread:  CPR thread
+ * @ro_mask: ROs the thread does not measure
+ * @quot:    target quotient of each RO
+ */
+void cpr3_loop_set_targets(struct cpr3_loop *loop, unsigned int thread,
+			   u32 ro_mask, const u32 *quot)
+{
+	unsigned int i;
+
+	for (i = 0; i < CPR3_RO_COUNT; i++) {
+		if (!(ro_mask & BIT(i)) && quot[i] != loop->quot[thread][i])
+			cpr3_write(loop, CPR3_REG_TARGET_QUOT(thread, i),
+				   quot[i]);
+		loop->quot[thread][i] = quot[i];
+	}
+
+	if (ro_mask != loop->ro_mask[thread])
+		cpr3_write(loop, CPR3_REG_RO_MASK(thread), ro_mask);
+	loop->ro_mask[thread] = ro_mask;
+}
+EXPORT_SYMBOL_GPL(cpr3_loop_set_targets);
+
+/* Arm the step requests the rail can still follow */
+void cpr3_loop_arm(struct cpr3_loop *loop, bool can_up, bool can_down)
+{
+	loop->irq_en = (can_up ? CPR3_IRQ_UP : 0) |
+		       (can_down ? CPR3_IRQ_DOWN : 0);
+
+	cpr3_write(loop, CPR3_REG_IRQ_CLEAR, CPR3_IRQ_UP | CPR3_IRQ_DOWN);
+	cpr3_write(loop, CPR3_REG_IRQ_EN, loop->irq_en);
+}
+EXPORT_SYMBOL_GPL(cpr3_loop_arm);
+
+#define CPR3_LOOP_TOGGLE_TIMEOUT_US	200
+
+static void cpr3_loop_cont(struct cpr3_loop *loop, bool ack)
+{
+	cpr3_write(loop, CPR3_REG_IRQ_CLEAR, CPR3_IRQ_UP | CPR3_IRQ_DOWN);
+	cpr3_write(loop, CPR3_REG_CONT_CMD,
+		   ack ? CPR3_CONT_CMD_ACK : CPR3_CONT_CMD_NACK);
+}
+
+/**
+ * cpr3_loop_request() - get the step requested by the controller
+ * @loop: loop state
+ *
+ * Interrupts which cannot be acted upon are handled here: they arrive with
+ * the loop stopped, while a thread is still measuring, or with no request
+ * at all when HW and SW got out of sync.
+ *
+ * Return: the requested step, CPR3_LOOP_NONE when there is nothing to do;
+ * the up request wins when both are set. A step has to be completed with
+ * cpr3_loop_ack().
+ */
+enum cpr3_loop_request cpr3_loop_request(struct cpr3_loop *loop)
+{
+	unsigned int t;
+	u32 status;
+
+	if (!loop->on) {
+		cpr3_loop_cont(loop, false);
+		return CPR3_LOOP_NONE;
+	}
+
+	status = cpr3_read(loop, CPR3_REG_IRQ_STATUS);
+	if (!(status & (CPR3_IRQ_UP | CPR3_IRQ_DOWN))) {
+		cpr3_loop_enable(loop, false);
+		readl_poll_timeout(loop->base + CPR3_REG_CPR_STATUS, status,
+				   status & CPR3_CPR_STATUS_BUSY, 10,
+				   CPR3_LOOP_TOGGLE_TIMEOUT_US);
+		cpr3_write(loop, CPR3_REG_IRQ_CLEAR,
+			   CPR3_IRQ_UP | CPR3_IRQ_DOWN);
+		readl_poll_timeout(loop->base + CPR3_REG_IRQ_STATUS, status,
+				   !(status & (CPR3_IRQ_UP | CPR3_IRQ_DOWN)),
+				   10, CPR3_LOOP_TOGGLE_TIMEOUT_US);
+		cpr3_loop_enable(loop, true);
+		return CPR3_LOOP_NONE;
+	}
+
+	for (t = 0; t < loop->desc->num_threads; t++) {
+		if (cpr3_read(loop, CPR3_REG_RESULT0(t)) & CPR3_RESULT0_BUSY) {
+			cpr3_loop_cont(loop, false);
+			return CPR3_LOOP_NONE;
+		}
+	}
+
+	return status & CPR3_IRQ_UP ? CPR3_LOOP_UP : CPR3_LOOP_DOWN;
+}
+EXPORT_SYMBOL_GPL(cpr3_loop_request);
+
+/**
+ * cpr3_loop_ack() - complete a step request
+ * @loop:     loop state
+ * @up:       the request was an up one
+ * @stepped:  the rail moved
+ * @can_up:   the rail can still go up
+ * @can_down: the rail can still go down
+ *
+ * A request in one direction makes the opposite one possible again.
+ */
+void cpr3_loop_ack(struct cpr3_loop *loop, bool up, bool stepped,
+		   bool can_up, bool can_down)
+{
+	u32 irq_en = loop->irq_en | (up ? CPR3_IRQ_DOWN : CPR3_IRQ_UP);
+
+	if (!can_up)
+		irq_en &= ~CPR3_IRQ_UP;
+	if (!can_down)
+		irq_en &= ~CPR3_IRQ_DOWN;
+
+	if (irq_en != loop->irq_en) {
+		loop->irq_en = irq_en;
+		cpr3_write(loop, CPR3_REG_IRQ_EN, irq_en);
+	}
+
+	cpr3_loop_cont(loop, stepped);
+}
+EXPORT_SYMBOL_GPL(cpr3_loop_ack);
+
 MODULE_DESCRIPTION("Core Power Reduction (CPR) common");
 MODULE_LICENSE("GPL");
diff --git a/drivers/pmdomain/qcom/cpr-common.h b/drivers/pmdomain/qcom/cpr-common.h
index 575d4409e89e..1e410803bcad 100644
--- a/drivers/pmdomain/qcom/cpr-common.h
+++ b/drivers/pmdomain/qcom/cpr-common.h
@@ -7,6 +7,8 @@
 #include <linux/pm_opp.h>
 #include <linux/regulator/consumer.h>
 
+#include "cpr3-regs.h"
+
 enum voltage_change_dir {
 	NO_CHANGE,
 	DOWN,
@@ -144,3 +146,86 @@ static inline int cpr_quot_adjustment(int ro_scale, int uV)
 {
 	return div_s64((s64)ro_scale * uV, 1000000);
 }
+
+#define CPR3_LOOP_MAX_THREADS	2
+
+/**
+ * struct cpr3_loop_thread_desc - CPR3 thread parameters
+ * @sensor_first:     first sensor owned by the thread
+ * @sensor_last:      last sensor owned by the thread
+ * @consecutive_up:   consecutive up measurements needed for an up request
+ * @consecutive_down: consecutive down measurements needed for a down request
+ * @up_threshold:     error steps needed to request a voltage increase
+ * @down_threshold:   error steps needed to request a voltage decrease
+ */
+struct cpr3_loop_thread_desc {
+	u8 sensor_first;
+	u8 sensor_last;
+	u8 consecutive_up;
+	u8 consecutive_down;
+	u8 up_threshold;
+	u8 down_threshold;
+};
+
+/**
+ * struct cpr3_loop_desc - CPR3 software closed-loop parameters
+ * @clock_rate:    CPR reference clock rate in Hz
+ * @sensor_time:   time in ns for one sensor measurement
+ * @loop_time:     delay in ns between measurement intervals
+ * @up_down_delay: delay in ns between consecutive up or down requests on
+ *                 controllers capable of HW closed loop, 0 on the others
+ * @idle_clocks:   idle clock cycles between measurements
+ * @step_quot_min: minimum quotient difference per vdd step
+ * @step_quot_max: maximum quotient difference per vdd step
+ * @count_mode:    sensor counting mode
+ * @count_repeat:  number of times each sensor measurement is repeated
+ * @num_threads:   number of entries in @threads
+ * @threads:       per thread parameters
+ */
+struct cpr3_loop_desc {
+	u32 clock_rate;
+	u32 sensor_time;
+	u32 loop_time;
+	u32 up_down_delay;
+	u8 idle_clocks;
+	u8 step_quot_min;
+	u8 step_quot_max;
+	u8 count_mode;
+	u32 count_repeat;
+	unsigned int num_threads;
+	const struct cpr3_loop_thread_desc *threads;
+};
+
+/**
+ * struct cpr3_loop - CPR3 software closed-loop state
+ * @base:    controller registers
+ * @desc:    loop parameters
+ * @on:      the loop is running
+ * @irq_en:  armed step requests
+ * @ro_mask: per thread programmed RO mask
+ * @quot:    per thread programmed target quotients
+ */
+struct cpr3_loop {
+	void __iomem *base;
+	const struct cpr3_loop_desc *desc;
+	bool on;
+	u32 irq_en;
+	u32 ro_mask[CPR3_LOOP_MAX_THREADS];
+	u32 quot[CPR3_LOOP_MAX_THREADS][CPR3_RO_COUNT];
+};
+
+enum cpr3_loop_request {
+	CPR3_LOOP_NONE,
+	CPR3_LOOP_UP,
+	CPR3_LOOP_DOWN,
+};
+
+void cpr3_loop_init(struct cpr3_loop *loop, void __iomem *base,
+		    const struct cpr3_loop_desc *desc, u32 ro_used);
+void cpr3_loop_enable(struct cpr3_loop *loop, bool enable);
+void cpr3_loop_set_targets(struct cpr3_loop *loop, unsigned int thread,
+			   u32 ro_mask, const u32 *quot);
+void cpr3_loop_arm(struct cpr3_loop *loop, bool can_up, bool can_down);
+enum cpr3_loop_request cpr3_loop_request(struct cpr3_loop *loop);
+void cpr3_loop_ack(struct cpr3_loop *loop, bool up, bool stepped,
+		   bool can_up, bool can_down);

-- 
2.47.3

