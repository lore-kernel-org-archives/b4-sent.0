From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Wed, 23 Dec 2026 02:19:00 +0200
Subject: [PATCH 06/14] cpufreq: qcom-cpufreq-hw: skip LUT rows without an
 OPP quietly
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-qcom-cpufreq-hw-fixes-v1-6-5ac11efbcc23@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1897;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=q2dWl427hJvYVOvLbjcD8XXAMLj8ql7Ly+x9cyGdswU=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrKxNz6JzKY7/a5EbNDJfQAfJ05wtWzVb4R235L
 qW+s4dQHo+JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCaysTcwAKCRCLPIo+Aiko
 1X6lB/0X/fi93Pm7EaY0Kg5uwvcN7AXvarStNSXIhOA8QY7AY4Utfi7ZFVe5ifNyxxl6RrXe3Yz
 X7QXpPtE4I8+WU+tJhls5Kh9+iYI+S2pUx/xIGivF24/JM7Y9LPuJtJwldfM668JP7hpipdw6I4
 ehvsvElJcdZ4Sa4rjTxvDuoA37moamuPfc7N+tEEATh6dVlCCN7Pf1u3r+MlISdBSRsRXCcvucv
 1heCVR/ftAT7HoROr1EQgsY/Ijq9fu/MVtcmesdhlU7c1T54rbKI2QnXgz3OCo1FrBTqUnpOCcW
 mXAlDpLeE2w88aoAPf+43spTZcRrkF3hyhUKDbeAP3lR2ANV
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With interconnect scaling, the driver can only use the LUT rows that
have an OPP in the DT, and it warns about every other row. The LUT
depends on the speed bin of the part, so a DT OPP table can't match
every LUT, and leaving out an OPP is also the only way for the DT to
keep a row from being used.

Skip rows without an OPP with a debug message instead of a warning, and
keep warning about the other OPP update failures.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/cpufreq/qcom-cpufreq-hw.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/drivers/cpufreq/qcom-cpufreq-hw.c b/drivers/cpufreq/qcom-cpufreq-hw.c
index 9a4781afbbc7..ca13d9dce6c0 100644
--- a/drivers/cpufreq/qcom-cpufreq-hw.c
+++ b/drivers/cpufreq/qcom-cpufreq-hw.c
@@ -107,6 +107,8 @@ static int qcom_cpufreq_update_opp(struct device *cpu_dev,
 		return dev_pm_opp_add(cpu_dev, freq_hz, volt);
 
 	ret = dev_pm_opp_adjust_voltage(cpu_dev, freq_hz, volt, volt, volt);
+	if (ret == -ENODEV)
+		return ret;
 	if (ret) {
 		dev_err(cpu_dev, "Voltage update failed freq=%ld\n", freq_khz);
 		return ret;
@@ -274,12 +276,17 @@ static int qcom_cpufreq_hw_read_lut(struct device *cpu_dev,
 		}
 
 		if (freq != prev_freq && core_count != LUT_TURBO_IND) {
-			if (!qcom_cpufreq_update_opp(cpu_dev, freq, volt)) {
+			ret = qcom_cpufreq_update_opp(cpu_dev, freq, volt);
+			if (!ret) {
 				table[i].frequency = freq;
 				dev_dbg(cpu_dev, "index=%d freq=%d, core_count %d\n", i,
 				freq, core_count);
 			} else {
-				dev_warn(cpu_dev, "failed to update OPP for freq=%d\n", freq);
+				if (ret == -ENODEV)
+					dev_dbg(cpu_dev, "no OPP for freq=%d\n", freq);
+				else
+					dev_warn(cpu_dev, "failed to update OPP for freq=%d\n",
+						 freq);
 				table[i].frequency = CPUFREQ_ENTRY_INVALID;
 			}
 

-- 
2.47.3

