From: Roman Vivchar <rva333@protonmail.com>
Date: Sat, 19 Dec 2026 17:04:59 +0200
Subject: [PATCH 3/4] iio: adc: mt6577_auxadc: convert driver to modern APIs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-6768-adc-v1-3-6f05e5eb6d37@protonmail.com>
References: <20261219-6768-adc-v1-0-6f05e5eb6d37@protonmail.com>
In-Reply-To: <20261219-6768-adc-v1-0-6f05e5eb6d37@protonmail.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Zhiyong Tao <zhiyong.tao@mediatek.com>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797692758; l=4970;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=rnHXFEzKqXincWJplqamo3tjms+NVkTvhfi9XV5BSI8=;
 b=7l9WJtomcY7FzCKKdhsHbz7LeoGEKtUBF7zEMwugcYPWbkzg1QgMGIDU0ccegb4MF6sgbiw6J
 SPpJ+OZ66MMBAntFscd60Gv29kMKBF/SshgU+m+MmnHOxxwsbIlcmOy
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This driver already partially uses devm_* APIs, except the mutex, which
is initialized with mutex_init() and never destroyed. Replace it with
devm_mutex_init for additional debugging features. Also replace manual
locking with guard() macro to get rid of goto and return error in-place.
Finally, replace &pdev->dev boilerplate with local 'dev' variable.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 drivers/iio/adc/mt6577_auxadc.c | 44 +++++++++++++++++++----------------------
 1 file changed, 20 insertions(+), 24 deletions(-)

diff --git a/drivers/iio/adc/mt6577_auxadc.c b/drivers/iio/adc/mt6577_auxadc.c
index ecbae90ac2ed..bd856c6b8bbb 100644
--- a/drivers/iio/adc/mt6577_auxadc.c
+++ b/drivers/iio/adc/mt6577_auxadc.c
@@ -4,11 +4,13 @@
  * Author: Zhiyong Tao <zhiyong.tao@mediatek.com>
  */
 
+#include <linux/cleanup.h>
 #include <linux/clk.h>
 #include <linux/delay.h>
 #include <linux/err.h>
 #include <linux/kernel.h>
 #include <linux/module.h>
+#include <linux/mutex.h>
 #include <linux/platform_device.h>
 #include <linux/property.h>
 #include <linux/iopoll.h>
@@ -117,7 +119,7 @@ static int mt6577_auxadc_read(struct iio_dev *indio_dev,
 	reg_channel = adc_dev->reg_base + MT6577_AUXADC_DAT0 +
 		      chan->channel * 0x04;
 
-	mutex_lock(&adc_dev->lock);
+	guard(mutex)(&adc_dev->lock);
 
 	mt6577_auxadc_mod_reg(adc_dev->reg_base + MT6577_AUXADC_CON1,
 			      0, 1 << chan->channel);
@@ -131,7 +133,7 @@ static int mt6577_auxadc_read(struct iio_dev *indio_dev,
 		dev_err(indio_dev->dev.parent,
 			"wait for channel[%d] ready bit clear time out\n",
 			chan->channel);
-		goto err_timeout;
+		return -ETIMEDOUT;
 	}
 
 	/* set bit to trigger sample */
@@ -150,7 +152,7 @@ static int mt6577_auxadc_read(struct iio_dev *indio_dev,
 		if (ret < 0) {
 			dev_err(indio_dev->dev.parent,
 				"wait for auxadc idle time out\n");
-			goto err_timeout;
+			return -ETIMEDOUT;
 		}
 	}
 
@@ -163,21 +165,12 @@ static int mt6577_auxadc_read(struct iio_dev *indio_dev,
 		dev_err(indio_dev->dev.parent,
 			"wait for channel[%d] data ready time out\n",
 			chan->channel);
-		goto err_timeout;
+		return -ETIMEDOUT;
 	}
 
 	/* read data */
 	val = readl(reg_channel) & MT6577_AUXADC_DAT_MASK;
-
-	mutex_unlock(&adc_dev->lock);
-
 	return val;
-
-err_timeout:
-
-	mutex_unlock(&adc_dev->lock);
-
-	return -ETIMEDOUT;
 }
 
 static int mt6577_auxadc_read_raw(struct iio_dev *indio_dev,
@@ -256,16 +249,17 @@ static void mt6577_power_off(void *data)
 static int mt6577_auxadc_probe(struct platform_device *pdev)
 {
 	struct mt6577_auxadc_device *adc_dev;
+	struct device *dev = &pdev->dev;
 	unsigned long adc_clk_rate;
 	struct iio_dev *indio_dev;
 	int ret;
 
-	indio_dev = devm_iio_device_alloc(&pdev->dev, sizeof(*adc_dev));
+	indio_dev = devm_iio_device_alloc(dev, sizeof(*adc_dev));
 	if (!indio_dev)
 		return -ENOMEM;
 
 	adc_dev = iio_priv(indio_dev);
-	indio_dev->name = dev_name(&pdev->dev);
+	indio_dev->name = dev_name(dev);
 	indio_dev->info = &mt6577_auxadc_info;
 	indio_dev->modes = INDIO_DIRECT_MODE;
 	indio_dev->channels = mt6577_auxadc_iio_channels;
@@ -273,34 +267,36 @@ static int mt6577_auxadc_probe(struct platform_device *pdev)
 
 	adc_dev->reg_base = devm_platform_ioremap_resource(pdev, 0);
 	if (IS_ERR(adc_dev->reg_base))
-		return dev_err_probe(&pdev->dev, PTR_ERR(adc_dev->reg_base),
+		return dev_err_probe(dev, PTR_ERR(adc_dev->reg_base),
 				     "failed to get auxadc base address\n");
 
-	adc_dev->adc_clk = devm_clk_get_enabled(&pdev->dev, "main");
+	adc_dev->adc_clk = devm_clk_get_enabled(dev, "main");
 	if (IS_ERR(adc_dev->adc_clk))
-		return dev_err_probe(&pdev->dev, PTR_ERR(adc_dev->adc_clk),
+		return dev_err_probe(dev, PTR_ERR(adc_dev->adc_clk),
 				     "failed to enable auxadc clock\n");
 
 	adc_clk_rate = clk_get_rate(adc_dev->adc_clk);
 	if (!adc_clk_rate)
-		return dev_err_probe(&pdev->dev, -EINVAL, "null clock rate\n");
+		return dev_err_probe(dev, -EINVAL, "null clock rate\n");
 
-	adc_dev->dev_comp = device_get_match_data(&pdev->dev);
+	adc_dev->dev_comp = device_get_match_data(dev);
 
-	mutex_init(&adc_dev->lock);
+	ret = devm_mutex_init(dev, &adc_dev->lock);
+	if (ret)
+		return ret;
 
 	mt6577_auxadc_mod_reg(adc_dev->reg_base + MT6577_AUXADC_MISC,
 			      MT6577_AUXADC_PDN_EN, 0);
 	mdelay(MT6577_AUXADC_POWER_READY_MS);
 	platform_set_drvdata(pdev, indio_dev);
 
-	ret = devm_add_action_or_reset(&pdev->dev, mt6577_power_off, adc_dev);
+	ret = devm_add_action_or_reset(dev, mt6577_power_off, adc_dev);
 	if (ret)
 		return ret;
 
-	ret = devm_iio_device_register(&pdev->dev, indio_dev);
+	ret = devm_iio_device_register(dev, indio_dev);
 	if (ret < 0)
-		return dev_err_probe(&pdev->dev, ret, "failed to register iio device\n");
+		return dev_err_probe(dev, ret, "failed to register iio device\n");
 
 	return 0;
 }

-- 
2.56.1

