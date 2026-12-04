From: Peter LaDow <pladow@gmail.com>
Date: Thu, 03 Dec 2026 16:34:48 -0800
Subject: [PATCH v4 2/3] leds: rgb: lp5860: Consolidate common probe setup
 in lp5860_device_init()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-add-i2c-support-for-lp5860-v4-2-dd84962336b1@gmail.com>
References: <20261203-add-i2c-support-for-lp5860-v4-0-dd84962336b1@gmail.com>
In-Reply-To: <20261203-add-i2c-support-for-lp5860-v4-0-dd84962336b1@gmail.com>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Steffen Trumtrar <kernel@pengutronix.de>, Nam Tran <trannamatk@gmail.com>
Cc: Peter LaDow <pladow@gmail.com>, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796344498; l=4422;
 i=pladow@gmail.com; s=20261120; h=from:subject:message-id;
 bh=+HukWpVFLyoFLM9KxPZr2+rJ7CcNNUt3WsncrTBlAxQ=;
 b=YeriOESOvv/FoXpP2Ws3tPtyTaLp1k5Q/1jCOseMz6B6GRrQYhUVo5R5DYVGBI3/h+SQkwJzL
 7JXkTTEN4zyBMgTx4v8meTq9PYs4CLwz4zZIoGSxq0uqwH1m2IkQXC1
X-Developer-Key: i=pladow@gmail.com; a=ed25519;
 pk=GEdL9uXOAV0PnykeFpXX87oqKs0/Ac0qAUc4Oow7WN4=
X-Endpoint-Received: by B4 Relay for pladow@gmail.com/20261120 with auth_id=1585
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Pass the initialized struct regmap pointer into lp5860_device_init() and
move child-node validation, struct lp5860 allocation, mutex setup, and
driver data assignment into the core initialization helper.

This avoids duplicating common probe boilerplate across bus front-ends in
preparation for adding I2C interface support.

Tested on ZynqMP (ZU3) via the I2C bus front-end; SPI changes were
compile-tested only.

Signed-off-by: Peter LaDow <pladow@gmail.com>
---
 drivers/leds/rgb/leds-lp5860-core.c | 26 +++++++++++++++++++++++--
 drivers/leds/rgb/leds-lp5860-spi.c  | 39 ++++++++-----------------------------
 drivers/leds/rgb/leds-lp5860.h      |  2 +-
 3 files changed, 33 insertions(+), 34 deletions(-)

diff --git a/drivers/leds/rgb/leds-lp5860-core.c b/drivers/leds/rgb/leds-lp5860-core.c
index e21d5f2302be..84eb4635dafb 100644
--- a/drivers/leds/rgb/leds-lp5860-core.c
+++ b/drivers/leds/rgb/leds-lp5860-core.c
@@ -9,6 +9,7 @@
 #include <linux/module.h>
 #include <linux/mutex.h>
 #include <linux/of_platform.h>
+#include <linux/overflow.h>
 #include <linux/property.h>
 #include <linux/regmap.h>
 
@@ -188,11 +189,32 @@ static int lp5860_init_dt(struct lp5860 *lp)
 	return 0;
 }
 
-int lp5860_device_init(struct device *dev)
+int lp5860_device_init(struct device *dev, struct regmap *regmap)
 {
-	struct lp5860 *lp = dev_get_drvdata(dev);
+	struct lp5860 *lp;
+	unsigned int multi_leds;
 	int ret;
 
+	multi_leds = device_get_child_node_count(dev);
+	if (!multi_leds)
+		return dev_err_probe(dev, -ENODEV, "LEDs are not defined in Device Tree!\n");
+
+	if (multi_leds > LP5860_MAX_LED)
+		return dev_err_probe(dev, -EINVAL, "Too many LEDs specified.\n");
+
+	lp = devm_kzalloc(dev, struct_size(lp, leds, multi_leds), GFP_KERNEL);
+	if (!lp)
+		return -ENOMEM;
+
+	lp->dev = dev;
+	lp->regmap = regmap;
+
+	ret = devm_mutex_init(dev, &lp->lock);
+	if (ret)
+		return ret;
+
+	dev_set_drvdata(dev, lp);
+
 	ret = lp5860_chip_enable(lp, LP5860_CHIP_ENABLE);
 	if (ret)
 		return ret;
diff --git a/drivers/leds/rgb/leds-lp5860-spi.c b/drivers/leds/rgb/leds-lp5860-spi.c
index 6bf6a625c28a..94b645556c32 100644
--- a/drivers/leds/rgb/leds-lp5860-spi.c
+++ b/drivers/leds/rgb/leds-lp5860-spi.c
@@ -7,9 +7,7 @@
 
 #include <linux/init.h>
 #include <linux/module.h>
-#include <linux/mutex.h>
 #include <linux/of.h>
-#include <linux/platform_device.h>
 #include <linux/regmap.h>
 #include <linux/spi/spi.h>
 
@@ -36,40 +34,19 @@ static const struct regmap_config lp5860_regmap_config = {
 static int lp5860_probe(struct spi_device *spi)
 {
 	struct device *dev = &spi->dev;
-	struct lp5860 *lp5860;
-	unsigned int multi_leds;
+	struct regmap *regmap;
 	int ret;
 
-	multi_leds = device_get_child_node_count(dev);
-	if (!multi_leds) {
-		dev_err(dev, "LEDs are not defined in Device Tree!");
-		return -ENODEV;
-	}
-
-	if (multi_leds > LP5860_MAX_LED) {
-		dev_err(dev, "Too many LEDs specified.\n");
-		return -EINVAL;
-	}
-
-	lp5860 = devm_kzalloc(dev, struct_size(lp5860, leds, multi_leds),
-			      GFP_KERNEL);
-	if (!lp5860)
-		return -ENOMEM;
-
-	lp5860->regmap = devm_regmap_init_spi(spi, &lp5860_regmap_config);
-	if (IS_ERR(lp5860->regmap))
-		return dev_err_probe(&spi->dev, PTR_ERR(lp5860->regmap),
-				     "Failed to initialise Regmap.\n");
-
-	lp5860->dev = dev;
-
-	ret = devm_mutex_init(dev, &lp5860->lock);
+	ret = spi_setup(spi);
 	if (ret)
-		return ret;
+		return dev_err_probe(dev, ret, "Failed to setup SPI.\n");
 
-	spi_set_drvdata(spi, lp5860);
+	regmap = devm_regmap_init_spi(spi, &lp5860_regmap_config);
+	if (IS_ERR(regmap))
+		return dev_err_probe(dev, PTR_ERR(regmap),
+				     "Failed to initialize regmap.\n");
 
-	return lp5860_device_init(dev);
+	return lp5860_device_init(dev, regmap);
 }
 
 static void lp5860_remove(struct spi_device *spi)
diff --git a/drivers/leds/rgb/leds-lp5860.h b/drivers/leds/rgb/leds-lp5860.h
index 940be0c6e8da..85f6a4d0f167 100644
--- a/drivers/leds/rgb/leds-lp5860.h
+++ b/drivers/leds/rgb/leds-lp5860.h
@@ -262,7 +262,7 @@ struct lp5860 {
 	DECLARE_FLEX_ARRAY(struct lp5860_led, leds);
 };
 
-int lp5860_device_init(struct device *dev);
+int lp5860_device_init(struct device *dev, struct regmap *regmap);
 void lp5860_device_remove(struct device *dev);
 
 #endif /* _DRIVERS_LEDS_RGB_LP5860_H */

-- 
2.43.0

