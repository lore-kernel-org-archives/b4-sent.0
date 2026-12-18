From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:11:53 +0200
Subject: [PATCH v16 27/70] pmdomain: qcom: add the CPR3 register map
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-27-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4068;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=f04TiWm0dRjK9nSOQvCKQ6gex6dp0FO0srvh0v+bxMM=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb2xNz5f1hk0Igg9jyVStS4OOOR6SuS9dw0JP
 REJNYhd+/qJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9sQAKCRCLPIo+Aiko
 1XMjB/9UC3ihT1VOizsh1Z1yZoxexzmsw3/4L9m9HvJzINGG8qKAWyQjOnoAL7kTuZapcnh4xDP
 GLP+6jy4HPTILgbCanA1nAIInSEL5loTbuhiWtDXU52FP8bTt9ddt8joAxjhpvzLiKsyGpb+O4F
 iv6Gc2ueGz9db7MINYwS6TjLry4qkj3tmu/rGw1/3BNhNS6OpmySl1AM3i68Mtuq3uN9zlkvuDy
 M7Lf1T4yVBqPP8ZTcfXum1j6yDzTshiqwh2De0mZ46mLaFm94mlp2UVAkBrgXf0v3+q9kx9i9z2
 MOoQj/r64h0TCsa8aOD0uwoYTFiyY4ShSeS0dSjDx58yf+i3
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CPRh driver and the GFX and CPU CPR3 drivers that follow all program
the same CPR3 register block. Describe it once, in a header they can
share, instead of in each driver under its own names.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pmdomain/qcom/cpr3-regs.h | 96 +++++++++++++++++++++++++++++++++++++++
 1 file changed, 96 insertions(+)

