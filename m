From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Wed, 23 Dec 2026 02:19:01 +0200
Subject: [PATCH 07/14] cpufreq: qcom-cpufreq-hw: offer all reduced
 core-count rows as boost frequencies
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-qcom-cpufreq-hw-fixes-v1-7-5ac11efbcc23@oss.qualcomm.com>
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
 Jagadeesh Kona <jagadeesh.kona@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3999;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=J/lH43DipTyB+ZjRPaQjLjAPs+uZuaPNaYhAQ+RXI8s=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrKxN0NXQFtsstaKg8tV6sjSFxnVZTVbHOsZ4Ay
 1VGQ58wlMGJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCaysTdAAKCRCLPIo+Aiko
 1chlB/9YTgRzwNhHN7P+NMYELp3i8fI1NqbUq1X5lLTVjPiRtCnmWrQTqWUn6kKbVt0d2sbNkFF
 3gL7NYRuQGx2HRqtKNyPP+WYIdiyoubYvy1OFEGwCDOEHv4zZ+z8s/7F5E+X/Ha4xARgR2OYY9u
 mrGzC5wDYQqAPIndpCvQNhkPQ8ywdK/sax9xBKdTW6XZ9s1GRjNYPglp7ezFmNfd6MCuLO16LRF
 JKAtr+8o6ns1prAK7fhbt38WiQ516Mp2KpdmRIStHgPaImwQwkqkFUWkLKAHwSx9JhYAJepKz8V
 bQba+R5u57giu2mvZrNNvBjakM0iXmNYtWA1+lURC66MyY8w
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Jagadeesh Kona <jagadeesh.kona@oss.qualcomm.com>

The LUT marks conditionally granted rows with a core count lower than
that of the first row, but the driver only recognizes the turbo
indicator (core count 1) and offers only the last such row, as the
single boost frequency. The other rows are either offered as normal
frequencies, which the hardware doesn't always deliver, or dropped:

- on Qualcomm SM8550 the 2803.2 MHz row of CPUs 3-6 has core count 4
  against 5 for the other rows; the hardware runs it only while CPU7 is
  idle and falls back to 2707.2 MHz otherwise;
- on SM8450 the 2496.0 MHz row of CPUs 4-6 has core count 0 against 4;
- on SDM845 CPUs 4-7 have four turbo rows (2707.2, 2764.8, 2784.0 and
  2803.2 MHz), granted while a single core of the cluster is active,
  and only the last one is offered.

Mark every row with a core count lower than that of the first row as a
boost frequency, on OSM and EPSS platforms alike. With boost enabled by
default these rows stay in use, but they are disabled together with the
other boost frequencies, and a fallback from them is no longer reported
as HW pressure.

Signed-off-by: Jagadeesh Kona <jagadeesh.kona@oss.qualcomm.com>
Co-developed-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/cpufreq/qcom-cpufreq-hw.c | 32 ++++++++------------------------
 1 file changed, 8 insertions(+), 24 deletions(-)

diff --git a/drivers/cpufreq/qcom-cpufreq-hw.c b/drivers/cpufreq/qcom-cpufreq-hw.c
index ca13d9dce6c0..196e0fac364b 100644
--- a/drivers/cpufreq/qcom-cpufreq-hw.c
+++ b/drivers/cpufreq/qcom-cpufreq-hw.c
@@ -26,7 +26,6 @@
 #define LUT_CORE_COUNT			GENMASK(18, 16)
 #define LUT_VOLT			GENMASK(11, 0)
 #define CLK_HW_DIV			2
-#define LUT_TURBO_IND			1
 
 #define GT_IRQ_STATUS			BIT(2)
 
@@ -224,7 +223,7 @@ static int qcom_cpufreq_hw_read_lut(struct device *cpu_dev,
 				    struct cpufreq_policy *policy)
 {
 	u32 data, src, lval, i, core_count, prev_freq = 0, freq;
-	u32 volt;
+	u32 volt, max_cc = 0;
 	struct cpufreq_frequency_table	*table, *pos;
 	struct dev_pm_opp *opp;
 	unsigned long rate;
@@ -264,6 +263,9 @@ static int qcom_cpufreq_hw_read_lut(struct device *cpu_dev,
 		lval = FIELD_GET(LUT_L_VAL, data);
 		core_count = FIELD_GET(LUT_CORE_COUNT, data);
 
+		if (i == 0)
+			max_cc = core_count;
+
 		data = readl_relaxed(drv_data->base + soc_data->reg_volt_lut +
 				      i * soc_data->lut_row_size);
 		volt = FIELD_GET(LUT_VOLT, data) * 1000;
@@ -275,10 +277,12 @@ static int qcom_cpufreq_hw_read_lut(struct device *cpu_dev,
 			drv_data->alt_lval = lval;
 		}
 
-		if (freq != prev_freq && core_count != LUT_TURBO_IND) {
+		if (freq != prev_freq) {
 			ret = qcom_cpufreq_update_opp(cpu_dev, freq, volt);
 			if (!ret) {
 				table[i].frequency = freq;
+				if (core_count < max_cc)
+					table[i].flags = CPUFREQ_BOOST_FREQ;
 				dev_dbg(cpu_dev, "index=%d freq=%d, core_count %d\n", i,
 				freq, core_count);
 			} else {
@@ -289,34 +293,14 @@ static int qcom_cpufreq_hw_read_lut(struct device *cpu_dev,
 						 freq);
 				table[i].frequency = CPUFREQ_ENTRY_INVALID;
 			}
-
-		} else if (core_count == LUT_TURBO_IND) {
-			table[i].frequency = CPUFREQ_ENTRY_INVALID;
 		}
 
 		/*
 		 * Two of the same frequencies with the same core counts means
 		 * end of table
 		 */
-		if (i > 0 && prev_freq == freq) {
-			struct cpufreq_frequency_table *prev = &table[i - 1];
-
-			/*
-			 * Only treat the last frequency that might be a boost
-			 * as the boost frequency
-			 */
-			if (prev->frequency == CPUFREQ_ENTRY_INVALID) {
-				if (!qcom_cpufreq_update_opp(cpu_dev, prev_freq, volt)) {
-					prev->frequency = prev_freq;
-					prev->flags = CPUFREQ_BOOST_FREQ;
-				} else {
-					dev_warn(cpu_dev, "failed to update OPP for freq=%d\n",
-						 freq);
-				}
-			}
-
+		if (i > 0 && prev_freq == freq)
 			break;
-		}
 
 		prev_freq = freq;
 	}

-- 
2.47.3

