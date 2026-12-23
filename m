From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Wed, 23 Dec 2026 02:18:59 +0200
Subject: [PATCH 05/14] cpufreq: qcom-cpufreq-hw: enable boost by default
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-qcom-cpufreq-hw-fixes-v1-5-5ac11efbcc23@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1430;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=5UQD4fjewiykahjGsvGhtxaraiIVZjNOwxCB6QZnJ8s=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7a2cHFOfd2f6k5DhvNemxy6z4Wf+zjHzOfhpOAIKeEI/
 ea0eVadjMYsDIxcDLJiiiw+BS1TYzYlh33YMbUeZhArE8gUBi5OAZjIjWns/2s3zU+8VKiyrFP0
 wLJPDJqReZdV25mn+ky5kZVnkrezX3v9Jq6TPV+f2AbG7ZpkpRvt9duS+fkkhg9BEzOyP9XfVZH
 4o8whm+Fl/yqIP0zuismWh1J956WuX8yYl8EVxu8wrUb1TvspPvWzLlYMMTsTO3+JiWmf7e+brq
 Rgd3TmbY26tOU5HB/2zuQ/E/CVa05grM4md3np266/jk7wnv5MoXWdnemGTebqd9q2VGvfktHKc
 H+RIS+283eK+5adIk8WRQUfyK5fva+fN25HyI1difEylh0y1TcnWjE9WLxtn/JFi9XcEvMm60bN
 7T6ddFq7YLKcdl7cf/dTr2JSfs5aFsR4b/updf7fC+TEAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Vivek Aknurwar <vivek.aknurwar@oss.qualcomm.com>

The boost frequencies listed in the LUT stay unused unless userspace
enables boost. On Qualcomm SDM845 this limits CPUs 4-7 to 2649.6 MHz
instead of 2803.2 MHz, and on SM8450 and SM8550 it limits CPU7 to 2841.6
and 2956.8 MHz instead of 2995.2 and 3187.2 MHz. The hardware itself
enforces the conditions of these frequencies and falls back to a normal
frequency when they don't hold.

Other cpufreq drivers for hardware that manages its boost frequencies
this way already start with boost enabled: cppc_cpufreq enables it
unconditionally, while acpi-cpufreq, amd-pstate and intel_pstate enable
it whenever the firmware leaves turbo enabled.

Enable boost by default.

Signed-off-by: Vivek Aknurwar <vivek.aknurwar@oss.qualcomm.com>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/cpufreq/qcom-cpufreq-hw.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/cpufreq/qcom-cpufreq-hw.c b/drivers/cpufreq/qcom-cpufreq-hw.c
index 03079d213cd0..9a4781afbbc7 100644
--- a/drivers/cpufreq/qcom-cpufreq-hw.c
+++ b/drivers/cpufreq/qcom-cpufreq-hw.c
@@ -658,6 +658,7 @@ static struct cpufreq_driver cpufreq_qcom_hw_driver = {
 	.name		= "qcom-cpufreq-hw",
 	.ready		= qcom_cpufreq_ready,
 	.set_boost	= cpufreq_boost_set_sw,
+	.boost_enabled	= true,
 };
 
 static unsigned long qcom_cpufreq_hw_recalc_rate(struct clk_hw *hw, unsigned long parent_rate)

-- 
2.47.3

