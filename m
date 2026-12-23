From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Wed, 23 Dec 2026 02:18:55 +0200
Subject: [PATCH 01/14] cpufreq: qcom-cpufreq-hw: clear hw pressure when
 throttling ends
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-qcom-cpufreq-hw-fixes-v1-1-5ac11efbcc23@oss.qualcomm.com>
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
 Vivek Aknurwar <vivek.aknurwar@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2145;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=RMEuYoud/aFgz0FlbsjsL265Cx9miC1XqzF4Tgb+kQ4=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrKxNxwXfklsnl0hcAOz+thPJ2ZWPmSpUyyejJ4
 EBkGASOhViJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCaysTcQAKCRCLPIo+Aiko
 1RTICACJSNuhySxtefKhvgk4uQq2iV0EPNxss55GZfx171RoWbX/4iHwjcXVfjxbe3BdMbzE9w6
 H447y8HVok2lFIqthpRx7/tENVu5drdB4SFDGdh87CiVcME2onfmPhTn530b0fGn/PsObjtKMm6
 FbocW9sKb+cKI2AE80UjvuC/JkLLj89Cdr4oR0R2gcCnN8bJQ/4T1DFv8xmyb9ljbzh1++boLh3
 In+hWo6AUU3OxG+3hmVdbIFFxuxIBuOWxg56XZgwVuPpVTwP9zu/Ur13RUBsLtkr2KVNOou6a3B
 Jm3LuFC4INDODThTDuQbHpx4iWUxFXlOEGBL0fWI9oQdjMLB
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Vivek Aknurwar <vivek.aknurwar@oss.qualcomm.com>

The LMh polling loop updates the HW pressure with the throttled frequency
before deciding whether throttling is over. On the last iteration the
throttled frequency is only known to be at least the requested one, which
may still be below the maximum, so the loop exits leaving stale, non-zero
pressure behind until the next throttling event.

Report the maximum frequency once polling stops, clearing the pressure,
and update it after that decision.

Fixes: 275157b367f4 ("cpufreq: qcom-cpufreq-hw: Add dcvs interrupt support")
Signed-off-by: Vivek Aknurwar <vivek.aknurwar@oss.qualcomm.com>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/cpufreq/qcom-cpufreq-hw.c | 12 +++++++-----
 1 file changed, 7 insertions(+), 5 deletions(-)

diff --git a/drivers/cpufreq/qcom-cpufreq-hw.c b/drivers/cpufreq/qcom-cpufreq-hw.c
index 2f731ec31774..8c9e5017278d 100644
--- a/drivers/cpufreq/qcom-cpufreq-hw.c
+++ b/drivers/cpufreq/qcom-cpufreq-hw.c
@@ -353,9 +353,6 @@ static void qcom_lmh_dcvs_notify(struct qcom_cpufreq_data *data)
 
 	throttled_freq = freq_hz / HZ_PER_KHZ;
 
-	/* Update HW pressure (the boost frequencies are accepted) */
-	arch_update_hw_pressure(policy->related_cpus, throttled_freq);
-
 	/*
 	 * In the unlikely case policy is unregistered do not enable
 	 * polling or h/w interrupt
@@ -368,11 +365,16 @@ static void qcom_lmh_dcvs_notify(struct qcom_cpufreq_data *data)
 	 * If h/w throttled frequency is higher than what cpufreq has requested
 	 * for, then stop polling and switch back to interrupt mechanism.
 	 */
-	if (throttled_freq >= qcom_cpufreq_get_freq(cpufreq_cpu_get_raw(cpu)))
+	if (throttled_freq >= qcom_cpufreq_get_freq(cpufreq_cpu_get_raw(cpu))) {
+		throttled_freq = policy->cpuinfo.max_freq;
 		enable_irq(data->throttle_irq);
-	else
+	} else {
 		mod_delayed_work(system_highpri_wq, &data->throttle_work,
 				 msecs_to_jiffies(10));
+	}
+
+	/* Update HW pressure (the boost frequencies are accepted) */
+	arch_update_hw_pressure(policy->related_cpus, throttled_freq);
 
 out:
 	mutex_unlock(&data->throttle_lock);

-- 
2.47.3

