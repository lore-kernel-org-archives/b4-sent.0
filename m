From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 13 Dec 2026 23:44:41 +0100
Subject: [PATCH] drm/msm/dsi/phy: Unprepare iface clock across system
 suspend
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-drm-msm-dsi-phy-s2idle-iface-clk-v1-1-b5069d3abf52@gmail.com>
X-B4-Tracking: v=1; b=H4sIANgfH2sC/yXNUQrCMBCE4auUfXbBpFCqVxEfYnZiV5tasipK6
 d2N+vjB8M9ChqIw2jcLFTzV9DZVuE1DcQjTGaxSTX7rO+ddy1IyZ8sspjwPbzavMtZVChEcxyv
 3Ke0AkS70LdXMXJD09bs4HP+2x+mCeP92aV0/tIFpKoQAAAA=
X-Change-ID: 20261213-drm-msm-dsi-phy-s2idle-iface-clk-8ff9eedd6a83
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, linux-arm-msm@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, freedreno@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797201880; l=6227;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=pS3L1m0h3Mk3eV8DHYmP0YtsKOK7iHUx7OcfeCotE4o=;
 b=g7s792iMhwhoL3XJ3cxsYGqKnP09t5XGTZytjQNrj9eg6YXeuRt0+QeFf7JFoCxjqxC31Cw8y
 clyO6TeP8i+AxeIsR3AUMWqa8SE20abNYD3wF50BkmMrP6T+QBynfPm
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 0b3ccb76b95b ("drm/msm/dsi: Fix 14nm DSI PHY PLL Lock issue") moved
the DSI PHY "iface" clock to pm_clk so CCF runtime PM toggles it before
PLL clock operations without acquiring prepare_lock.

Because pm_clk_add() prepares the clock at probe and pm_clk_suspend() only
calls clk_disable(), the iface clock stays prepared across system suspend.
On Qualcomm RPMh platforms (such as SM8750), disp_cc_mdss_ahb_clk descends
from bi_tcxo, so keeping it prepared pins RPMh xo.lvl at 3 throughout
s2idle and blocks XO shutdown and deep sleep states.

Manage the iface clock directly instead of using pm_clk:
- Prepare iface_clk once at probe (with a devm cleanup action) and keep
  runtime PM callbacks spinlock-only (clk_enable()/clk_disable()) so CCF
  provider runtime PM cannot deadlock on prepare_lock.
- In LATE_SYSTEM_SLEEP_PM_OPS, call pm_runtime_force_suspend() and
  unprepare iface_clk on suspend, and re-prepare it before
  pm_runtime_force_resume() on resume.

Tested on OnePlus Pad 3 (SM8750): bi_tcxo drops to zero prepared consumers
(xo.lvl=0) during s2idle across repeated suspend/resume cycles.

Fixes: 0b3ccb76b95b ("drm/msm/dsi: Fix 14nm DSI PHY PLL Lock issue")
Cc: stable@vger.kernel.org
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Tooling note: AI assistance was used during root-cause audit and patch
drafting; all changes, cross-config build checks, and runtime s2idle
verification on OnePlus Pad 3 (SM8750) were reviewed and verified by me.
---
 drivers/gpu/drm/msm/dsi/phy/dsi_phy.c | 94 +++++++++++++++++++++++++++++++----
 drivers/gpu/drm/msm/dsi/phy/dsi_phy.h |  2 +
 2 files changed, 85 insertions(+), 11 deletions(-)

diff --git a/drivers/gpu/drm/msm/dsi/phy/dsi_phy.c b/drivers/gpu/drm/msm/dsi/phy/dsi_phy.c
index a14e71d8c..ef3ecaf99 100644
--- a/drivers/gpu/drm/msm/dsi/phy/dsi_phy.c
+++ b/drivers/gpu/drm/msm/dsi/phy/dsi_phy.c
@@ -3,9 +3,9 @@
  * Copyright (c) 2015, The Linux Foundation. All rights reserved.
  */
 
+#include <linux/clk.h>
 #include <linux/clk-provider.h>
 #include <linux/platform_device.h>
-#include <linux/pm_clock.h>
 #include <linux/pm_runtime.h>
 #include <dt-bindings/phy/phy.h>
 
@@ -610,6 +610,16 @@ static int dsi_phy_get_id(struct msm_dsi_phy *phy)
 	return -EINVAL;
 }
 
