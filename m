From: Roman Vivchar <rva333@protonmail.com>
Date: Sat, 19 Dec 2026 17:05:00 +0200
Subject: [PATCH 4/4] iio: adc: mt6577_auxadc: Add efuse calibration support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-6768-adc-v1-4-6f05e5eb6d37@protonmail.com>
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
 linux-mediatek@lists.infradead.org, Roman Vivchar <rva333@protonmail.com>, 
 Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797692758; l=4362;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=Qp6auO9ieuEIe5sEFl8+Eo+e+XpxoPHrJi6bA+oCKHQ=;
 b=k3pgrfWNp006ZJuIAzgDbZ3a/OFhHzco81qYe7G7daYujCxUjvmAONqFMFDR71z5PZ2uZnEyd
 0GE4L4o5QgSC1nwfYmTo3h32DDRK3uf4ueMfIpstvCKWTNT4wWRNWDC
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Ben Grisdale <bengris32@protonmail.ch>

Commit 6d97024dce23 ("iio: adc: mediatek: mt6577-auxadc, add mt6765
support") added mt6765 support with mt_auxadc_get_cali_data() that
returned passed parameter as-is, without any processing. However, SoCs
compatible with the mt6765 auxadc support calibration for better voltage
reporting. Add support for efuse calibration in the auxadc driver.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
Tested-by: Roman Vivchar <rva333@protonmail.com> # mt6768
[rva333: reword commit, clamp result to 0, use FIELD_* APIs]
Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 drivers/iio/adc/mt6577_auxadc.c | 66 ++++++++++++++++++++++++++++++++++++++---
 1 file changed, 62 insertions(+), 4 deletions(-)

diff --git a/drivers/iio/adc/mt6577_auxadc.c b/drivers/iio/adc/mt6577_auxadc.c
index bd856c6b8bbb..adb46bd8fa92 100644
--- a/drivers/iio/adc/mt6577_auxadc.c
+++ b/drivers/iio/adc/mt6577_auxadc.c
@@ -4,13 +4,17 @@
  * Author: Zhiyong Tao <zhiyong.tao@mediatek.com>
  */
 
+#include <linux/bitfield.h>
+#include <linux/bits.h>
 #include <linux/cleanup.h>
 #include <linux/clk.h>
 #include <linux/delay.h>
 #include <linux/err.h>
 #include <linux/kernel.h>
+#include <linux/minmax.h>
 #include <linux/module.h>
 #include <linux/mutex.h>
+#include <linux/nvmem-consumer.h>
 #include <linux/platform_device.h>
 #include <linux/property.h>
 #include <linux/iopoll.h>
@@ -40,10 +44,17 @@ struct mtk_auxadc_compatible {
 	bool check_global_idle;
 };
 
+struct mt6577_adc_cali_info {
+	bool cali_en;
+	s32 cali_ge;
+	s32 cali_oe;
+};
+
 struct mt6577_auxadc_device {
 	void __iomem *reg_base;
 	struct clk *adc_clk;
 	struct mutex lock;
+	struct mt6577_adc_cali_info cali;
 	const struct mtk_auxadc_compatible *dev_comp;
 };
 
@@ -92,9 +103,50 @@ static const struct iio_chan_spec mt6577_auxadc_iio_channels[] = {
 #define VOLTAGE_FULL_RANGE  1500	/* VA voltage */
 #define AUXADC_PRECISE      4096	/* 12 bits */
 
-static int mt_auxadc_get_cali_data(int rawdata, bool enable_cali)
+/* For calibration */
+#define MT6765_AUXADC_CALI_OE_MASK	GENMASK(9, 0)
+#define MT6765_AUXADC_CALI_GE_MASK	GENMASK(19, 10)
+#define MT6765_AUXADC_CALI_EN_MASK	BIT(20)
+#define MT6765_AUXADC_CALI_OFFSET	512
+
+static int mt6577_auxadc_update_cali(struct device *dev,
+				     struct mt6577_auxadc_device *adc_dev)
+{
+	struct mt6577_adc_cali_info *adc_cali = &adc_dev->cali;
+	u32 val;
+	int ret;
+
+	if (!device_property_present(dev, "nvmem-cells"))
+		return 0;
+
+	ret = nvmem_cell_read_u32(dev, NULL, &val);
+	if (ret) {
+		if (ret == -EOPNOTSUPP)
+			return 0;
+
+		return dev_err_probe(dev, ret, "failed to read calibration data\n");
+	}
+
+	adc_cali->cali_en = FIELD_GET(MT6765_AUXADC_CALI_EN_MASK, val);
+	if (adc_cali->cali_en) {
+		adc_cali->cali_oe = (s32)FIELD_GET(MT6765_AUXADC_CALI_OE_MASK, val) -
+				    MT6765_AUXADC_CALI_OFFSET;
+		adc_cali->cali_ge = (s32)FIELD_GET(MT6765_AUXADC_CALI_GE_MASK, val) -
+				    MT6765_AUXADC_CALI_OFFSET;
+	} else {
+		dev_info(dev, "Device not calibrated, using default calibration values\n");
+	}
+
+	return 0;
+}
+
+static int mt6577_auxadc_get_cali_data(const struct mt6577_adc_cali_info *adc_cali,
+				       int rawdata)
 {
-	return rawdata;
+	int val = (AUXADC_PRECISE * (rawdata - adc_cali->cali_oe)) /
+		  (AUXADC_PRECISE + adc_cali->cali_ge);
+
+	return max(0, val);
 }
 
 static inline void mt6577_auxadc_mod_reg(void __iomem *reg,
@@ -190,8 +242,8 @@ static int mt6577_auxadc_read_raw(struct iio_dev *indio_dev,
 				chan->channel);
 			return *val;
 		}
-		if (adc_dev->dev_comp->sample_data_cali)
-			*val = mt_auxadc_get_cali_data(*val, true);
+		if (adc_dev->dev_comp->sample_data_cali && adc_dev->cali.cali_en)
+			*val = mt6577_auxadc_get_cali_data(&adc_dev->cali, *val);
 
 		/* Convert adc raw data to voltage: 0 - 1500 mV */
 		*val = *val * VOLTAGE_FULL_RANGE / AUXADC_PRECISE;
@@ -285,6 +337,12 @@ static int mt6577_auxadc_probe(struct platform_device *pdev)
 	if (ret)
 		return ret;
 
+	if (adc_dev->dev_comp->sample_data_cali) {
+		ret = mt6577_auxadc_update_cali(dev, adc_dev);
+		if (ret)
+			return ret;
+	}
+
 	mt6577_auxadc_mod_reg(adc_dev->reg_base + MT6577_AUXADC_MISC,
 			      MT6577_AUXADC_PDN_EN, 0);
 	mdelay(MT6577_AUXADC_POWER_READY_MS);

-- 
2.56.1

