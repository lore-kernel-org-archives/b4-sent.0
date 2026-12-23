From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Wed, 23 Dec 2026 02:18:57 +0200
Subject: [PATCH 03/14] cpufreq: qcom-cpufreq-hw: report the GPLL0 row at
 its real frequency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-qcom-cpufreq-hw-fixes-v1-3-5ac11efbcc23@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1992;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=x/tzkbwuK7mzBLJcWBH/PIrb3N7/hOPKYsrLt0J4jyo=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrKxNy12884epwTZN5mJGxlSZb20nfOGwZtuYZ3
 HvpTznpOi+JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCaysTcgAKCRCLPIo+Aiko
 1c4xCACygCdIiMNCNal8NQXQkfFJUPgceKGavqQXVFhpKLSvDF0E3ClnTIn6OSwc7nmFbRrHIbk
 p+8hBOkgvTjhTzO/IfglDNyD53p2WWr0LISeBODAKO0zL/eI0sSb3PQWVCxcBNfxz31J+2dLtzD
 ziYrsybLl5aSR9f6PuD9Dk6mhthS8J76M6SBfGF5vGTMr4TETdg9SXBml7Nf63hHwiDdXuyutfP
 xQ8DFp9suep7Fez8yENv13jcHyWoR+SlNHEHmUiBjlP7fLP/dNK1Qo0fU8N/JyJLsp0cETaFTiA
 E3YeecY02IbP3Z9u+5tlksJX4nwTZGzNYbQSjwD/PWEKjrT1
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The lowest LUT row of some clusters is sourced from GPLL0 rather than
the cluster PLL; the driver lists it at the GPLL0 rate, 300 MHz. The
hardware reports the row's L value (15) in the domain state register,
which the driver converts to 288 MHz. With the cluster at 300 MHz,
cpuinfo_cur_freq reads 288000 on Qualcomm SM8250, SM8350 and SC7280, a
frequency missing from the table, and cpufreq considers itself out of
sync.

Remember the L value of the GPLL0 row while parsing the LUT and report
the GPLL0 rate when the hardware reports that L value.

Fixes: c72cf0cb1d77 ("cpufreq: qcom-hw: Fix the frequency returned by cpufreq_driver->get()")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/cpufreq/qcom-cpufreq-hw.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/cpufreq/qcom-cpufreq-hw.c b/drivers/cpufreq/qcom-cpufreq-hw.c
index a93277b89836..8c060c5e8f88 100644
--- a/drivers/cpufreq/qcom-cpufreq-hw.c
+++ b/drivers/cpufreq/qcom-cpufreq-hw.c
@@ -62,6 +62,7 @@ struct qcom_cpufreq_data {
 	struct clk_hw cpu_clk;
 
 	bool per_core_dcvs;
+	u8 alt_lval;
 };
 
 static struct {
@@ -141,6 +142,9 @@ static unsigned long qcom_cpufreq_get_domain_state_freq(struct qcom_cpufreq_data
 	lval = readl_relaxed(data->base + soc_data->reg_domain_state);
 	lval = (lval >> soc_data->domain_state_lval_shift) & LUT_L_VAL;
 
+	if (data->alt_lval && lval == data->alt_lval)
+		return cpu_hw_rate;
+
 	return lval * xo_rate;
 }
 
@@ -261,10 +265,12 @@ static int qcom_cpufreq_hw_read_lut(struct device *cpu_dev,
 				      i * soc_data->lut_row_size);
 		volt = FIELD_GET(LUT_VOLT, data) * 1000;
 
-		if (src)
+		if (src) {
 			freq = xo_rate * lval / 1000;
-		else
+		} else {
 			freq = cpu_hw_rate / 1000;
+			drv_data->alt_lval = lval;
+		}
 
 		if (freq != prev_freq && core_count != LUT_TURBO_IND) {
 			if (!qcom_cpufreq_update_opp(cpu_dev, freq, volt)) {

-- 
2.47.3

