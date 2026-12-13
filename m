From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 13 Dec 2026 23:59:23 +0100
Subject: [PATCH] media: qcom: camss: Manage shared PM clocks with clk_bulk
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-camss-clk-bulk-pm-v1-1-97b87738f212@gmail.com>
X-B4-Tracking: v=1; b=H4sIAEojH2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nj3eTE3OJi3eScbN2kUiBRkKtrYGpmmGKUmpaSZpmqBNRXUJSallk
 BNjM6FsIvLk3KSk0uARmkVFsLAIgvHhx1AAAA
X-Change-ID: 20261213-camss-clk-bulk-pm-0561d2efdf9e
To: Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Konrad Dybcio <konradybcio@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, linux-media@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797202763; l=6073;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=2heCpj4/C1okxxeuWXtQeNVhXjKvUjzKFSLMsOllX+o=;
 b=i0XzrJPlqWnJZmiVspGnbH+fVazdfbtth97R506PkOnxwZ9H1pel1haFy0i5FpNalWNfh0fJf
 je8fl7grTbYAoC3vAS/y2vtSOGJxJGRqOlEtGHGlt7Ok0iA3gkTCdHx
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit e4a73365ec8c ("media: qcom: camss: Add PM clock support and
integrate with runtime PM") registered shared CAMSS clocks via pm_clk.
Because pm_clk_add() prepares branch clocks at probe time and
pm_clk_suspend() only calls clk_disable(), the shared camera AHB clocks
stay prepared while CAMSS is idle or suspended.

On Qualcomm RPMh platforms (such as Kaanapali and SM8750), keeping these
clocks prepared pins parent RPMh oscillator clocks (bi_tcxo) requested
across s2idle and blocks XO shutdown and deep sleep states.

Replace pm_clk with clk_bulk_prepare_enable() and
clk_bulk_disable_unprepare() in camss_runtime_resume() and
camss_runtime_suspend(), with a devm cleanup action and a
devm_clk_bulk_get_enable() fallback when CONFIG_PM is disabled. Also roll
back previously configured interconnect paths and disable the shared
clocks if icc_set_bw() fails in camss_runtime_resume().

Fixes: e4a73365ec8c ("media: qcom: camss: Add PM clock support and integrate with runtime PM")
Cc: stable@vger.kernel.org
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Tooling note: AI assistance was used during audit and patch drafting; all
changes, build checks, and runtime s2idle verification on OnePlus Pad 3
(SM8750) were reviewed and verified by me.
---
 drivers/media/platform/qcom/camss/camss.c | 69 ++++++++++++++++++-------------
 drivers/media/platform/qcom/camss/camss.h |  5 +++
 2 files changed, 45 insertions(+), 29 deletions(-)

diff --git a/drivers/media/platform/qcom/camss/camss.c b/drivers/media/platform/qcom/camss/camss.c
index 189f4bada..18c8fa66d 100644
--- a/drivers/media/platform/qcom/camss/camss.c
+++ b/drivers/media/platform/qcom/camss/camss.c
@@ -18,7 +18,6 @@
 #include <linux/of_graph.h>
 #include <linux/pm_runtime.h>
 #include <linux/pm_domain.h>
-#include <linux/pm_clock.h>
 #include <linux/slab.h>
 #include <linux/videodev2.h>
 
@@ -5970,38 +5969,51 @@ static void camss_genpd_cleanup(struct camss *camss)
 	dev_pm_domain_detach(camss->genpd, true);
 }
 
