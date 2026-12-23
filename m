From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Wed, 23 Dec 2026 02:18:58 +0200
Subject: [PATCH 04/14] cpufreq: qcom-cpufreq-hw: don't report boost
 fallbacks as HW pressure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-qcom-cpufreq-hw-fixes-v1-4-5ac11efbcc23@oss.qualcomm.com>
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
 devicetree@vger.kernel.org, 
 Vivek Aknurwar <vivek.aknurwar@oss.qualcomm.com>, 
 Mike Tipton <mike.tipton@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2382;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=7mvQ+bxMhuDBoVa6QEps7URTraaTGR0v+3uYffjOx2w=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrKxNySnixQCHmfwVxNaGJzju5knhtXybyaTY8n
 L2/My5t4t6JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCaysTcgAKCRCLPIo+Aiko
 1aY9CACpf2ZbxOifNbBtBUKLHfiGPLMrppRrcFLHM0R7xSxHf03qUzyBJRh6k1CfYc7ZIUF2CFB
 APfuNntjPgUR9TkLYFn+tMCWmIFEAS2yp8EL/I706ebOSYQ+9lsj3/fZ2f6Wt8sFr7wSaBab/ec
 LEX0OlZYArR2xc+9bFHxKwmIrv0JEjyEdQ9+LWHiQA3VeRJ4S/0u+RxXu5Bx/cK5T4JzGA6qi+2
 wvj4oSv+9lmHAx+/QpmjZ7pHn5AmkEN/4YFP/5ymYYJDkb1xDR7Lv7wBPcJSQsUfjkDlKtBAdYH
 H/O6AWeeDYCtUvyVk3zeWxcue23iAdE/l1DGXBdykk1UbF5U
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Vivek Aknurwar <vivek.aknurwar@oss.qualcomm.com>

The hardware grants boost frequencies only while their core-count
conditions hold: on Qualcomm SM8550, CPU7 runs its 3187.2 MHz row only
while CPUs 3-6 are idle and falls back to 2956.8 MHz otherwise. With
boost enabled, the LMh polling loop treats such a fallback as
throttling: it keeps polling and reports HW pressure, reducing the
scheduler's view of the CPU capacity although nothing is thermally
constrained.

Apply HW pressure only when the frequency drops below the highest
non-boost frequency.

Signed-off-by: Vivek Aknurwar <vivek.aknurwar@oss.qualcomm.com>
Signed-off-by: Mike Tipton <mike.tipton@oss.qualcomm.com>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/cpufreq/qcom-cpufreq-hw.c | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/drivers/cpufreq/qcom-cpufreq-hw.c b/drivers/cpufreq/qcom-cpufreq-hw.c
index 8c060c5e8f88..03079d213cd0 100644
--- a/drivers/cpufreq/qcom-cpufreq-hw.c
+++ b/drivers/cpufreq/qcom-cpufreq-hw.c
@@ -60,6 +60,7 @@ struct qcom_cpufreq_data {
 	struct delayed_work throttle_work;
 	struct cpufreq_policy *policy;
 	struct clk_hw cpu_clk;
+	unsigned int last_non_boost_freq;
 
 	bool per_core_dcvs;
 	u8 alt_lval;
@@ -222,7 +223,7 @@ static int qcom_cpufreq_hw_read_lut(struct device *cpu_dev,
 {
 	u32 data, src, lval, i, core_count, prev_freq = 0, freq;
 	u32 volt;
-	struct cpufreq_frequency_table	*table;
+	struct cpufreq_frequency_table	*table, *pos;
 	struct dev_pm_opp *opp;
 	unsigned long rate;
 	int ret;
@@ -315,6 +316,12 @@ static int qcom_cpufreq_hw_read_lut(struct device *cpu_dev,
 
 	table[i].frequency = CPUFREQ_TABLE_END;
 	policy->freq_table = table;
+
+	cpufreq_for_each_valid_entry(pos, table)
+		if (!(pos->flags & CPUFREQ_BOOST_FREQ))
+			drv_data->last_non_boost_freq = max(drv_data->last_non_boost_freq,
+							    pos->frequency);
+
 	dev_pm_opp_set_sharing_cpus(cpu_dev, policy->cpus);
 
 	return 0;
@@ -387,6 +394,9 @@ static void qcom_lmh_dcvs_notify(struct qcom_cpufreq_data *data)
 		throttled_freq = policy->cpuinfo.max_freq;
 		enable_irq(data->throttle_irq);
 	} else {
+		if (throttled_freq >= data->last_non_boost_freq)
+			throttled_freq = policy->cpuinfo.max_freq;
+
 		mod_delayed_work(system_highpri_wq, &data->throttle_work,
 				 msecs_to_jiffies(10));
 	}

-- 
2.47.3

