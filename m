From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:18 +0200
Subject: [PATCH v16 52/70] cpufreq: qcom-nvmem: attach the MSM8996 CPUs to
 their CPR domain
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-52-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3167;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=rFAWTRBZ/q9tiIg/Mc4cgjMoJg3eTZ4rfRQPAqWJvbY=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb2/JJQvcc4ISNpFOx6KTa/YEXq9X8LUYR8w8
 ymqauetDgCJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9vwAKCRCLPIo+Aiko
 1Ye4CACYutO1h0oZ4JZFGsV6KrlAmtaScjpCFQwgGw+qj9zL59X3i6Zw1T30ekMrpyay1QUdh92
 TcAW/0NGvYf+IK1WXuRAASKRiCLUKyX1PynNe+FR7dKPVsE1nqOqypewBGfXuoXmmTP0YMuVQ+x
 Tq0kWJUMpK7DxoKmH7cGUZyX1EHJwVEEpleBuqzqx4Q/Z/17IG8M2qnswp60sy0iO6QFtRiEHVW
 pFtP+leq6DvXe+wV3i73b/x+4+r9bLuKGh1bjjvDH7+tRB8Y4ooF2VH3wmRUKzBXUHz7Fq1zw/g
 Sv8WX6Lb1qFJBbALtO75yFD5a/KF1Zfa50J10yarPU2PSlDJ
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MSM8996 CPUs have to vote the CPR level of their frequency, but the
driver never attaches them to their CPR domain, so the levels required
by their OPPs are not voted.

Attach the "cpr" power domain on MSM8996 and APQ8096, as on QCS404.
Existing device trees don't describe it, and attaching it by name would
fail there and take cpufreq down with it, so skip the attach when the
CPU nodes don't name their power domains.

With the CPU operating points requiring the CPR levels, setting up the
OPP table defers until the CPR driver has probed; don't log that as an
error.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/cpufreq/qcom-cpufreq-nvmem.c | 20 +++++++++++++++-----
 1 file changed, 15 insertions(+), 5 deletions(-)

diff --git a/drivers/cpufreq/qcom-cpufreq-nvmem.c b/drivers/cpufreq/qcom-cpufreq-nvmem.c
index 3f933a434526..809fb2565017 100644
--- a/drivers/cpufreq/qcom-cpufreq-nvmem.c
+++ b/drivers/cpufreq/qcom-cpufreq-nvmem.c
@@ -55,6 +55,7 @@ struct qcom_cpufreq_match_data {
 			   struct qcom_cpufreq_drv *drv);
 	const char **pd_names;
 	unsigned int num_pd_names;
+	bool pd_optional;
 };
 
 struct qcom_cpufreq_drv_cpu {
@@ -446,6 +447,13 @@ static const struct qcom_cpufreq_match_data match_data_kryo = {
 	.get_version = qcom_cpufreq_kryo_name_version,
 };
 
+static const struct qcom_cpufreq_match_data match_data_msm8996 = {
+	.get_version = qcom_cpufreq_kryo_name_version,
+	.pd_names = (const char *[]) { "cpr" },
+	.num_pd_names = 1,
+	.pd_optional = true,
+};
+
 static const struct qcom_cpufreq_match_data match_data_krait = {
 	.get_version = qcom_cpufreq_krait_name_version,
 };
@@ -556,13 +564,15 @@ static int qcom_cpufreq_probe(struct platform_device *pdev)
 		if (config.supported_hw) {
 			drv->cpus[cpu].opp_token = dev_pm_opp_set_config(cpu_dev, &config);
 			if (drv->cpus[cpu].opp_token < 0) {
-				ret = drv->cpus[cpu].opp_token;
-				dev_err(cpu_dev, "Failed to set OPP config\n");
+				ret = dev_err_probe(cpu_dev, drv->cpus[cpu].opp_token,
+						    "Failed to set OPP config\n");
 				goto free_opp;
 			}
 		}
 
-		if (drv->data->pd_names) {
+		if (drv->data->pd_names &&
+		    (!drv->data->pd_optional ||
+		     of_property_present(cpu_dev->of_node, "power-domain-names"))) {
 			struct dev_pm_domain_attach_data attach_data = {
 				.pd_names = drv->data->pd_names,
 				.num_pd_names = drv->data->num_pd_names,
@@ -631,9 +641,9 @@ static struct platform_driver qcom_cpufreq_driver = {
 };
 
 static const struct of_device_id qcom_cpufreq_match_list[] __initconst __maybe_unused = {
-	{ .compatible = "qcom,apq8096", .data = &match_data_kryo },
+	{ .compatible = "qcom,apq8096", .data = &match_data_msm8996 },
 	{ .compatible = "qcom,msm8909", .data = &match_data_msm8909 },
-	{ .compatible = "qcom,msm8996", .data = &match_data_kryo },
+	{ .compatible = "qcom,msm8996", .data = &match_data_msm8996 },
 	{ .compatible = "qcom,qcs404", .data = &match_data_qcs404 },
 	{ .compatible = "qcom,ipq5210", .data = &match_data_kryo },
 	{ .compatible = "qcom,ipq5332", .data = &match_data_kryo },

-- 
2.47.3