+static void camss_disable_pm_clks(void *data)
+{
+	struct camss *camss = data;
+
+	if (!camss->pm_clks_on)
+		return;
+
+	clk_bulk_disable_unprepare(camss->num_pm_clks, camss->pm_clks);
+	camss->pm_clks_on = false;
+}
+
 /*
- * camss_init_pm_clks - set up shared CAMSS clocks
- *
- * Clocks listed in res->pm_clks are shared across all CAMSS sub-devices
- * (e.g. top_ahb, axi).
+ * pm_clk_add() prepares branch clocks at probe time, which keeps parent RPMh
+ * oscillator clocks (such as bi_tcxo) requested even while CAMSS is idle.
+ * Manage the shared clocks with clk_bulk so prepare/unprepare tracks runtime PM.
  */
 static int camss_init_pm_clks(struct camss *camss)
 {
 	struct device *dev = camss->dev;
-	unsigned int i;
+	const char * const *names = camss->res->pm_clks;
+	unsigned int i, count = 0;
 	int ret;
 
-	if (!camss->res->pm_clks[0])
+	while (count < CAMSS_RES_MAX && names[count])
+		count++;
+	if (!count)
 		return 0;
 
-	if (IS_ENABLED(CONFIG_PM_CLK)) {
-		ret = devm_pm_clk_create(dev);
-		if (ret)
-			return ret;
-	}
+	camss->pm_clks = devm_kzalloc_objs(dev, *camss->pm_clks, count);
+	if (!camss->pm_clks)
+		return -ENOMEM;
 
-	for (i = 0; i < CAMSS_RES_MAX && camss->res->pm_clks[i]; i++) {
-		if (IS_ENABLED(CONFIG_PM_CLK))
-			ret = pm_clk_add(dev, camss->res->pm_clks[i]);
-		else
-			ret = PTR_ERR_OR_ZERO(devm_clk_get_enabled(dev, camss->res->pm_clks[i]));
-		if (ret)
-			return dev_err_probe(dev, ret, "failed to set up pm clock %s\n",
-					     camss->res->pm_clks[i]);
-	}
+	for (i = 0; i < count; i++)
+		camss->pm_clks[i].id = names[i];
 
-	return 0;
+	if (!IS_ENABLED(CONFIG_PM))
+		return devm_clk_bulk_get_enable(dev, count, camss->pm_clks);
+
+	ret = devm_clk_bulk_get(dev, count, camss->pm_clks);
+	if (ret)
+		return dev_err_probe(dev, ret, "failed to get shared clocks\n");
+
+	camss->num_pm_clks = count;
+
+	return devm_add_action_or_reset(dev, camss_disable_pm_clks, camss);
 }
 
 /*
@@ -6500,12 +6512,9 @@ static int __maybe_unused camss_runtime_suspend(struct device *dev)
 	}
 
 	cpu_latency_qos_remove_request(&camss->cpu_latency);
+	camss_disable_pm_clks(camss);
 
-#if IS_ENABLED(CONFIG_PM_CLK)
-	return pm_clk_suspend(dev);
-#else
 	return 0;
-#endif
 }
 
 static int __maybe_unused camss_runtime_resume(struct device *dev)
@@ -6515,11 +6524,10 @@ static int __maybe_unused camss_runtime_resume(struct device *dev)
 	int i;
 	int ret;
 
-#if IS_ENABLED(CONFIG_PM_CLK)
-	ret = pm_clk_resume(dev);
+	ret = clk_bulk_prepare_enable(camss->num_pm_clks, camss->pm_clks);
 	if (ret)
 		return ret;
-#endif
+	camss->pm_clks_on = camss->num_pm_clks != 0;
 
 	cpu_latency_qos_add_request(&camss->cpu_latency,
 				    CAMSS_CPU_LATENCY_US);
@@ -6529,7 +6537,10 @@ static int __maybe_unused camss_runtime_resume(struct device *dev)
 				 icc_res[i].icc_bw_tbl.avg,
 				 icc_res[i].icc_bw_tbl.peak);
 		if (ret) {
+			while (i > 0)
+				icc_set_bw(camss->icc_path[--i], 0, 0);
 			cpu_latency_qos_remove_request(&camss->cpu_latency);
+			camss_disable_pm_clks(camss);
 			return ret;
 		}
 	}
diff --git a/drivers/media/platform/qcom/camss/camss.h b/drivers/media/platform/qcom/camss/camss.h
index 734023839..a3a4ccff2 100644
--- a/drivers/media/platform/qcom/camss/camss.h
+++ b/drivers/media/platform/qcom/camss/camss.h
@@ -26,6 +26,8 @@
 #include "camss-vfe.h"
 #include "camss-format.h"
 
+struct clk_bulk_data;
+
 #define to_camss(ptr_module)	\
 	container_of(ptr_module, struct camss, ptr_module)
 
@@ -126,6 +128,9 @@ struct camss_resources {
 };
 
 struct camss {
+	struct clk_bulk_data *pm_clks;
+	unsigned int num_pm_clks;
+	bool pm_clks_on;
 	struct v4l2_device v4l2_dev;
 	struct v4l2_async_notifier notifier;
 	struct media_device media_dev;

---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261213-camss-clk-bulk-pm-0561d2efdf9e

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