diff --git a/drivers/pmdomain/qcom/cpr3-regs.h b/drivers/pmdomain/qcom/cpr3-regs.h
new file mode 100644
index 000000000000..0ae220076af1
--- /dev/null
+++ b/drivers/pmdomain/qcom/cpr3-regs.h
@@ -0,0 +1,96 @@
+/* SPDX-License-Identifier: GPL-2.0-only */
+/*
+ * Copyright (c) Qualcomm Technologies, Inc. and/or its subsidiaries.
+ */
+
+#ifndef __QCOM_CPR3_REGS_H__
+#define __QCOM_CPR3_REGS_H__
+
+#include <linux/bits.h>
+
+#define CPR3_RO_COUNT				16
+#define CPR3_RO_MASK				GENMASK(CPR3_RO_COUNT - 1, 0)
+
+#define CPR3_REG_CPR_VERSION			0x0
+
+#define CPR3_REG_CPR_CTL			0x4
+#define CPR3_CPR_CTL_LOOP_EN			BIT(0)
+#define CPR3_CPR_CTL_IDLE_CLOCKS		GENMASK(5, 1)
+#define CPR3_CPR_CTL_COUNT_MODE			GENMASK(7, 6)
+#define CPR3_CPR_CTL_COUNT_MODE_ALL_AT_ONCE_MIN	0
+#define CPR3_CPR_CTL_COUNT_MODE_ALL_AT_ONCE_MAX	1
+#define CPR3_CPR_CTL_COUNT_MODE_STAGGERED	2
+#define CPR3_CPR_CTL_COUNT_MODE_ALL_AT_ONCE_AGE	3
+#define CPR3_CPR_CTL_COUNT_REPEAT		GENMASK(31, 9)
+
+#define CPR3_REG_CPR_STATUS			0x8
+#define CPR3_CPR_STATUS_BUSY			BIT(0)
+
+/* Absent on controllers supporting HW closed loop, but for CPR4 APSS */
+#define CPR3_REG_CPR_TIMER_AUTO_CONT		0xc
+
+#define CPR3_REG_CPR_STEP_QUOT			0x14
+#define CPR3_CPR_STEP_QUOT_MIN			GENMASK(5, 0)
+#define CPR3_CPR_STEP_QUOT_MAX			GENMASK(11, 6)
+
+#define CPR3_REG_GCNT(ro)			(0xa0 + 0x4 * (ro))
+#define CPR3_REG_PD_THROTTLE			0xe8
+#define CPR3_REG_SENSOR_OWNER(sensor)		(0x200 + 0x4 * (sensor))
+
+#define CPR3_REG_LAST_MEASUREMENT		0x7f8
+#define CPR3_LAST_MEAS_THREAD_DN(t)		BIT(t)
+#define CPR3_LAST_MEAS_THREAD_UP(t)		BIT(4 + (t))
+#define CPR3_LAST_MEAS_AGGR_DN			BIT(8)
+#define CPR3_LAST_MEAS_AGGR_MID			BIT(9)
+#define CPR3_LAST_MEAS_AGGR_UP			BIT(10)
+#define CPR3_LAST_MEAS_VALID			BIT(11)
+#define CPR3_LAST_MEAS_SAW_ERROR		BIT(12)
+#define CPR3_LAST_MEAS_PD_BYPASS		GENMASK(23, 16)
+
+#define CPR3_REG_CONT_CMD			0x800
+#define CPR3_CONT_CMD_ACK			0x1
+#define CPR3_CONT_CMD_NACK			0x0
+
+#define CPR3_REG_THRESH(t)			(0x808 + 0x440 * (t))
+#define CPR3_THRESH_CONS_DOWN			GENMASK(3, 0)
+#define CPR3_THRESH_CONS_UP			GENMASK(7, 4)
+#define CPR3_THRESH_DOWN_THRESH			GENMASK(12, 8)
+#define CPR3_THRESH_UP_THRESH			GENMASK(17, 13)
+
+#define CPR3_REG_RO_MASK(t)			(0x80c + 0x440 * (t))
+
+#define CPR3_REG_RESULT0(t)			(0x810 + 0x440 * (t))
+#define CPR3_RESULT0_BUSY			BIT(0)
+#define CPR3_RESULT0_STEP_DN			BIT(1)
+#define CPR3_RESULT0_STEP_UP			BIT(2)
+#define CPR3_RESULT0_ERROR_STEPS		GENMASK(7, 3)
+#define CPR3_RESULT0_ERROR			GENMASK(19, 8)
+#define CPR3_RESULT0_NEG			BIT(20)
+
+#define CPR3_REG_RESULT1(t)			(0x814 + 0x440 * (t))
+#define CPR3_RESULT1_QUOT_MIN			GENMASK(11, 0)
+#define CPR3_RESULT1_QUOT_MAX			GENMASK(23, 12)
+#define CPR3_RESULT1_RO_MIN			GENMASK(27, 24)
+#define CPR3_RESULT1_RO_MAX			GENMASK(31, 28)
+
+#define CPR3_REG_RESULT2(t)			(0x818 + 0x440 * (t))
+#define CPR3_RESULT2_STEP_QUOT_MIN		GENMASK(5, 0)
+#define CPR3_RESULT2_STEP_QUOT_MAX		GENMASK(11, 6)
+#define CPR3_RESULT2_SENSOR_MIN			GENMASK(23, 16)
+#define CPR3_RESULT2_SENSOR_MAX			GENMASK(31, 24)
+
+#define CPR3_REG_IRQ_EN				0x81c
+#define CPR3_REG_IRQ_CLEAR			0x820
+#define CPR3_REG_IRQ_STATUS			0x824
+#define CPR3_IRQ_UP				BIT(3)
+#define CPR3_IRQ_MID				BIT(2)
+#define CPR3_IRQ_DOWN				BIT(1)
+
+#define CPR3_REG_TARGET_QUOT(t, ro)		(0x840 + 0x440 * (t) + 0x4 * (ro))
+
+#define CPR3_REG_HW_CLOSED_LOOP			0x3000
+#define CPR3_HW_CLOSED_LOOP_DISABLE		BIT(0)
+#define CPR3_REG_CPR_TIMER_MID_CONT		0x3004
+#define CPR3_REG_CPR_TIMER_UP_DN_CONT		0x3008
+
+#endif /* __QCOM_CPR3_REGS_H__ */

-- 
2.47.3

