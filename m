From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:50:05 +0000
Subject: [PATCH v5 3/5] phy: samsung-usb2: Support additional clocks and
 rate checks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-phy-samsung-usb2-exynos7420-hsic-v5-3-e116e4d745e1@gmail.com>
References: <20261226-phy-samsung-usb2-exynos7420-hsic-v5-0-e116e4d745e1@gmail.com>
In-Reply-To: <20261226-phy-samsung-usb2-exynos7420-hsic-v5-0-e116e4d745e1@gmail.com>
To: robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, 
 vkoul@kernel.org, peter.griffin@linaro.org, s.nawrocki@samsung.com
Cc: m.szyprowski@samsung.com, linux-arm-kernel@lists.infradead.org, 
 neil.armstrong@linaro.org, linux-kernel@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, devicetree@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-phy@lists.infradead.org, mani@kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285802; l=10987;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=nq3T9AreRttb2xqdjyIKGJYoEDxBpp4Vj/55RsSWDEo=;
 b=9hCwsQPr9i/IE2zkenucNU81jDYWs1e+e9FbmIv5cYzjKaSGe0ucFZ8CHAI5AtQSqonei4ZlQ
 RzKfTCxbvY8CEIvqNqDQKg6CTMgKGG4/q47J6edQdxB9tTCY1EeU8X1
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some PHYs need multiple bus gates and clock branches with a common
parent. Allow a SoC to request additional clocks in dependency order.
Before changing any clock, snapshot the current rate of every
rate-configured extra clock so sibling perturbations are tracked. Skip
clocks already at their target rate, verify ref_rate and all
configured extra rates after all changes complete, and refresh
rate_to_clk() whenever ref_rate is configured or the live reference
clock rate has changed.

Roll back modified rates in dependency order (parents before child
dividers) on any power_on() failure, and restore them when the last
powered instance powers off. Skip 0 Hz pre-change snapshots on restore
rather than passing 0 to clk_set_rate(), and verify the post-restore
rate via clk_get_rate(). Log rate mismatches and restoration failures,
keep rates_changed and the original snapshot if any clock fails to
restore, and restore ref_rate and ref_reg_val if power_on() fails after
rate setup. Document the new configuration fields and keep the
two-clock path for configurations without extra clocks.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 Documentation/driver-api/phy/samsung-usb2.rst |   9 ++
 drivers/phy/samsung/phy-samsung-usb2.c        | 193 +++++++++++++++++++++++++-
 drivers/phy/samsung/phy-samsung-usb2.h        |  12 ++
 3 files changed, 208 insertions(+), 6 deletions(-)

diff --git a/Documentation/driver-api/phy/samsung-usb2.rst b/Documentation/driver-api/phy/samsung-usb2.rst
index c48c8b9..533aa44 100644
--- a/Documentation/driver-api/phy/samsung-usb2.rst
+++ b/Documentation/driver-api/phy/samsung-usb2.rst
@@ -40,12 +40,21 @@ directory. Each SoC's configuration is stored in an instance of the
 struct samsung_usb2_phy_config::
 
   struct samsung_usb2_phy_config {
+	const struct samsung_usb2_phy_clk *extra_clks;
+	unsigned int num_extra_clks;
+	unsigned long ref_rate;
 	const struct samsung_usb2_common_phy *phys;
 	int (*rate_to_clk)(unsigned long, u32 *);
 	unsigned int num_phys;
 	bool has_mode_switch;
   };
 
+The optional extra_clks array (with num_extra_clks entries) lists
+additional clocks in dependency order; entries with rate == 0 are
+gate-only clocks whose rates are not managed by the driver. If ref_rate
+is non-zero, the driver verifies that the reference clock matches that
+rate on power-up before enabling clocks and invoking rate_to_clk().
+
 The num_phys is the number of phys handled by the driver. `*phys` is an
 array that contains the configuration for each phy. The has_mode_switch
 property is a boolean flag that determines whether the SoC has USB host
diff --git a/drivers/phy/samsung/phy-samsung-usb2.c b/drivers/phy/samsung/phy-samsung-usb2.c
index 1d2d364..f786d9b 100644
--- a/drivers/phy/samsung/phy-samsung-usb2.c
+++ b/drivers/phy/samsung/phy-samsung-usb2.c
@@ -15,10 +15,152 @@
 #include <linux/mutex.h>
 #include "phy-samsung-usb2.h"
 