+static void dsi_phy_unprepare_iface_clk(void *data)
+{
+	struct msm_dsi_phy *phy = data;
+
+	if (phy->iface_prepared) {
+		clk_unprepare(phy->iface_clk);
+		phy->iface_prepared = false;
+	}
+}
+
 static int dsi_phy_driver_probe(struct platform_device *pdev)
 {
 	struct msm_dsi_phy *phy;
@@ -682,18 +692,25 @@ static int dsi_phy_driver_probe(struct platform_device *pdev)
 
 	platform_set_drvdata(pdev, phy);
 
+	phy->iface_clk = devm_clk_get(dev, "iface");
+	if (IS_ERR(phy->iface_clk))
+		return dev_err_probe(dev, PTR_ERR(phy->iface_clk),
+				     "Unable to get iface clk\n");
+
+	ret = clk_prepare(phy->iface_clk);
+	if (ret)
+		return dev_err_probe(dev, ret,
+				     "Unable to prepare iface clk\n");
+
+	phy->iface_prepared = true;
+	ret = devm_add_action_or_reset(dev, dsi_phy_unprepare_iface_clk, phy);
+	if (ret)
+		return ret;
+
 	ret = devm_pm_runtime_enable(dev);
 	if (ret)
 		return ret;
 
-	ret = devm_pm_clk_create(dev);
-	if (ret)
-		return ret;
-
-	ret = pm_clk_add(dev, "iface");
-	if (ret < 0)
-		return dev_err_probe(dev, ret, "Unable to get iface clk\n");
-
 	if (phy->cfg->ops.pll_init) {
 		ret = phy->cfg->ops.pll_init(phy);
 		if (ret)
@@ -710,8 +727,63 @@ static int dsi_phy_driver_probe(struct platform_device *pdev)
 	return 0;
 }
 
+/*
+ * DSI PHY is a clock provider whose PLL clocks trigger runtime PM on this
+ * device under CCF's prepare_lock. Keep runtime PM callbacks spinlock-only
+ * and drop the prepare count only across late system suspend so parent RPMh
+ * clocks such as BI_TCXO can enter low-power states during s2idle.
+ */
+static int dsi_phy_runtime_suspend(struct device *dev)
+{
+	struct msm_dsi_phy *phy = dev_get_drvdata(dev);
+
+	clk_disable(phy->iface_clk);
+
+	return 0;
+}
+
+static int dsi_phy_runtime_resume(struct device *dev)
+{
+	struct msm_dsi_phy *phy = dev_get_drvdata(dev);
+
+	return clk_enable(phy->iface_clk);
+}
+
+static int dsi_phy_suspend(struct device *dev)
+{
+	struct msm_dsi_phy *phy = dev_get_drvdata(dev);
+	int ret;
+
+	ret = pm_runtime_force_suspend(dev);
+	if (ret)
+		return ret;
+
+	if (phy->iface_prepared) {
+		clk_unprepare(phy->iface_clk);
+		phy->iface_prepared = false;
+	}
+
+	return 0;
+}
+
+static int dsi_phy_resume(struct device *dev)
+{
+	struct msm_dsi_phy *phy = dev_get_drvdata(dev);
+	int ret;
+
+	if (!phy->iface_prepared) {
+		ret = clk_prepare(phy->iface_clk);
+		if (ret)
+			return ret;
+		phy->iface_prepared = true;
+	}
+
+	return pm_runtime_force_resume(dev);
+}
+
 static const struct dev_pm_ops dsi_phy_pm_ops = {
-	SET_RUNTIME_PM_OPS(pm_clk_suspend, pm_clk_resume, NULL)
+	RUNTIME_PM_OPS(dsi_phy_runtime_suspend, dsi_phy_runtime_resume, NULL)
+	LATE_SYSTEM_SLEEP_PM_OPS(dsi_phy_suspend, dsi_phy_resume)
 };
 
 static struct platform_driver dsi_phy_platform_driver = {
@@ -719,7 +791,7 @@ static struct platform_driver dsi_phy_platform_driver = {
 	.driver     = {
 		.name   = "msm_dsi_phy",
 		.of_match_table = dsi_phy_dt_match,
-		.pm = &dsi_phy_pm_ops,
+		.pm = pm_ptr(&dsi_phy_pm_ops),
 	},
 };
 
diff --git a/drivers/gpu/drm/msm/dsi/phy/dsi_phy.h b/drivers/gpu/drm/msm/dsi/phy/dsi_phy.h
index f5d3e806f..376f0e9e6 100644
--- a/drivers/gpu/drm/msm/dsi/phy/dsi_phy.h
+++ b/drivers/gpu/drm/msm/dsi/phy/dsi_phy.h
@@ -96,6 +96,7 @@ struct msm_dsi_dphy_timing {
 
 struct msm_dsi_phy {
 	struct platform_device *pdev;
+	struct clk *iface_clk;
 	void __iomem *base;
 	void __iomem *pll_base;
 	void __iomem *reg_base;
@@ -123,6 +124,7 @@ struct msm_dsi_phy {
 	struct clk_hw_onecell_data *provided_clocks;
 
 	bool state_saved;
+	bool iface_prepared;
 };
 
 /*

---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261213-drm-msm-dsi-phy-s2idle-iface-clk-8ff9eedd6a83

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

