From: Radu Sabau <radu.sabau@analog.com>
Date: Wed, 16 Dec 2026 13:08:02 +0200
Subject: [PATCH v3 3/6] iio: imu: adis16475: Use a kfifo buffer for the
 devices with a FIFO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-adis-fifo-v3-3-10f8af60e9f0@analog.com>
References: <20261216-adis-fifo-v3-0-10f8af60e9f0@analog.com>
In-Reply-To: <20261216-adis-fifo-v3-0-10f8af60e9f0@analog.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Radu Sabau <radu.sabau@analog.com>
Cc: linux-iio@vger.kernel.org, linux@analog.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797419282; l=10808;
 i=radu.sabau@analog.com; s=20261001; h=from:subject:message-id;
 bh=faPjMZvP8PgMu/Zu1lzAQXtDiE2afJac36kxoq/s/7Q=;
 b=/sS9yEhmNsB4oieHG4rKFI7OCbo6USMi/r1FTB/dYUooG9xbsZ6Ihc+5/QC7L+qhi9WlZN9Ym
 b2BO2cnlpaFChjev7T1A2T13+2dX4Spq5Y8l8Wka4+oN+7qPPBXYBWt
X-Developer-Key: i=radu.sabau@analog.com; a=ed25519;
 pk=XOZSO/Ut8qfYw7khL8lUF65Pgl+VLihISyS+Iy9jY8c=
X-Endpoint-Received: by B4 Relay for radu.sabau@analog.com/20261001 with auth_id=1094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ADIS1657x variants read their FIFO from a trigger handler, run from
iio_trigger_poll() called in the FIFO interrupt thread, so the capture
depends on the selected trigger.

Switch them to devm_adis_setup_kfifo_buffer(): the FIFO interrupt thread
reads the FIFO and pushes the samples to a kfifo buffer. The interrupt is
enabled once the device FIFO is running and disabled before it is
stopped, which replaces the trigger's set_trigger_state().

trigger/current_trigger is user visible on these devices, so keep it: the
driver registers the trigger itself, only for these variants through
ADIS16475_HAS_LEGACY_TRIGGER, so a device added later does not get it.
The buffer does not use the trigger any more, so writing it has no effect
and other devices cannot select it. A buffer can now also be enabled
without selecting one.

The driver now always needs the buffer support, so select IIO_BUFFER and
IIO_ADIS_LIB_BUFFER without a condition.

Signed-off-by: Radu Sabau <radu.sabau@analog.com>
---
 drivers/iio/imu/Kconfig     |   3 +-
 drivers/iio/imu/adis16475.c | 102 +++++++++++++++++++++++++++++++++-----------
 2 files changed, 80 insertions(+), 25 deletions(-)

diff --git a/drivers/iio/imu/Kconfig b/drivers/iio/imu/Kconfig
index b00acccab061..ad725e75866d 100644
--- a/drivers/iio/imu/Kconfig
+++ b/drivers/iio/imu/Kconfig
@@ -33,7 +33,8 @@ config ADIS16475
 	tristate "Analog Devices ADIS16475 and similar IMU driver"
 	depends on SPI
 	select IIO_ADIS_LIB
-	select IIO_ADIS_LIB_BUFFER if IIO_BUFFER
+	select IIO_ADIS_LIB_BUFFER
+	select IIO_BUFFER
 	help
 	  Say yes here to build support for Analog Devices ADIS16470, ADIS16475,
 	  ADIS16477, ADIS16465, ADIS16467, ADIS16500, ADIS16501, ADIS16505,
diff --git a/drivers/iio/imu/adis16475.c b/drivers/iio/imu/adis16475.c
index 6922ffb48516..d06d2e11afd2 100644
--- a/drivers/iio/imu/adis16475.c
+++ b/drivers/iio/imu/adis16475.c
@@ -15,6 +15,7 @@
 #include <linux/iio/iio.h>
 #include <linux/iio/imu/adis.h>
 #include <linux/iio/sysfs.h>
