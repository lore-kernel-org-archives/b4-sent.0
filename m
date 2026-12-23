From: Devon Openheim <devopenm@proton.me>
Date: Wed, 23 Dec 2026 12:13:24 +0100
Subject: [PATCH v2 2/4] media: venus: pm_helpers: support OPP pmdomain on
 v1/v3 and guard v3 power control
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-b4-msm8937-venus-v2-2-f29e4eb6e7ec@proton.me>
References: <20261223-b4-msm8937-venus-v2-0-f29e4eb6e7ec@proton.me>
In-Reply-To: <20261223-b4-msm8937-venus-v2-0-f29e4eb6e7ec@proton.me>
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798024477; l=5072;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=hV71rMQCcCDRn1FzPXFvZIG8jjqrYGTXFyalllY7NF8=;
 b=IYLxGj6IuIL4CM90A0mVvjEAP8Gb1o5E/7hF9oJgLdc53dJsLBbXnbT+EMb0dAOQXVND3nPia
 vbCeNyaoOLPC+y29SvSlV9Xm9GcFfGRPxh4wB74mZGjyX4gujQ+I5vC
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On HFI v3 SoCs with a single vcodec core that declare their core clock
in vcodec_clks and use a separate cx power domain for OPP voltage
scaling (such as MSM8937):

- Wire up opp_pmdomain attachment (with PD_FLAG_DEV_LINK_ON |
  PD_FLAG_REQUIRED_OPP) and OPP table registration in core_get_v1() by
  extracting core_opp_table_get() from core_get_v4(), and drop the
  performance state vote on power-off in core_power_v1() so
  dev_pm_opp_set_rate() properly votes on the attached OPP power domain.
- Remove dynamically added OPPs on failure and register a devm cleanup
  action via devm_add_action_or_reset() calling
  dev_pm_opp_remove_all_dynamic() in core_opp_table_get(), so dynamic
  OPPs do not leak on probe error or device removal while
  core->opp_pmdomain remains managed by devm_pm_domain_attach_list().
- Guard vdec_power_v3() and venc_power_v3() to return 0 without pulsing
  WRAPPER_VDEC_VCODEC_POWER_CONTROL / WRAPPER_VENC_VCODEC_POWER_CONTROL
  when vcodec_clks_num is 0 or vcodec0_clks[0] / vcodec1_clks[0] is NULL.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/media/platform/qcom/venus/pm_helpers.c | 84 ++++++++++++++++++++------
 1 file changed, 66 insertions(+), 18 deletions(-)

diff --git a/drivers/media/platform/qcom/venus/pm_helpers.c b/drivers/media/platform/qcom/venus/pm_helpers.c
index e88e66be4..72667ee72 100644
--- a/drivers/media/platform/qcom/venus/pm_helpers.c
+++ b/drivers/media/platform/qcom/venus/pm_helpers.c
@@ -325,6 +325,42 @@ static int vcodec_domains_get_v1(struct venus_core *core)
 					  &core->pmdomains);
 }
 
+static void core_opp_remove_all_dynamic(void *data)
+{
+	dev_pm_opp_remove_all_dynamic(data);
+}
+
+static int core_opp_table_get(struct venus_core *core)
+{
+	const struct freq_tbl *freq_tbl = core->res->freq_tbl;
+	unsigned int num_rows = core->res->freq_tbl_size;
+	struct device *dev = core->dev;
+	unsigned int i;
+	int ret;
+
+	if (!core->res->opp_pmdomain)
+		return 0;
+
+	ret = devm_pm_opp_of_add_table(dev);
+	if (!ret)
+		return 0;
+
+	if (ret != -ENODEV) {
+		dev_err(dev, "invalid OPP table in device tree\n");
+		return ret;
+	}
+
+	for (i = 0; i < num_rows; i++) {
+		ret = dev_pm_opp_add(dev, freq_tbl[i].freq, 0);
+		if (ret) {
+			dev_pm_opp_remove_all_dynamic(dev);
+			return ret;
+		}
+	}
+
+	return devm_add_action_or_reset(dev, core_opp_remove_all_dynamic, dev);
+}
+
 static int core_get_v1(struct venus_core *core)
 {
 	const struct venus_resources *res = core->res;
@@ -343,6 +379,23 @@ static int core_get_v1(struct venus_core *core)
 	if (ret)
 		return ret;
 
+	if (res->opp_pmdomain) {
+		const struct dev_pm_domain_attach_data opp_pd_data = {
+			.pd_names = res->opp_pmdomain,
+			.num_pd_names = res->opp_pmdomain_num,
+			.pd_flags = PD_FLAG_DEV_LINK_ON | PD_FLAG_REQUIRED_OPP,
+		};
+
+		ret = devm_pm_domain_attach_list(dev, &opp_pd_data,
+						 &core->opp_pmdomain);
+		if (ret < 0)
+			return ret;
+
+		ret = core_opp_table_get(core);
+		if (ret)
+			return ret;
+	}
+
 	if (!res->vcodec_pmdomains)
 		return 0;
 
@@ -445,6 +498,10 @@ static int core_power_v1(struct venus_core *core, int on)
 			goto fail_vcodec_clks;
 
 	} else {
+		/* Drop the performance state vote */
+		if (core->opp_pmdomain)
+			dev_pm_opp_set_rate(core->dev, 0);
+
 		if (core->res->vcodec_pmdomains) {
 			vcodec_domains_set_hw(core, false);
 			vcodec_clks_disable(core, core->vcodec_clks);
@@ -500,6 +557,9 @@ static int vdec_power_v3(struct device *dev, int on)
 	struct venus_core *core = dev_get_drvdata(dev);
 	int ret = 0;
 
+	if (!core->res->vcodec_clks_num || !core->res->vcodec0_clks[0])
+		return 0;
+
 	vcodec_control_v3(core, VIDC_SESSION_TYPE_DEC, true);
 
 	if (on == POWER_ON)
@@ -525,6 +585,9 @@ static int venc_power_v3(struct device *dev, int on)
 	struct venus_core *core = dev_get_drvdata(dev);
 	int ret = 0;
 
+	if (!core->res->vcodec_clks_num || !core->res->vcodec1_clks[0])
+		return 0;
+
 	vcodec_control_v3(core, VIDC_SESSION_TYPE_ENC, true);
 
 	if (on == POWER_ON)
@@ -1096,10 +1159,7 @@ static int core_resets_get(struct venus_core *core)
 static int core_get_v4(struct venus_core *core)
 {
 	struct device *dev = core->dev;
-	const struct freq_tbl *freq_tbl = core->res->freq_tbl;
-	unsigned int num_rows = core->res->freq_tbl_size;
 	const struct venus_resources *res = core->res;
-	unsigned int i;
 	int ret;
 
 	ret = core_clks_get(core);
@@ -1134,21 +1194,9 @@ static int core_get_v4(struct venus_core *core)
 	if (ret)
 		return ret;
 
-	if (core->res->opp_pmdomain) {
-		ret = devm_pm_opp_of_add_table(dev);
-		if (ret) {
-			if (ret == -ENODEV) {
-				for (i = 0; i < num_rows; i++) {
-					ret = dev_pm_opp_add(dev, freq_tbl[i].freq, 0);
-					if (ret)
-						return ret;
-				}
-			} else {
-				dev_err(dev, "invalid OPP table in device tree\n");
-				return ret;
-			}
-		}
-	}
+	ret = core_opp_table_get(core);
+	if (ret)
+		return ret;
 
 	return 0;
 }

-- 
2.56.1

