From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:30 +0000
Subject: [PATCH v4 2/5] mfd: max77843: Remove children before releasing the
 charger regmap
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-power-supply-max77843-charger-v4-2-3ed918e7fe64@gmail.com>
References: <20261226-power-supply-max77843-charger-v4-0-3ed918e7fe64@gmail.com>
In-Reply-To: <20261226-power-supply-max77843-charger-v4-0-3ed918e7fe64@gmail.com>
To: lee@kernel.org, sre@kernel.org, krzk@kernel.org, cw00.choi@samsung.com
Cc: linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, mfd@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285768; l=4987;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=dNL7FFPoWcyE9RGp+xi9FZNew+AWdVKcJ6mQjKNS+xY=;
 b=bc5gmkoUuGVe1x9C4MWSTJDVVIomKy44MP501VIeM16QzPim8269M5z3laODn2OnvIO1YC0vj
 b+tduQDM09gAWq1EOcunTdHgHLxSekJEs8RmEFOsmmIwAGnVdjh4Ojk
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MAX77843 driver is built in, but removing its I2C adapter can
still remove the client. Without a remove callback the MFD children
outlive their parent's data and the dummy client's charger regmap.
Probe failures after charger setup also leave the address occupied.

Manage the TOPSYS IRQ chip, dummy client, children and wakeup state
on the parent. Release the children before unregistering the dummy
client and freeing the shared regmap.

Fixes: c7f585fe46d8 ("mfd: max77843: Add max77843 MFD driver core driver")
Fixes: 38f70da3c932 ("mfd: max77843: Make it explicitly non-modular")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/mfd/max77843.c | 67 ++++++++++++++++++++------------------------------
 1 file changed, 26 insertions(+), 41 deletions(-)

diff --git a/drivers/mfd/max77843.c b/drivers/mfd/max77843.c
index d38f1da..21fcdfd 100644
--- a/drivers/mfd/max77843.c
+++ b/drivers/mfd/max77843.c
@@ -6,6 +6,7 @@
 // Author: Jaewon Kim <jaewon02.kim@samsung.com>
 // Author: Beomho Seo <beomho.seo@samsung.com>
 
+#include <linux/device.h>
 #include <linux/err.h>
 #include <linux/i2c.h>
 #include <linux/init.h>
@@ -14,6 +15,7 @@
 #include <linux/mfd/max77693-common.h>
 #include <linux/mfd/max77843-private.h>
 #include <linux/platform_device.h>
+#include <linux/pm_wakeup.h>
 
 static const struct mfd_cell max77843_devs[] = {
 	{
@@ -66,29 +68,22 @@ static const struct regmap_irq_chip max77843_irq_chip = {
 /* Charger and Charger regulator use same regmap. */
 static int max77843_chg_init(struct max77693_dev *max77843)
 {
-	int ret;
+	struct device *dev = max77843->dev;
 
-	max77843->i2c_chg = i2c_new_dummy_device(max77843->i2c->adapter, I2C_ADDR_CHG);
-	if (IS_ERR(max77843->i2c_chg)) {
-		dev_err(&max77843->i2c->dev,
-				"Cannot allocate I2C device for Charger\n");
-		return PTR_ERR(max77843->i2c_chg);
-	}
-	i2c_set_clientdata(max77843->i2c_chg, max77843);
+	max77843->i2c_chg = devm_i2c_new_dummy_device(dev, max77843->i2c->adapter,
+						      I2C_ADDR_CHG);
+	if (IS_ERR(max77843->i2c_chg))
+		return dev_err_probe(dev, PTR_ERR(max77843->i2c_chg),
+				     "Cannot allocate I2C device for charger\n");
 
+	i2c_set_clientdata(max77843->i2c_chg, max77843);
 	max77843->regmap_chg = devm_regmap_init_i2c(max77843->i2c_chg,
-			&max77843_charger_regmap_config);
-	if (IS_ERR(max77843->regmap_chg)) {
-		ret = PTR_ERR(max77843->regmap_chg);
-		goto err_chg_i2c;
-	}
+						    &max77843_charger_regmap_config);
+	if (IS_ERR(max77843->regmap_chg))
+		return dev_err_probe(dev, PTR_ERR(max77843->regmap_chg),
+				     "Failed to init charger regmap\n");
 
 	return 0;
-
-err_chg_i2c:
-	i2c_unregister_device(max77843->i2c_chg);
-
-	return ret;
 }
 
 static int max77843_probe(struct i2c_client *i2c)
@@ -115,9 +110,9 @@ static int max77843_probe(struct i2c_client *i2c)
 		return PTR_ERR(max77843->regmap);
 	}
 
-	ret = regmap_add_irq_chip(max77843->regmap, max77843->irq,
-			IRQF_TRIGGER_LOW | IRQF_ONESHOT | IRQF_SHARED,
-			0, &max77843_irq_chip, &max77843->irq_data_topsys);
+	ret = devm_regmap_add_irq_chip(&i2c->dev, max77843->regmap, max77843->irq,
+				       IRQF_TRIGGER_LOW | IRQF_ONESHOT | IRQF_SHARED,
+				       0, &max77843_irq_chip, &max77843->irq_data_topsys);
 	if (ret) {
 		dev_err(&i2c->dev, "Failed to add TOPSYS IRQ chip\n");
 		return ret;
@@ -127,15 +122,13 @@ static int max77843_probe(struct i2c_client *i2c)
 			MAX77843_SYS_REG_PMICID, &reg_data);
 	if (ret < 0) {
 		dev_err(&i2c->dev, "Failed to read PMIC ID\n");
-		goto err_pmic_id;
+		return ret;
 	}
 	dev_info(&i2c->dev, "device ID: 0x%x\n", reg_data);
 
 	ret = max77843_chg_init(max77843);
-	if (ret) {
-		dev_err(&i2c->dev, "Failed to init Charger\n");
-		goto err_pmic_id;
-	}
+	if (ret)
+		return ret;
 
 	ret = regmap_update_bits(max77843->regmap,
 				 MAX77843_SYS_REG_INTSRCMASK,
@@ -143,24 +136,16 @@ static int max77843_probe(struct i2c_client *i2c)
 				 (unsigned int)~MAX77843_INTSRC_MASK_MASK);
 	if (ret < 0) {
 		dev_err(&i2c->dev, "Failed to unmask interrupt source\n");
-		goto err_pmic_id;
-	}
-
-	ret = mfd_add_devices(max77843->dev, -1, max77843_devs,
-			      ARRAY_SIZE(max77843_devs), NULL, 0, NULL);
-	if (ret < 0) {
-		dev_err(&i2c->dev, "Failed to add mfd device\n");
-		goto err_pmic_id;
+		return ret;
 	}
 
-	device_init_wakeup(max77843->dev, true);
-
-	return 0;
-
-err_pmic_id:
-	regmap_del_irq_chip(max77843->irq, max77843->irq_data_topsys);
+	/* Remove the children before releasing their shared charger regmap. */
+	ret = devm_mfd_add_devices(max77843->dev, PLATFORM_DEVID_NONE, max77843_devs,
+				   ARRAY_SIZE(max77843_devs), NULL, 0, NULL);
+	if (ret)
+		return dev_err_probe(&i2c->dev, ret, "Failed to add MFD devices\n");
 
-	return ret;
+	return devm_device_init_wakeup(max77843->dev);
 }
 
 static const struct of_device_id max77843_dt_match[] = {

-- 
2.98.0

