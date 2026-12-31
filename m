From: Bruce Tsao <bruce.tsao@analog.com>
Date: Thu, 31 Dec 2026 22:45:39 +0800
Subject: [PATCH v3 3/9] iio: dac: ad5758: add chip_info
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ad5413-upstream-v3-3-cdb880ce3280@analog.com>
References: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
In-Reply-To: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728353; l=3669;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=DWnftS1669xNGIJ1UDs2TZV3ENqFxC4G77O7bgqusZ0=;
 b=SoZUqxa8iXKw4Qm6RAbxbEPm2YoF75yuQ2ZdgYdyLxd+WqnFJAiX2BQzyEeyNZVHK+othwrQM
 vnWxebwM6ByCu+ZjuEFc3tyRj8ygXiXU5HTMhCLWm0tHVq0Is/GraBP
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Move the per-device constants (device name and DAC resolution) out of
the code and into an ad5758_chip_info structure selected via the OF/SPI
match data. This allows further DACs of the same family to be added as
chip_info entries.

The resolution also sets the range of the raw value and the offset,
which now use BIT() and BIT_ULL().

No functional change intended: the structure holds the existing AD5758
values.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 drivers/iio/dac/ad5758.c | 35 ++++++++++++++++++++++++++++-------
 1 file changed, 28 insertions(+), 7 deletions(-)

diff --git a/drivers/iio/dac/ad5758.c b/drivers/iio/dac/ad5758.c
index 4c15447ccb6b..614f421bdb03 100644
--- a/drivers/iio/dac/ad5758.c
+++ b/drivers/iio/dac/ad5758.c
@@ -91,6 +91,16 @@
 
 #define AD5758_FULL_SCALE_MICRO	65535000000ULL
 
+/**
+ * struct ad5758_chip_info - chip specific information
+ * @name:		device name
+ * @realbits:		DAC resolution in bits
+ */
+struct ad5758_chip_info {
+	const char *name;
+	u8 realbits;
+};
+
 struct ad5758_range {
 	int reg;
 	int min;
@@ -102,6 +112,7 @@ struct ad5758_range {
  * @spi:	spi_device
  * @lock:	mutex lock
  * @gpio_reset:	gpio descriptor for the reset line
+ * @chip:	chip specific information
  * @out_range:	struct which stores the output range
  * @dc_dc_mode:	variable which stores the mode of operation
  * @dc_dc_ilim:	variable which stores the dc-to-dc converter current limit
@@ -113,6 +124,7 @@ struct ad5758_state {
 	struct spi_device *spi;
 	struct mutex lock;
 	struct gpio_desc *gpio_reset;
+	const struct ad5758_chip_info *chip;
 	struct ad5758_range out_range;
 	unsigned int dc_dc_mode;
 	unsigned int dc_dc_ilim;
@@ -536,12 +548,12 @@ static int ad5758_read_raw(struct iio_dev *indio_dev,
 		min = st->out_range.min;
 		max = st->out_range.max;
 		*val = (max - min) / 1000;
-		*val2 = 16;
+		*val2 = st->chip->realbits;
 		return IIO_VAL_FRACTIONAL_LOG2;
 	case IIO_CHAN_INFO_OFFSET:
 		min = st->out_range.min;
 		max = st->out_range.max;
-		*val = div_s64((s64)min * (1 << 16), max - min);
+		*val = div_s64(min * BIT_ULL(st->chip->realbits), max - min);
 		return IIO_VAL_INT;
 	default:
 		return -EINVAL;
@@ -557,7 +569,7 @@ static int ad5758_write_raw(struct iio_dev *indio_dev,
 
 	switch (info) {
 	case IIO_CHAN_INFO_RAW:
-		if (val < 0 || val > U16_MAX)
+		if (val < 0 || val >= BIT(st->chip->realbits))
 			return -EINVAL;
 
 		mutex_lock(&st->lock);
@@ -854,11 +866,15 @@ static int ad5758_probe(struct spi_device *spi)
 
 	st->spi = spi;
 
+	st->chip = spi_get_device_match_data(spi);
+	if (!st->chip)
+		return -ENODATA;
+
 	ret = devm_mutex_init(&spi->dev, &st->lock);
 	if (ret)
 		return ret;
 
-	indio_dev->name = spi_get_device_id(spi)->name;
+	indio_dev->name = st->chip->name;
 	indio_dev->info = &ad5758_info;
 	indio_dev->modes = INDIO_DIRECT_MODE;
 	indio_dev->num_channels = 1;
@@ -881,15 +897,20 @@ static int ad5758_probe(struct spi_device *spi)
 	return devm_iio_device_register(&st->spi->dev, indio_dev);
 }
 
+static const struct ad5758_chip_info ad5758_chip_info = {
+	.name = "ad5758",
+	.realbits = 16,
+};
+
 static const struct spi_device_id ad5758_id[] = {
-	{ .name = "ad5758" },
+	{ .name = "ad5758", .driver_data = (kernel_ulong_t)&ad5758_chip_info },
 	{ }
 };
 MODULE_DEVICE_TABLE(spi, ad5758_id);
 
 static const struct of_device_id ad5758_of_match[] = {
-        { .compatible = "adi,ad5758" },
-        { },
+	{ .compatible = "adi,ad5758", .data = &ad5758_chip_info },
+	{ }
 };
 MODULE_DEVICE_TABLE(of, ad5758_of_match);
 

-- 
2.53.0

