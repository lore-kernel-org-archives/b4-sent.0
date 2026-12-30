From: Sirius Crimson <crimson1984@foxmail.com>
Date: Wed, 30 Dec 2026 20:27:23 +0800
Subject: [PATCH] drm/msm/dsi: balance the PHY interface clock across
 runtime PM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-drm-msm-dsi-phy-pm-v1-1-ae44dbc7e50b@foxmail.com>
X-B4-Tracking: v=1; b=H4sIAKv4NGsC/x3MMQqAMAxA0atIZgNtRRGvIg6xjZqhWhoQRby7x
 fEN/z+gnIUVhuqBzKeoHHuBrSvwG+0ro4RicMZ11jUGQ44YNWJQwbTdmCLafvHkybQ0E5QwZV7
 k+qfj9L4faxn1qWQAAAA=
X-Change-ID: 20261230-drm-msm-dsi-phy-pm-18fcaca05aba
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Sirius Crimson <crimson1984@foxmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798633650; l=4375;
 i=crimson1984@foxmail.com; s=20261230; h=from:subject:message-id;
 bh=8jIsMShG4TQTm5CGchmgFWSxNYw7NXGD+9MIjqgsW3Q=;
 b=IWn0qIEz4JyXjQRc8BZPYJ9azMYqfwAx40nkHyvBAdhCqOm7kNkh42RB4KZ/CnCMAfqEyuajq
 KdcZKGuu2tYCP/Yg7j9c0atOfuVgrLx2pDqYIHx9FRGpcovzLtYod6E
X-Developer-Key: i=crimson1984@foxmail.com; a=ed25519;
 pk=Vh5nVWrfRy/LcI5rN1cHSVP6EOgYk0snlrCyp5JKRIo=
X-Endpoint-Received: by B4 Relay for crimson1984@foxmail.com/20261230 with auth_id=2052
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DSI PHY driver relies on pm_clk_suspend()/pm_clk_resume() to manage
its "iface" clock. However, pm_clk gates the clock only with
clk_disable() without unpreparing it, which keeps the display clock
controller's MMCX power domain pinned even after the DSI PHY is runtime
suspended. On Qualcomm SM8650 (tested on Xiaomi MIX Flip), this
prevents MMCX from powering down when the displays are off.

Manage the "iface" clock explicitly through devm_clk_get() and
RUNTIME_PM_OPS() callbacks (wired via pm_ptr()) calling
clk_prepare_enable() and clk_disable_unprepare(). Also hold a runtime
PM reference around phy->cfg->ops.pll_init(phy) during probe so reading
bootloader PLL state runs with the interface clock prepared and
enabled.

Tested on Xiaomi MIX Flip (SM8650, dual DSC DSI panels).

Codex was used to assist with drafting the patch and commit message
based on SM8650 Xiaomi MIX Flip testing; the changes were reviewed and
verified by the author.

Signed-off-by: Sirius Crimson <crimson1984@foxmail.com>
---
 drivers/gpu/drm/msm/dsi/phy/dsi_phy.c | 42 ++++++++++++++++++++++++++---------
 drivers/gpu/drm/msm/dsi/phy/dsi_phy.h |  1 +
 2 files changed, 32 insertions(+), 11 deletions(-)

diff --git a/drivers/gpu/drm/msm/dsi/phy/dsi_phy.c b/drivers/gpu/drm/msm/dsi/phy/dsi_phy.c
index 1fb3899b88bf2638ff4075fffa867a3d33a0fac1..3c961a98d546b13a402f76f2f8ca436c1fc7b0ca 100644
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
 
@@ -681,22 +681,25 @@ static int dsi_phy_driver_probe(struct platform_device *pdev)
 	if (ret)
 		return ret;
 
+	phy->iface_clk = devm_clk_get(dev, "iface");
+	if (IS_ERR(phy->iface_clk))
+		return dev_err_probe(dev, PTR_ERR(phy->iface_clk),
+				     "Unable to get iface clk\n");
+
 	platform_set_drvdata(pdev, phy);
 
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
+		/* PLL initialization also reads the bootloader's PLL state. */
+		ret = pm_runtime_resume_and_get(dev);
+		if (ret < 0)
+			return ret;
+
 		ret = phy->cfg->ops.pll_init(phy);
+		pm_runtime_put_sync(dev);
 		if (ret)
 			return dev_err_probe(dev, ret,
 					     "PLL init failed; need separate clk driver\n");
@@ -711,8 +714,25 @@ static int dsi_phy_driver_probe(struct platform_device *pdev)
 	return 0;
 }
 
+static int dsi_phy_runtime_suspend(struct device *dev)
+{
+	struct msm_dsi_phy *phy = dev_get_drvdata(dev);
+
+	clk_disable_unprepare(phy->iface_clk);
+
+	return 0;
+}
+
+static int dsi_phy_runtime_resume(struct device *dev)
+{
+	struct msm_dsi_phy *phy = dev_get_drvdata(dev);
+
+	/* Preparing iface pins the display clock controller's power domain. */
+	return clk_prepare_enable(phy->iface_clk);
+}
+
 static const struct dev_pm_ops dsi_phy_pm_ops = {
-	SET_RUNTIME_PM_OPS(pm_clk_suspend, pm_clk_resume, NULL)
+	RUNTIME_PM_OPS(dsi_phy_runtime_suspend, dsi_phy_runtime_resume, NULL)
 };
 
 static struct platform_driver dsi_phy_platform_driver = {
@@ -720,7 +740,7 @@ static struct platform_driver dsi_phy_platform_driver = {
 	.driver     = {
 		.name   = "msm_dsi_phy",
 		.of_match_table = dsi_phy_dt_match,
-		.pm = &dsi_phy_pm_ops,
+		.pm = pm_ptr(&dsi_phy_pm_ops),
 	},
 };
 
diff --git a/drivers/gpu/drm/msm/dsi/phy/dsi_phy.h b/drivers/gpu/drm/msm/dsi/phy/dsi_phy.h
index f5d3e806f8fd5146601e2a46fd38992c0ff1e21b..bbe66a0ce975efbb4cd0795c8df0964d007290c1 100644
--- a/drivers/gpu/drm/msm/dsi/phy/dsi_phy.h
+++ b/drivers/gpu/drm/msm/dsi/phy/dsi_phy.h
@@ -117,6 +117,7 @@ struct msm_dsi_phy {
 	bool regulator_ldo_mode;
 	bool cphy_mode;
 
+	struct clk *iface_clk;
 	struct clk_hw *vco_hw;
 	bool pll_on;
 

---
base-commit: cdc466fd769b9f29887f5921d2db5b7205120973
change-id: 20261230-drm-msm-dsi-phy-pm-18fcaca05aba

Best regards,
-- 
Sirius Crimson <crimson1984@foxmail.com>