+#include <linux/iio/trigger.h>
 #include <linux/iio/trigger_consumer.h>
 #include <linux/irq.h>
 #include <linux/lcm.h>
@@ -116,6 +117,7 @@ struct adis16475_chip_info {
 #define ADIS16475_HAS_BURST_DELTA_DATA	BIT(1)
 #define ADIS16475_HAS_TIMESTAMP32	BIT(2)
 #define ADIS16475_NEEDS_BURST_REQUEST	BIT(3)
+#define ADIS16475_HAS_LEGACY_TRIGGER	BIT(4)
 	const long flags;
 	u32 num_channels;
 	u32 gyro_max_val;
@@ -517,9 +519,26 @@ static int adis16475_buffer_postenable(struct iio_dev *indio_dev)
 {
 	struct adis16475 *st = iio_priv(indio_dev);
 	struct adis *adis = &st->adis;
+	int ret;
+
+	ret = adis_update_bits(adis, ADIS16475_REG_FIFO_CTRL,
+			       ADIS16575_FIFO_EN_MASK, (u16)ADIS16575_FIFO_EN(1));
+	if (ret)
+		return ret;
+
+	enable_irq(adis->spi->irq);
 
-	return adis_update_bits(adis, ADIS16475_REG_FIFO_CTRL,
-				ADIS16575_FIFO_EN_MASK, (u16)ADIS16575_FIFO_EN(1));
+	return 0;
+}
+
+static int adis16475_buffer_predisable(struct iio_dev *indio_dev)
+{
+	struct adis16475 *st = iio_priv(indio_dev);
+
+	/* Not under the adis lock: this waits for the IRQ thread, which takes it */
+	disable_irq(st->adis.spi->irq);
+
+	return 0;
 }
 
 static int adis16475_buffer_postdisable(struct iio_dev *indio_dev)
@@ -541,6 +560,7 @@ static int adis16475_buffer_postdisable(struct iio_dev *indio_dev)
 
 static const struct iio_buffer_setup_ops adis16475_buffer_ops = {
 	.postenable = adis16475_buffer_postenable,
+	.predisable = adis16475_buffer_predisable,
 	.postdisable = adis16475_buffer_postdisable,
 };
 
@@ -1336,7 +1356,8 @@ static const struct adis16475_chip_info adis16475_chip_info[] = {
 		.flags = ADIS16475_HAS_BURST32 |
 			 ADIS16475_HAS_BURST_DELTA_DATA |
 			 ADIS16475_NEEDS_BURST_REQUEST |
-			 ADIS16475_HAS_TIMESTAMP32,
+			 ADIS16475_HAS_TIMESTAMP32 |
+			 ADIS16475_HAS_LEGACY_TRIGGER,
 		.adis_data = ADIS16475_DATA(16575, &adis1657x_timeouts,
 					    ADIS16575_BURST32_DATA_TS32,
 					    ADIS16575_BURST_MAX_SPEED, true),
@@ -1359,7 +1380,8 @@ static const struct adis16475_chip_info adis16475_chip_info[] = {
 		.flags = ADIS16475_HAS_BURST32 |
 			 ADIS16475_HAS_BURST_DELTA_DATA |
 			 ADIS16475_NEEDS_BURST_REQUEST |
-			 ADIS16475_HAS_TIMESTAMP32,
+			 ADIS16475_HAS_TIMESTAMP32 |
+			 ADIS16475_HAS_LEGACY_TRIGGER,
 		.adis_data = ADIS16475_DATA(16575, &adis1657x_timeouts,
 					    ADIS16575_BURST32_DATA_TS32,
 					    ADIS16575_BURST_MAX_SPEED, true),
@@ -1382,7 +1404,8 @@ static const struct adis16475_chip_info adis16475_chip_info[] = {
 		.flags = ADIS16475_HAS_BURST32 |
 			 ADIS16475_HAS_BURST_DELTA_DATA |
 			 ADIS16475_NEEDS_BURST_REQUEST |
-			 ADIS16475_HAS_TIMESTAMP32,
+			 ADIS16475_HAS_TIMESTAMP32 |
+			 ADIS16475_HAS_LEGACY_TRIGGER,
 		.adis_data = ADIS16475_DATA(16576, &adis1657x_timeouts,
 					    ADIS16575_BURST32_DATA_TS32,
 					    ADIS16575_BURST_MAX_SPEED, true),
@@ -1405,7 +1428,8 @@ static const struct adis16475_chip_info adis16475_chip_info[] = {
 		.flags = ADIS16475_HAS_BURST32 |
 			 ADIS16475_HAS_BURST_DELTA_DATA |
 			 ADIS16475_NEEDS_BURST_REQUEST |
-			 ADIS16475_HAS_TIMESTAMP32,
+			 ADIS16475_HAS_TIMESTAMP32 |
+			 ADIS16475_HAS_LEGACY_TRIGGER,
 		.adis_data = ADIS16475_DATA(16576, &adis1657x_timeouts,
 					    ADIS16575_BURST32_DATA_TS32,
 					    ADIS16575_BURST_MAX_SPEED, true),
@@ -1428,7 +1452,8 @@ static const struct adis16475_chip_info adis16475_chip_info[] = {
 		.flags = ADIS16475_HAS_BURST32 |
 			 ADIS16475_HAS_BURST_DELTA_DATA |
 			 ADIS16475_NEEDS_BURST_REQUEST |
-			 ADIS16475_HAS_TIMESTAMP32,
+			 ADIS16475_HAS_TIMESTAMP32 |
+			 ADIS16475_HAS_LEGACY_TRIGGER,
 		.adis_data = ADIS16475_DATA(16577, &adis1657x_timeouts,
 					    ADIS16575_BURST32_DATA_TS32,
 					    ADIS16575_BURST_MAX_SPEED, true),
@@ -1451,7 +1476,8 @@ static const struct adis16475_chip_info adis16475_chip_info[] = {
 		.flags = ADIS16475_HAS_BURST32 |
 			 ADIS16475_HAS_BURST_DELTA_DATA |
 			 ADIS16475_NEEDS_BURST_REQUEST |
-			 ADIS16475_HAS_TIMESTAMP32,
+			 ADIS16475_HAS_TIMESTAMP32 |
+			 ADIS16475_HAS_LEGACY_TRIGGER,
 		.adis_data = ADIS16475_DATA(16577, &adis1657x_timeouts,
 					    ADIS16575_BURST32_DATA_TS32,
 					    ADIS16575_BURST_MAX_SPEED, true),
@@ -1708,7 +1734,7 @@ static int adis16575_custom_burst_read(struct iio_dev *indio_dev, u8 burst_req,
 }
 
 /*
- * This handler is meant to be used for devices which support burst readings
+ * This IRQ thread is meant to be used for devices which support burst readings
  * from FIFO (namely devices from adis1657x family).
  * In order to pop the FIFO the 0x68 0x00 FIFO pop burst request has to be sent.
  * If the previous device command was not a FIFO pop burst request, the FIFO pop
@@ -1721,12 +1747,12 @@ static int adis16575_custom_burst_read(struct iio_dev *indio_dev, u8 burst_req,
  * different from a 0x68 0x00 or a 0x00 0x00 burst request, the FIFO data popped
  * previously will be lost.
  */
-static irqreturn_t adis16475_trigger_handler_with_fifo(int irq, void *p)
+static irqreturn_t adis16475_fifo_irq_thread(int irq, void *p)
 {
-	struct iio_poll_func *pf = p;
-	struct iio_dev *indio_dev = pf->indio_dev;
+	struct iio_dev *indio_dev = p;
 	struct adis16475 *st = iio_priv(indio_dev);
 	struct adis *adis = &st->adis;
+	s64 timestamp = iio_get_time_ns(indio_dev);
 	int ret;
 	u16 fifo_cnt, i;
 
@@ -1736,10 +1762,7 @@ static irqreturn_t adis16475_trigger_handler_with_fifo(int irq, void *p)
 	if (ret)
 		goto unlock;
 
-	/*
-	 * If no sample is available, nothing can be read. This can happen if
-	 * a the used trigger has a higher frequency than the selected sample rate.
-	 */
+	/* If no sample is available, nothing can be read. */
 	if (!fifo_cnt)
 		goto unlock;
 
@@ -1748,18 +1771,18 @@ static irqreturn_t adis16475_trigger_handler_with_fifo(int irq, void *p)
 	 * next burst request.
 	 */
 	ret = adis16575_custom_burst_read(indio_dev, adis->data->burst_reg_cmd,
-					  pf->timestamp);
+					  timestamp);
 	if (ret)
 		goto unlock;
 
 	for (i = 0; i < fifo_cnt - 1; i++) {
-		ret = adis16475_push_single_sample(indio_dev, pf->timestamp);
+		ret = adis16475_push_single_sample(indio_dev, timestamp);
 		if (ret)
 			goto unlock;
 	}
 
 	/* FIFO read without popping */
-	ret = adis16575_custom_burst_read(indio_dev, 0, pf->timestamp);
+	ret = adis16575_custom_burst_read(indio_dev, 0, timestamp);
 
 unlock:
 	/*
@@ -1767,7 +1790,6 @@ static irqreturn_t adis16475_trigger_handler_with_fifo(int irq, void *p)
 	 * reading data from registers will impact the FIFO reading.
 	 */
 	adis16475_burst32_check(st);
-	iio_trigger_notify_done(indio_dev->trig);
 
 	return IRQ_HANDLED;
 }
@@ -1935,6 +1957,32 @@ static int adis16475_config_irq_pin(struct adis16475 *st)
 	return 0;
 }
 
+static const struct iio_trigger_ops adis16475_legacy_trigger_ops = {
+	.validate_device = iio_trigger_validate_own_device,
+};
+
+/*
+ * The devices which had a FIFO before they got a kfifo buffer registered a
+ * trigger, and trigger/current_trigger is user visible. Keep it for them. The
+ * trigger is never used to push samples, so writing it is accepted but has no
+ * effect. Devices added later do not get it.
+ */
+static int adis16475_register_legacy_trigger(struct adis16475 *st,
+					     struct iio_dev *indio_dev)
+{
+	struct device *dev = &st->adis.spi->dev;
+
+	st->adis.trig = devm_iio_trigger_alloc(dev, "%s-dev%d", indio_dev->name,
+					       iio_device_id(indio_dev));
+	if (!st->adis.trig)
+		return -ENOMEM;
+
+	st->adis.trig->ops = &adis16475_legacy_trigger_ops;
+	indio_dev->modes |= INDIO_HARDWARE_TRIGGERED;
+
+	return devm_iio_trigger_register(dev, st->adis.trig);
+}
+
 static int adis16475_probe(struct spi_device *spi)
 {
 	struct iio_dev *indio_dev;
@@ -1978,13 +2026,19 @@ static int adis16475_probe(struct spi_device *spi)
 		return ret;
 
 	if (st->adis.data->has_fifo) {
-		ret = devm_adis_setup_buffer_and_trigger_with_attrs(&st->adis, indio_dev,
-								    adis16475_trigger_handler_with_fifo,
-								    &adis16475_buffer_ops,
-								    adis16475_fifo_attributes);
+		ret = devm_adis_setup_kfifo_buffer(&st->adis, indio_dev,
+						   adis16475_fifo_irq_thread,
+						   &adis16475_buffer_ops,
+						   adis16475_fifo_attributes);
 		if (ret)
 			return ret;
 
+		if (st->info->flags & ADIS16475_HAS_LEGACY_TRIGGER) {
+			ret = adis16475_register_legacy_trigger(st, indio_dev);
+			if (ret)
+				return ret;
+		}
+
 		/* Update overflow behavior to always overwrite the oldest sample. */
 		val = ADIS16575_OVERWRITE_OLDEST;
 		ret = adis_update_bits(&st->adis, ADIS16475_REG_FIFO_CTRL,

-- 
2.43.0

