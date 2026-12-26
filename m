From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:18 +0000
Subject: [PATCH v5 1/4] mfd: sec: Skip IRQ handling during sleep without an
 IRQ chip
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-regulator-s2mpb02-v5-1-85b0775f4213@gmail.com>
References: <20261226-regulator-s2mpb02-v5-0-85b0775f4213@gmail.com>
In-Reply-To: <20261226-regulator-s2mpb02-v5-0-85b0775f4213@gmail.com>
To: broonie@kernel.org, krzk+dt@kernel.org, lgirdwood@gmail.com, 
 conor+dt@kernel.org, robh@kernel.org, andre.draszik@linaro.org, 
 lee@kernel.org
Cc: dsankouski@gmail.com, linux-kernel@vger.kernel.org, 
 linux-leds@vger.kernel.org, mfd@lists.linux.dev, 
 linux-samsung-soc@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285757; l=6408;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=QsjeuOZmqe3VMSrsEmNa3hvpwR8W1MJ5uXY+QmNxgtc=;
 b=9O10Q+9iWF31m2pNC3p0kk+qI6JuUY7UUlferh5FY/eI1X5vz96R/ZA7Kmdkbd0NPYb6ZpGQX
 GBGHzI+zPJbB6TzHZT+ynuzLMUA6xS/FLzUCRlmzhtG3byTRkpslL2p
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Moving disable_irq() and enable_irq() outside device_may_wakeup()
made the PM callbacks call disable_irq(0) and enable_irq(0)
unconditionally regardless of device_may_wakeup() for PMICs with
no interrupt specified. For example, at that commit the
Origen S5M8767 and SMDK5420 S2MPS11 nodes already had wakeup-source;
without interrupts. The I2C client got IRQ 0 and sec_irq_init()
returned success without registering an IRQ chip.

An IRQ number alone is not sufficient either. S2DOS05 can have
an interrupt specified but sec_irq_init() returns NULL for it.
The driver must not disable a line it never requested.

Clear the saved IRQ number when no IRQ chip was registered and skip
both wake and interrupt operations in that case. Also omit child
regmap IRQ resources when no IRQ domain exists (cloning the cell
array only if any cell carries an IORESOURCE_IRQ resource, and
clearing resources only on those cells) so mfd_add_device() does
not expose raw chip-local hwirq offsets as Linux virq numbers, and
track enable_irq_wake() success so resume only disables wake when
suspend actually enabled it. Drop the stale @irq_base, @irq_data
and @wakeup kernel-doc entries for previously removed members in
struct sec_pmic_dev.

Fixes: 360d15d6ef6f ("mfd: sec-core: Fix IRQ handling after resume if this is not a wakeup source")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/mfd/sec-common.c         | 84 +++++++++++++++++++++++++++++++++++++---
 include/linux/mfd/samsung/core.h |  5 +--
 2 files changed, 81 insertions(+), 8 deletions(-)

diff --git a/drivers/mfd/sec-common.c b/drivers/mfd/sec-common.c
index f852564..362d582 100644
--- a/drivers/mfd/sec-common.c
+++ b/drivers/mfd/sec-common.c
@@ -11,6 +11,7 @@
 #include <linux/err.h>
 #include <linux/export.h>
 #include <linux/interrupt.h>
+#include <linux/ioport.h>
 #include <linux/mfd/core.h>
 #include <linux/mfd/samsung/core.h>
 #include <linux/mfd/samsung/irq.h>
@@ -22,6 +23,8 @@
 #include <linux/pm.h>
 #include <linux/pm_runtime.h>
 #include <linux/regmap.h>
+#include <linux/slab.h>
+#include <linux/string.h>
 #include "sec-core.h"
 
 static const struct resource s5m8767_rtc_resources[] = {
@@ -189,6 +192,61 @@ sec_pmic_parse_dt_pdata(struct device *dev)
 	return pd;
 }
 
