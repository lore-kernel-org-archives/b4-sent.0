From: Bruce Tsao <bruce.tsao@analog.com>
Date: Sun, 20 Dec 2026 01:20:06 +0800
Subject: [PATCH v2 2/4] iio: dac: ad5758: add chip_info
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-ad5413-upstream-v2-2-d4ec64d1431c@analog.com>
References: <20261220-ad5413-upstream-v2-0-d4ec64d1431c@analog.com>
In-Reply-To: <20261220-ad5413-upstream-v2-0-d4ec64d1431c@analog.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-iio@vger.kernel.org, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux@analog.com, 
 Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797700872; l=5916;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=e4U2vYWvmq4vaBAXoJzr70NYtu99yPMR3X9rDNq2gM8=;
 b=RzGw2KbEjZdxpPwVgiUYYCAWqXG5Z9uonZ0rWJLhBQbmOrSxrcizF5T7xwk/7ZYnntCENhw97
 7UV4TqMEJ2JA9Uw1DlKm/VeLnPGdDn+kbyfPaP+i36Gr68a7Klhs712
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Move the per-device constants (device name, DAC resolution, full scale
and whether the device has a dc-to-dc converter and uses the SPI CRC)
out of the code and into an ad5758_chip_info structure selected via
the OF/SPI match data. This allows further DACs of the same family to
be added as chip_info entries.

No functional change intended: the structure holds the existing AD5758
values.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 drivers/iio/dac/ad5758.c | 74 +++++++++++++++++++++++++++++++++---------------
 1 file changed, 51 insertions(+), 23 deletions(-)

diff --git a/drivers/iio/dac/ad5758.c b/drivers/iio/dac/ad5758.c
index 4c15447ccb6b..73e39e3529a3 100644
--- a/drivers/iio/dac/ad5758.c
+++ b/drivers/iio/dac/ad5758.c
@@ -91,6 +91,14 @@
 
 #define AD5758_FULL_SCALE_MICRO	65535000000ULL
 
