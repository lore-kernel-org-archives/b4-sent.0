From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Wed, 23 Dec 2026 02:18:56 +0200
Subject: [PATCH 02/14] cpufreq: qcom-cpufreq-hw: report the applied
 frequency on OSM platforms
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-qcom-cpufreq-hw-fixes-v1-2-5ac11efbcc23@oss.qualcomm.com>
References: <20261223-qcom-cpufreq-hw-fixes-v1-0-5ac11efbcc23@oss.qualcomm.com>
In-Reply-To: <20261223-qcom-cpufreq-hw-fixes-v1-0-5ac11efbcc23@oss.qualcomm.com>
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3915;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=im/H0zhUhd17mHRyB1c2JJFiWrtmmgFe4+PSueHtzXo=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrKxNxnM2arZN2HXUY5wrR5h+Ex5DzjTKC9ZA1T
 UX2KVRoaNqJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCaysTcQAKCRCLPIo+Aiko
 1U4CB/0TaFBhWsXuEQj+vv7y/zqYiYpGCLhE5nvMY4cNmE62MJO5X7Gmaxd2WoVFsAZ+Pui/UKk
 P6BJYqqCt1LUycm7rzb+mGfrD2PIjb6Wh+JZWxEvg83UzAVPqsEAgKAj2GIG5SbblKzYAch+BJ8
 C7hzByATCmlKyZwlzlYbLdBYSPTlYykvSF8rx91Ag4/dXw7hZtw5THgZHlRPUQhmPwtQ+06e5f6
 1exJlEpuu9YDnS8NnBV/TFiocVxWafIzKnf1ZBj1AJkMmRmygMJ7bGDlzHvuZQhXBtf8pnKNR2W
 6w4X7jY3pjOcX61kqytMbVEBOzycUkHeOTzYI9ASOoTZbvX9
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On OSM platforms with an LMh interrupt, such as Qualcomm SDM845 and
QCM2290, cpufreq_driver->get() returns the frequency from register
0x704. That register holds the LMh frequency limit rather than the
frequency the cluster runs at: it reads 2995.2 MHz whenever the cluster
is not throttled, whatever cpufreq has requested, so cpuinfo_cur_freq
reports a frequency the CPU never runs at.

Bits 23:16 of register 0x700 hold the L value OSM applies: the request,
capped by the active limits. On SDM845, QCM2290 and SM8150 it follows
the requested frequency and the LMh throttling. Report it instead. Keep
using the limit for the HW pressure, as it describes the capacity
available regardless of the current request.

Fixes: c72cf0cb1d77 ("cpufreq: qcom-hw: Fix the frequency returned by cpufreq_driver->get()")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/cpufreq/qcom-cpufreq-hw.c | 26 +++++++++++++++++++++-----
 1 file changed, 21 insertions(+), 5 deletions(-)

diff --git a/drivers/cpufreq/qcom-cpufreq-hw.c b/drivers/cpufreq/qcom-cpufreq-hw.c
index 8c9e5017278d..a93277b89836 100644
--- a/drivers/cpufreq/qcom-cpufreq-hw.c
+++ b/drivers/cpufreq/qcom-cpufreq-hw.c
@@ -43,6 +43,7 @@ struct qcom_cpufreq_soc_data {
 	u32 reg_perf_state;
 	u32 lut_max_entries;
 	u8 lut_row_size;
+	u8 domain_state_lval_shift;
 };
 
 struct qcom_cpufreq_data {
@@ -132,16 +133,27 @@ static int qcom_cpufreq_hw_target_index(struct cpufreq_policy *policy,
 	return 0;
 }
 
+static unsigned long qcom_cpufreq_get_domain_state_freq(struct qcom_cpufreq_data *data)
+{
+	const struct qcom_cpufreq_soc_data *soc_data = qcom_cpufreq.soc_data;
+	unsigned int lval;
+
+	lval = readl_relaxed(data->base + soc_data->reg_domain_state);
+	lval = (lval >> soc_data->domain_state_lval_shift) & LUT_L_VAL;
+
+	return lval * xo_rate;
+}
+
 static unsigned long qcom_lmh_get_throttle_freq(struct qcom_cpufreq_data *data)
 {
 	unsigned int lval;
 
-	if (qcom_cpufreq.soc_data->reg_current_vote)
+	if (qcom_cpufreq.soc_data->reg_current_vote) {
 		lval = readl_relaxed(data->base + qcom_cpufreq.soc_data->reg_current_vote) & 0x3ff;
-	else
-		lval = readl_relaxed(data->base + qcom_cpufreq.soc_data->reg_domain_state) & 0xff;
+		return lval * xo_rate;
+	}
 
-	return lval * xo_rate;
+	return qcom_cpufreq_get_domain_state_freq(data);
 }
 
 /* Get the frequency requested by the cpufreq core for the CPU */
@@ -173,7 +185,7 @@ static unsigned int __qcom_cpufreq_hw_get(struct cpufreq_policy *policy)
 	data = policy->driver_data;
 
 	if (data->throttle_irq >= 0)
-		return qcom_lmh_get_throttle_freq(data) / HZ_PER_KHZ;
+		return qcom_cpufreq_get_domain_state_freq(data) / HZ_PER_KHZ;
 
 	return qcom_cpufreq_get_freq(policy);
 }
@@ -405,6 +417,7 @@ static irqreturn_t qcom_lmh_dcvs_handle_irq(int irq, void *data)
 
 static const struct qcom_cpufreq_soc_data qcom_soc_data = {
 	.reg_enable = 0x0,
+	.reg_domain_state = 0x700,
 	.reg_dcvs_ctrl = 0xbc,
 	.reg_freq_lut = 0x110,
 	.reg_volt_lut = 0x114,
@@ -412,6 +425,7 @@ static const struct qcom_cpufreq_soc_data qcom_soc_data = {
 	.reg_perf_state = 0x920,
 	.lut_row_size = 32,
 	.lut_max_entries = LUT_MAX_ENTRIES,
+	.domain_state_lval_shift = 16,
 };
 
 static const struct qcom_cpufreq_soc_data epss_soc_data = {
@@ -424,6 +438,7 @@ static const struct qcom_cpufreq_soc_data epss_soc_data = {
 	.reg_perf_state = 0x320,
 	.lut_row_size = 4,
 	.lut_max_entries = LUT_MAX_ENTRIES,
+	.domain_state_lval_shift = 0,
 };
 
 static const struct qcom_cpufreq_soc_data shikra_epss_soc_data = {
@@ -436,6 +451,7 @@ static const struct qcom_cpufreq_soc_data shikra_epss_soc_data = {
 	.reg_perf_state = 0x320,
 	.lut_row_size = 4,
 	.lut_max_entries = 12,
+	.domain_state_lval_shift = 0,
 };
 
 static const struct of_device_id qcom_cpufreq_hw_match[] = {

-- 
2.47.3