+static bool sec_mfd_cell_has_irq(const struct mfd_cell *cell)
+{
+	int i;
+
+	for (i = 0; i < cell->num_resources; i++) {
+		if (cell->resources[i].flags & IORESOURCE_IRQ)
+			return true;
+	}
+
+	return false;
+}
+
+static int sec_mfd_add_devices(struct device *dev,
+			       const struct mfd_cell *sec_devs,
+			       int num_sec_devs, struct irq_domain *domain)
+{
+	struct mfd_cell *cells;
+	bool has_irq = false;
+	int i, ret;
+
+	if (domain)
+		return devm_mfd_add_devices(dev, PLATFORM_DEVID_NONE, sec_devs,
+					    num_sec_devs, NULL, 0, domain);
+
+	for (i = 0; i < num_sec_devs; i++) {
+		if (sec_mfd_cell_has_irq(&sec_devs[i])) {
+			has_irq = true;
+			break;
+		}
+	}
+	if (!has_irq)
+		return devm_mfd_add_devices(dev, PLATFORM_DEVID_NONE, sec_devs,
+					    num_sec_devs, NULL, 0, NULL);
+
+	/*
+	 * Without an IRQ domain, mfd_add_device() would treat regmap hwirq
+	 * offsets as raw Linux virq numbers.
+	 */
+	cells = kmemdup_array(sec_devs, num_sec_devs, sizeof(*cells), GFP_KERNEL);
+	if (!cells)
+		return -ENOMEM;
+
+	for (i = 0; i < num_sec_devs; i++) {
+		if (sec_mfd_cell_has_irq(&cells[i])) {
+			cells[i].resources = NULL;
+			cells[i].num_resources = 0;
+		}
+	}
+
+	ret = devm_mfd_add_devices(dev, PLATFORM_DEVID_NONE, cells,
+				   num_sec_devs, NULL, 0, NULL);
+	kfree(cells);
+	return ret;
+}
+
 int sec_pmic_probe(struct device *dev, int device_type, unsigned int irq,
 		   struct regmap *regmap, struct i2c_client *client)
 {
@@ -220,6 +278,8 @@ int sec_pmic_probe(struct device *dev, int device_type, unsigned int irq,
 	irq_data = sec_irq_init(sec_pmic);
 	if (IS_ERR(irq_data))
 		return PTR_ERR(irq_data);
+	if (!irq_data)
+		sec_pmic->irq = 0;
 
 	dev->coherent_dma_mask = 0;
 	dev->dma_mask = &dev->coherent_dma_mask;
@@ -280,8 +340,8 @@ int sec_pmic_probe(struct device *dev, int device_type, unsigned int irq,
 				     "Unsupported device type %d\n",
 				     sec_pmic->device_type);
 	}
-	ret = devm_mfd_add_devices(sec_pmic->dev, -1, sec_devs, num_sec_devs,
-				   NULL, 0, regmap_irq_get_domain(irq_data));
+	ret = sec_mfd_add_devices(sec_pmic->dev, sec_devs, num_sec_devs,
+				  regmap_irq_get_domain(irq_data));
 	if (ret)
 		return ret;
 
@@ -324,8 +384,17 @@ static int sec_pmic_suspend(struct device *dev)
 {
 	struct sec_pmic_dev *sec_pmic = dev_get_drvdata(dev);
 
-	if (device_may_wakeup(dev))
-		enable_irq_wake(sec_pmic->irq);
+	if (!sec_pmic->irq)
+		return 0;
+
+	if (device_may_wakeup(dev)) {
+		int ret = enable_irq_wake(sec_pmic->irq);
+
+		if (ret)
+			dev_warn(dev, "Failed to enable IRQ wake: %d\n", ret);
+		else
+			sec_pmic->irq_wake_enabled = true;
+	}
 	/*
 	 * PMIC IRQ must be disabled during suspend for RTC alarm
 	 * to work properly.
@@ -344,8 +413,13 @@ static int sec_pmic_resume(struct device *dev)
 {
 	struct sec_pmic_dev *sec_pmic = dev_get_drvdata(dev);
 
-	if (device_may_wakeup(dev))
+	if (!sec_pmic->irq)
+		return 0;
+
+	if (sec_pmic->irq_wake_enabled) {
 		disable_irq_wake(sec_pmic->irq);
+		sec_pmic->irq_wake_enabled = false;
+	}
 	enable_irq(sec_pmic->irq);
 
 	return 0;
diff --git a/include/linux/mfd/samsung/core.h b/include/linux/mfd/samsung/core.h
index e489ca0..0308032 100644
--- a/include/linux/mfd/samsung/core.h
+++ b/include/linux/mfd/samsung/core.h
@@ -58,10 +58,8 @@ enum sec_device_type {
  * @regmap_pmic:	Regmap associated with PMIC's I2C address
  * @i2c:		I2C client of the main driver
  * @device_type:	Type of device, matches enum sec_device_type
- * @irq_base:		Base IRQ number for device, required for IRQs
  * @irq:		Generic IRQ number for device
- * @irq_data:		Runtime data structure for IRQ controller
- * @wakeup:		Whether or not this is a wakeup device
+ * @irq_wake_enabled:	Whether enable_irq_wake() succeeded during suspend
  */
 struct sec_pmic_dev {
 	struct device *dev;
@@ -71,6 +69,7 @@ struct sec_pmic_dev {
 
 	int device_type;
 	int irq;
+	bool irq_wake_enabled;
 };
 
 struct sec_platform_data {

-- 
2.98.0