+struct ad5758_chip_info {
+	const char *name;
+	u8 realbits;
+	u64 full_scale_micro;
+	bool has_dcdc;
+	bool uses_crc;
+};
+
 struct ad5758_range {
 	int reg;
 	int min;
@@ -102,6 +110,7 @@ struct ad5758_range {
  * @spi:	spi_device
  * @lock:	mutex lock
  * @gpio_reset:	gpio descriptor for the reset line
+ * @chip:	chip specific information
  * @out_range:	struct which stores the output range
  * @dc_dc_mode:	variable which stores the mode of operation
  * @dc_dc_ilim:	variable which stores the dc-to-dc converter current limit
@@ -113,6 +122,7 @@ struct ad5758_state {
 	struct spi_device *spi;
 	struct mutex lock;
 	struct gpio_desc *gpio_reset;
+	const struct ad5758_chip_info *chip;
 	struct ad5758_range out_range;
 	unsigned int dc_dc_mode;
 	unsigned int dc_dc_ilim;
@@ -414,7 +424,7 @@ static int ad5758_slew_rate_config(struct ad5758_state *st)
 		 * value for the step size by using the formula:
 		 * Step Size = Full Scale Out / (Update Clk Freq * Slew Time)
 		 */
-		sr_step = AD5758_FULL_SCALE_MICRO;
+		sr_step = st->chip->full_scale_micro;
 		do_div(sr_step, ad5758_sr_clk[i]);
 		do_div(sr_step, st->slew_time);
 		/*
@@ -425,7 +435,7 @@ static int ad5758_slew_rate_config(struct ad5758_state *st)
 						ARRAY_SIZE(ad5758_sr_step),
 						sr_step);
 		/* Calculate the slew time */
-		calc_slew_time = AD5758_FULL_SCALE_MICRO;
+		calc_slew_time = st->chip->full_scale_micro;
 		do_div(calc_slew_time, ad5758_sr_step[res]);
 		do_div(calc_slew_time, ad5758_sr_clk[i]);
 		/*
@@ -536,12 +546,12 @@ static int ad5758_read_raw(struct iio_dev *indio_dev,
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
+		*val = div_s64((s64)min * (1 << st->chip->realbits), max - min);
 		return IIO_VAL_INT;
 	default:
 		return -EINVAL;
@@ -557,7 +567,7 @@ static int ad5758_write_raw(struct iio_dev *indio_dev,
 
 	switch (info) {
 	case IIO_CHAN_INFO_RAW:
-		if (val < 0 || val > U16_MAX)
+		if (val < 0 || val > (1 << st->chip->realbits) - 1)
 			return -EINVAL;
 
 		mutex_lock(&st->lock);
@@ -778,9 +788,11 @@ static int ad5758_init(struct ad5758_state *st)
 		return PTR_ERR(st->gpio_reset);
 
 	/* Disable CRC checks */
-	ret = ad5758_crc_disable(st);
-	if (ret < 0)
-		return ret;
+	if (!st->chip->uses_crc) {
+		ret = ad5758_crc_disable(st);
+		if (ret < 0)
+			return ret;
+	}
 
 	/* Perform a reset */
 	ret = ad5758_reset(st);
@@ -788,9 +800,11 @@ static int ad5758_init(struct ad5758_state *st)
 		return ret;
 
 	/* Disable CRC checks */
-	ret = ad5758_crc_disable(st);
-	if (ret < 0)
-		return ret;
+	if (!st->chip->uses_crc) {
+		ret = ad5758_crc_disable(st);
+		if (ret < 0)
+			return ret;
+	}
 
 	/* Perform a calibration memory refresh */
 	ret = ad5758_calib_mem_refresh(st);
@@ -806,15 +820,17 @@ static int ad5758_init(struct ad5758_state *st)
 	if (ret < 0)
 		return ret;
 
-	/* Set the dc-to-dc current limit */
-	ret = ad5758_set_dc_dc_ilim(st, st->dc_dc_ilim);
-	if (ret < 0)
-		return ret;
+	if (st->chip->has_dcdc) {
+		/* Set the dc-to-dc current limit */
+		ret = ad5758_set_dc_dc_ilim(st, st->dc_dc_ilim);
+		if (ret < 0)
+			return ret;
 
-	/* Configure the dc-to-dc controller mode */
-	ret = ad5758_set_dc_dc_conv_mode(st, st->dc_dc_mode);
-	if (ret < 0)
-		return ret;
+		/* Configure the dc-to-dc controller mode */
+		ret = ad5758_set_dc_dc_conv_mode(st, st->dc_dc_mode);
+		if (ret < 0)
+			return ret;
+	}
 
 	/* Configure the output range */
 	ret = ad5758_set_out_range(st, st->out_range.reg);
@@ -854,11 +870,15 @@ static int ad5758_probe(struct spi_device *spi)
 
 	st->spi = spi;
 
+	st->chip = spi_get_device_match_data(spi);
+	if (!st->chip)
+		return -ENODEV;
+
 	ret = devm_mutex_init(&spi->dev, &st->lock);
 	if (ret)
 		return ret;
 
-	indio_dev->name = spi_get_device_id(spi)->name;
+	indio_dev->name = st->chip->name;
 	indio_dev->info = &ad5758_info;
 	indio_dev->modes = INDIO_DIRECT_MODE;
 	indio_dev->num_channels = 1;
@@ -881,15 +901,23 @@ static int ad5758_probe(struct spi_device *spi)
 	return devm_iio_device_register(&st->spi->dev, indio_dev);
 }
 
+static const struct ad5758_chip_info ad5758_chip_info = {
+	.name = "ad5758",
+	.realbits = 16,
+	.full_scale_micro = AD5758_FULL_SCALE_MICRO,
+	.has_dcdc = true,
+	.uses_crc = false,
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

