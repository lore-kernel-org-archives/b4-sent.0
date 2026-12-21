From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 13:27:43 +0000
Subject: [PATCH v4 2/5] phy: samsung-usb2: Serialize power callbacks with a
 mutex
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-phy-samsung-usb2-exynos7420-hsic-v4-2-322e6107aad7@gmail.com>
References: <20261221-phy-samsung-usb2-exynos7420-hsic-v4-0-322e6107aad7@gmail.com>
In-Reply-To: <20261221-phy-samsung-usb2-exynos7420-hsic-v4-0-322e6107aad7@gmail.com>
To: robh@kernel.org, s.nawrocki@samsung.com, krzk+dt@kernel.org, 
 vkoul@kernel.org, conor+dt@kernel.org, peter.griffin@linaro.org
Cc: linux-kernel@vger.kernel.org, alim.akhtar@samsung.com, 
 m.szyprowski@samsung.com, mani@kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-phy@lists.infradead.org, devicetree@vger.kernel.org, 
 neil.armstrong@linaro.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859661; l=2747;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=HRYxxx+dKuIt3exwHRD09YfNotxyDZegoA6QAxxflkQ=;
 b=UroLt6Fk+V3VO/+kT8tMPvDO8TH0M2STx8fxKDi1eltJ1tRtK+v3tAqpN1r+gB4AIm0/9Y2or
 mgguEoJiE93Be8FMbhoVfIFK/iNOCrYlMPhFAeOFa0aYH5ggWJXXjCA
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PHY instances share registers, so power sequences need serialization
across instances. The generic PHY core invokes these callbacks in
sleepable context and the driver already prepares clocks and enables
regulators there. Use a mutex to let a PHY sleep while its signals
settle without allowing another instance to change the registers.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/phy/samsung/phy-samsung-usb2.c | 12 ++++++------
 drivers/phy/samsung/phy-samsung-usb2.h |  5 +++--
 2 files changed, 9 insertions(+), 8 deletions(-)

diff --git a/drivers/phy/samsung/phy-samsung-usb2.c b/drivers/phy/samsung/phy-samsung-usb2.c
index 307d33a..1d2d364 100644
--- a/drivers/phy/samsung/phy-samsung-usb2.c
+++ b/drivers/phy/samsung/phy-samsung-usb2.c
@@ -12,7 +12,7 @@
 #include <linux/of.h>
 #include <linux/phy/phy.h>
 #include <linux/platform_device.h>
-#include <linux/spinlock.h>
+#include <linux/mutex.h>
 #include "phy-samsung-usb2.h"
 
 static int samsung_usb2_phy_power_on(struct phy *phy)
@@ -37,9 +37,9 @@ static int samsung_usb2_phy_power_on(struct phy *phy)
 	if (ret)
 		goto err_instance_clk;
 	if (inst->cfg->power_on) {
-		spin_lock(&drv->lock);
+		mutex_lock(&drv->lock);
 		ret = inst->cfg->power_on(inst);
-		spin_unlock(&drv->lock);
+		mutex_unlock(&drv->lock);
 		if (ret)
 			goto err_power_on;
 	}
@@ -66,9 +66,9 @@ static int samsung_usb2_phy_power_off(struct phy *phy)
 	dev_dbg(drv->dev, "Request to power_off \"%s\" usb phy\n",
 		inst->cfg->label);
 	if (inst->cfg->power_off) {
-		spin_lock(&drv->lock);
+		mutex_lock(&drv->lock);
 		ret = inst->cfg->power_off(inst);
-		spin_unlock(&drv->lock);
+		mutex_unlock(&drv->lock);
 		if (ret)
 			return ret;
 	}
@@ -162,7 +162,7 @@ static int samsung_usb2_phy_probe(struct platform_device *pdev)
 		return -ENOMEM;
 
 	dev_set_drvdata(dev, drv);
-	spin_lock_init(&drv->lock);
+	mutex_init(&drv->lock);
 
 	drv->cfg = cfg;
 	drv->dev = dev;
diff --git a/drivers/phy/samsung/phy-samsung-usb2.h b/drivers/phy/samsung/phy-samsung-usb2.h
index ebaf43b..e5d8832 100644
--- a/drivers/phy/samsung/phy-samsung-usb2.h
+++ b/drivers/phy/samsung/phy-samsung-usb2.h
@@ -13,7 +13,7 @@
 #include <linux/phy/phy.h>
 #include <linux/device.h>
 #include <linux/regmap.h>
-#include <linux/spinlock.h>
+#include <linux/mutex.h>
 #include <linux/regulator/consumer.h>
 
 #define KHZ 1000
@@ -42,7 +42,8 @@ struct samsung_usb2_phy_driver {
 	void __iomem *reg_phy;
 	struct regmap *reg_pmu;
 	struct regmap *reg_sys;
-	spinlock_t lock;
+	/* Serialize PHY register sequences shared by all instances. */
+	struct mutex lock;
 	struct samsung_usb2_phy_instance instances[];
 };
 

-- 
2.56.1