+static int samsung_usb2_phy_check_clk_rates(struct samsung_usb2_phy_driver *drv)
+{
+	const struct samsung_usb2_phy_config *cfg = drv->cfg;
+	unsigned int i;
+
+	if (cfg->ref_rate) {
+		unsigned long actual = clk_get_rate(drv->ref_clk);
+
+		if (actual != cfg->ref_rate) {
+			dev_err(drv->dev, "Reference clock rate %lu Hz != expected %lu Hz\n",
+				actual, cfg->ref_rate);
+			return -EINVAL;
+		}
+	}
+
+	for (i = 0; i < cfg->num_extra_clks; i++) {
+		unsigned long rate = cfg->extra_clks[i].rate;
+		unsigned long actual;
+
+		if (!rate)
+			continue;
+
+		actual = clk_get_rate(drv->extra_clks[i].clk);
+		if (actual != rate) {
+			dev_err(drv->dev, "Clock %s rate %lu Hz != expected %lu Hz\n",
+				cfg->extra_clks[i].name, actual, rate);
+			return -EINVAL;
+		}
+	}
+
+	return 0;
+}
+
+/* Caller must hold drv->lock. Restore parents before child dividers. */
+static void samsung_usb2_phy_restore_clk_rates(struct samsung_usb2_phy_driver *drv)
+{
+	const struct samsung_usb2_phy_config *cfg = drv->cfg;
+	bool all_restored = true;
+	unsigned int i;
+
+	if (!drv->rates_changed)
+		return;
+
+	/*
+	 * .rate == 0 entries are gate-only clocks whose rates are not managed
+	 * by this driver. Skip 0 Hz pre-change snapshots rather than passing
+	 * 0 to clk_set_rate().
+	 */
+	for (i = 0; i < cfg->num_extra_clks; i++) {
+		unsigned long saved = drv->saved_rates[i];
+		unsigned long actual;
+		struct clk *clk;
+		int ret;
+
+		if (!cfg->extra_clks[i].rate || !saved)
+			continue;
+
+		clk = drv->extra_clks[i].clk;
+		if (clk_get_rate(clk) == saved)
+			continue;
+
+		ret = clk_set_rate(clk, saved);
+		actual = clk_get_rate(clk);
+		if (ret || actual != saved) {
+			dev_warn(drv->dev,
+				 "Failed to restore clock %s rate to %lu Hz (actual %lu Hz): %d\n",
+				 cfg->extra_clks[i].name, saved, actual, ret);
+			all_restored = false;
+		}
+	}
+
+	if (all_restored)
+		drv->rates_changed = false;
+}
+
+/* Caller must hold drv->lock. */
+static int samsung_usb2_phy_set_clk_rates(struct samsung_usb2_phy_driver *drv)
+{
+	const struct samsung_usb2_phy_config *cfg = drv->cfg;
+	unsigned long old_ref_rate = drv->ref_rate;
+	u32 old_ref_reg_val = drv->ref_reg_val;
+	unsigned int i;
+	int ret;
+
+	if (!cfg->num_extra_clks && !cfg->ref_rate)
+		return 0;
+
+	if (drv->power_count > 0)
+		return samsung_usb2_phy_check_clk_rates(drv);
+
+	/*
+	 * Snapshot every rate-configured extra clock before any change
+	 * perturbs siblings. Keep the original snapshot if an earlier
+	 * restore failed.
+	 */
+	if (!drv->rates_changed) {
+		for (i = 0; i < cfg->num_extra_clks; i++) {
+			if (cfg->extra_clks[i].rate)
+				drv->saved_rates[i] = clk_get_rate(drv->extra_clks[i].clk);
+		}
+	}
+	for (i = 0; i < cfg->num_extra_clks; i++) {
+		unsigned long rate = cfg->extra_clks[i].rate;
+		struct clk *clk = drv->extra_clks[i].clk;
+
+		if (!rate || clk_get_rate(clk) == rate)
+			continue;
+
+		drv->rates_changed = true;
+		ret = clk_set_rate(clk, rate);
+		if (ret)
+			goto err_restore;
+	}
+
+	/* Verify ref_clk and all branches sharing a parent after changes. */
+	ret = samsung_usb2_phy_check_clk_rates(drv);
+	if (ret)
+		goto err_restore;
+
+	if (cfg->rate_to_clk) {
+		unsigned long ref_rate = cfg->ref_rate ?: clk_get_rate(drv->ref_clk);
+
+		if (ref_rate != drv->ref_rate || cfg->ref_rate) {
+			ret = cfg->rate_to_clk(ref_rate, &drv->ref_reg_val);
+			if (ret) {
+				drv->ref_rate = old_ref_rate;
+				drv->ref_reg_val = old_ref_reg_val;
+				goto err_restore;
+			}
+			drv->ref_rate = ref_rate;
+		}
+	}
+
+	return 0;
+
+err_restore:
+	samsung_usb2_phy_restore_clk_rates(drv);
+	return ret;
+}
+
 static int samsung_usb2_phy_power_on(struct phy *phy)
 {
 	struct samsung_usb2_phy_instance *inst = phy_get_drvdata(phy);
 	struct samsung_usb2_phy_driver *drv = inst->drv;
+	unsigned long old_ref_rate;
+	u32 old_ref_reg_val;
 	int ret;
 
 	dev_dbg(drv->dev, "Request to power_on \"%s\" usb phy\n",
@@ -30,27 +172,45 @@ static int samsung_usb2_phy_power_on(struct phy *phy)
 			goto err_regulator;
 	}
 
+	mutex_lock(&drv->lock);
+	old_ref_rate = drv->ref_rate;
+	old_ref_reg_val = drv->ref_reg_val;
+	ret = samsung_usb2_phy_set_clk_rates(drv);
+	if (ret)
+		goto err_unlock;
 	ret = clk_prepare_enable(drv->clk);
 	if (ret)
 		goto err_main_clk;
 	ret = clk_prepare_enable(drv->ref_clk);
 	if (ret)
 		goto err_instance_clk;
+	ret = clk_bulk_prepare_enable(drv->cfg->num_extra_clks, drv->extra_clks);
+	if (ret)
+		goto err_extra_clks;
 	if (inst->cfg->power_on) {
-		mutex_lock(&drv->lock);
 		ret = inst->cfg->power_on(inst);
-		mutex_unlock(&drv->lock);
 		if (ret)
 			goto err_power_on;
 	}
+	drv->power_count++;
+	mutex_unlock(&drv->lock);
 
 	return 0;
 
 err_power_on:
+	clk_bulk_disable_unprepare(drv->cfg->num_extra_clks, drv->extra_clks);
+err_extra_clks:
 	clk_disable_unprepare(drv->ref_clk);
 err_instance_clk:
 	clk_disable_unprepare(drv->clk);
 err_main_clk:
+	if (!drv->power_count) {
+		drv->ref_rate = old_ref_rate;
+		drv->ref_reg_val = old_ref_reg_val;
+		samsung_usb2_phy_restore_clk_rates(drv);
+	}
+err_unlock:
+	mutex_unlock(&drv->lock);
 	if (drv->vbus)
 		regulator_disable(drv->vbus);
 err_regulator:
@@ -65,15 +225,20 @@ static int samsung_usb2_phy_power_off(struct phy *phy)
 
 	dev_dbg(drv->dev, "Request to power_off \"%s\" usb phy\n",
 		inst->cfg->label);
+	mutex_lock(&drv->lock);
 	if (inst->cfg->power_off) {
-		mutex_lock(&drv->lock);
 		ret = inst->cfg->power_off(inst);
-		mutex_unlock(&drv->lock);
-		if (ret)
+		if (ret) {
+			mutex_unlock(&drv->lock);
 			return ret;
+		}
 	}
+	clk_bulk_disable_unprepare(drv->cfg->num_extra_clks, drv->extra_clks);
 	clk_disable_unprepare(drv->ref_clk);
 	clk_disable_unprepare(drv->clk);
+	if (drv->power_count && --drv->power_count == 0)
+		samsung_usb2_phy_restore_clk_rates(drv);
+	mutex_unlock(&drv->lock);
 	if (drv->vbus)
 		ret = regulator_disable(drv->vbus);
 
@@ -201,8 +366,24 @@ static int samsung_usb2_phy_probe(struct platform_device *pdev)
 		return PTR_ERR(drv->ref_clk);
 	}
 
