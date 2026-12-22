From: Alexandre Rapaille <alexandre@rapaille.org>
Date: Tue, 22 Dec 2026 09:29:44 +0100
Subject: [PATCH] cpufreq: qcom-hw: Fix reported frequency when not
 throttled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-cpufreq-lmh-limit-v1-1-d9702a795417@rapaille.org>
X-B4-Tracking: v=1; b=H4sIAPc0KmsC/yWMywrCMBBFf6XM2oFmRFF/RVzkMTEjbdomjQil/
 26iy3O492yQOQlnuHUbJH5LlilWUIcObNDxySiuMlBPZ0VEaOfiEy84jAEHGWVFp0799aiJ/MV
 B/c2JvXx+zfvjz7mYF9u1hdrC6Mxoko42NFXitGBzsO9fV48PJ5EAAAA=
X-Change-ID: 20261222-cpufreq-lmh-limit-d15093a22f8d
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Manivannan Sadhasivam <mani@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 Alexandre Rapaille <alexandre@rapaille.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797928184; l=2672;
 i=alexandre@rapaille.org; s=20261217; h=from:subject:message-id;
 bh=lSSZ4TbgASq9tGV4s0BozZ1/Vn6Ds3W4v8opVKgVJeY=;
 b=GfO17qRXWPvaYAA7I6w6tG+kILdwQdFj9RxncAcwW6U63rONEkvbnMMlW30cCzAPoK2xpTeMG
 aeEzOcjVJk1DwTVfA6j5owQFmu9WgQkhzqc9hPaCChzh86hT4zjvNU5
X-Developer-Key: i=alexandre@rapaille.org; a=ed25519;
 pk=SaLC/j5p+yNXMkrUy/JE8hQ/gRhbC7dbu+v3DWxafn8=
X-Endpoint-Received: by B4 Relay for alexandre@rapaille.org/20261217 with auth_id=1906
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On OSM, qcom_lmh_get_throttle_freq() returns the LMh limit. Without
throttling that is above the highest OPP: QCM2290 always reports
2995200 kHz, with a maximum of 2016000.

Report the lower of the limit and the requested frequency. This reads
freq_table, so set data->policy, used by the CPU clock, after it.

Fixes: c72cf0cb1d77 ("cpufreq: qcom-hw: Fix the frequency returned by cpufreq_driver->get()")
Signed-off-by: Alexandre Rapaille <alexandre@rapaille.org>
---
Tested on Arduino UNO Q (QCM2290): the reported frequency matches all 9
OPPs. With lowered LMh thresholds and all CPUs busy it still drops, to
1574400. EPSS is unchanged and untested.

SDM712 reads the same 2995200:
https://lore.kernel.org/r/20261213223553.616046-1-gabin278@gmail.com
---
 drivers/cpufreq/qcom-cpufreq-hw.c | 17 +++++++++++++----
 1 file changed, 13 insertions(+), 4 deletions(-)

diff --git a/drivers/cpufreq/qcom-cpufreq-hw.c b/drivers/cpufreq/qcom-cpufreq-hw.c
index 2f731ec31774..d2aead3e1a40 100644
--- a/drivers/cpufreq/qcom-cpufreq-hw.c
+++ b/drivers/cpufreq/qcom-cpufreq-hw.c
@@ -166,16 +166,23 @@ static unsigned int qcom_cpufreq_get_freq(struct cpufreq_policy *policy)
 static unsigned int __qcom_cpufreq_hw_get(struct cpufreq_policy *policy)
 {
 	struct qcom_cpufreq_data *data;
+	unsigned int freq;
 
 	if (!policy)
 		return 0;
 
 	data = policy->driver_data;
 
-	if (data->throttle_irq >= 0)
-		return qcom_lmh_get_throttle_freq(data) / HZ_PER_KHZ;
+	if (data->throttle_irq < 0)
+		return qcom_cpufreq_get_freq(policy);
+
+	freq = qcom_lmh_get_throttle_freq(data) / HZ_PER_KHZ;
+
+	/* The OSM vote is a limit, above the highest OPP when not throttled */
+	if (qcom_cpufreq.soc_data->reg_current_vote)
+		freq = min(freq, qcom_cpufreq_get_freq(policy));
 
-	return qcom_cpufreq_get_freq(policy);
+	return freq;
 }
 
 static unsigned int qcom_cpufreq_hw_get(unsigned int cpu)
@@ -572,7 +579,6 @@ static int qcom_cpufreq_hw_cpu_init(struct cpufreq_policy *policy)
 
 	policy->driver_data = data;
 	policy->dvfs_possible_from_any_cpu = true;
-	data->policy = policy;
 
 	ret = qcom_cpufreq_hw_read_lut(cpu_dev, policy);
 	if (ret) {
@@ -580,6 +586,9 @@ static int qcom_cpufreq_hw_cpu_init(struct cpufreq_policy *policy)
 		return ret;
 	}
 
+	/* The CPU clock reads freq_table through this */
+	data->policy = policy;
+
 	ret = dev_pm_opp_get_opp_count(cpu_dev);
 	if (ret <= 0) {
 		dev_err(cpu_dev, "Failed to add OPPs\n");

---
base-commit: 25e3826fd0e2526f64bf8b664a2da5ea970c2ef0
change-id: 20261222-cpufreq-lmh-limit-d15093a22f8d

Best regards,
--  
Alexandre Rapaille <alexandre@rapaille.org>