+	if (cfg->num_extra_clks) {
+		drv->extra_clks = devm_kcalloc(dev, cfg->num_extra_clks,
+					       sizeof(*drv->extra_clks), GFP_KERNEL);
+		drv->saved_rates = devm_kcalloc(dev, cfg->num_extra_clks,
+						sizeof(*drv->saved_rates), GFP_KERNEL);
+		if (!drv->extra_clks || !drv->saved_rates)
+			return -ENOMEM;
+
+		for (i = 0; i < cfg->num_extra_clks; i++)
+			drv->extra_clks[i].id = cfg->extra_clks[i].name;
+
+		ret = devm_clk_bulk_get(dev, cfg->num_extra_clks, drv->extra_clks);
+		if (ret)
+			return dev_err_probe(dev, ret, "Failed to get PHY clocks\n");
+	}
+
 	drv->ref_rate = clk_get_rate(drv->ref_clk);
-	if (drv->cfg->rate_to_clk) {
+	if (drv->cfg->rate_to_clk && !drv->cfg->ref_rate) {
 		ret = drv->cfg->rate_to_clk(drv->ref_rate, &drv->ref_reg_val);
 		if (ret)
 			return ret;
diff --git a/drivers/phy/samsung/phy-samsung-usb2.h b/drivers/phy/samsung/phy-samsung-usb2.h
index e5d8832..1cc0bdf 100644
--- a/drivers/phy/samsung/phy-samsung-usb2.h
+++ b/drivers/phy/samsung/phy-samsung-usb2.h
@@ -35,6 +35,10 @@ struct samsung_usb2_phy_driver {
 	const struct samsung_usb2_phy_config *cfg;
 	struct clk *clk;
 	struct clk *ref_clk;
+	struct clk_bulk_data *extra_clks;
+	unsigned long *saved_rates;
+	unsigned int power_count;
+	bool rates_changed;
 	struct regulator *vbus;
 	unsigned long ref_rate;
 	u32 ref_reg_val;
@@ -55,7 +59,15 @@ struct samsung_usb2_common_phy {
 };
 
 
+struct samsung_usb2_phy_clk {
+	const char *name;
+	unsigned long rate;
+};
+
 struct samsung_usb2_phy_config {
+	const struct samsung_usb2_phy_clk *extra_clks;
+	unsigned int num_extra_clks;
+	unsigned long ref_rate;
 	const struct samsung_usb2_common_phy *phys;
 	int (*rate_to_clk)(unsigned long, u32 *);
 	unsigned int num_phys;

-- 
2.98.0

