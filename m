From: Rodrigo Alencar <rodrigo.alencar@analog.com>
Date: Mon, 21 Dec 2026 10:16:00 +0000
Subject: [PATCH v2 05/11] iio: frequency: admv1355: add suspend and resume
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-admv1355-driver-v2-5-c8e081967204@analog.com>
References: <20261221-admv1355-driver-v2-0-c8e081967204@analog.com>
In-Reply-To: <20261221-admv1355-driver-v2-0-c8e081967204@analog.com>
To: George Mois <george.mois@analog.com>, linux-iio@vger.kernel.org, 
 linux@analog.com, devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org
Cc: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797848167; l=3029;
 i=rodrigo.alencar@analog.com; s=default; h=from:subject:message-id;
 bh=nG0uenOlephYa/nn36IFRMEK7PsMAN7rhMP7YFAuSC0=;
 b=uvS5aegIf2V2QbMK/oZoUVOG0ukK/HF5tErPATAQ4anhYTnfcnI2isucZ8QKSfz/guJ2VpkpD
 AeL8WkZi+uSCF3IjiLgH6gLWaAcjhr4MlvY4+54fpB605TdWV+sx9Kz
X-Developer-Key: i=rodrigo.alencar@analog.com; a=ed25519;
 pk=ULeHbgU/OYh/PG/4anHDfLgldFItQHAhOktYRVLMFRo=
X-Endpoint-Received: by B4 Relay for rodrigo.alencar@analog.com/default with auth_id=561
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Disable the chip on system suspend, by setting CEN low and the CHIP_PD
power-down bit, and enable it again on resume. The supplies stay on, so
the register contents are retained and nothing needs to be restored.

The SPI power-down bit is used in addition to CEN, so the chip is also
disabled on boards where CEN is not driven by a GPIO.

Signed-off-by: Rodrigo Alencar <rodrigo.alencar@analog.com>
---
 drivers/iio/frequency/admv1355.c | 46 ++++++++++++++++++++++++++++++++++++++++
 1 file changed, 46 insertions(+)

diff --git a/drivers/iio/frequency/admv1355.c b/drivers/iio/frequency/admv1355.c
index 35b01db4c473..52c6a13e1a0d 100644
--- a/drivers/iio/frequency/admv1355.c
+++ b/drivers/iio/frequency/admv1355.c
@@ -26,6 +26,7 @@
 #include <linux/module.h>
 #include <linux/mutex.h>
 #include <linux/notifier.h>
+#include <linux/pm.h>
 #include <linux/regmap.h>
 #include <linux/regulator/consumer.h>
 #include <linux/spi/spi.h>
@@ -61,6 +62,7 @@
 #define   ADMV1355_TEMP_SENSOR_PD_MSK		BIT(7)
 #define   ADMV1355_ADC_REF_PD_MSK		BIT(3)
 #define   ADMV1355_RF_HS_PD_MSK			BIT(1)
+#define   ADMV1355_CHIP_PD_MSK			BIT(0)
 
 #define ADMV1355_REG_FILTER_LUT_EN		0x202
 #define ADMV1355_REG_FILTER_LOAD_EN		0x208
@@ -1444,6 +1446,7 @@ static int admv1355_probe(struct spi_device *spi)
 
 	st = iio_priv(indio_dev);
 	st->spi = spi;
+	spi_set_drvdata(spi, indio_dev);
 	st->half_duplex = spi->mode & SPI_3WIRE ||
 			  spi->controller->flags & SPI_CONTROLLER_HALF_DUPLEX;
 
@@ -1554,6 +1557,48 @@ static int admv1355_probe(struct spi_device *spi)
 	return devm_iio_device_register(dev, indio_dev);
 }
 
+/*
+ * Disable the chip while keeping the supplies on, so the register contents
+ * are retained across suspend.
+ */
+static int admv1355_suspend(struct device *dev)
+{
+	struct admv1355_state *st = iio_priv(dev_get_drvdata(dev));
+	int ret;
+
+	guard(mutex)(&st->lock);
+
+	gpiod_set_value_cansleep(st->enable_gpio, 0);
+
+	ret = regmap_set_bits(st->regmap, ADMV1355_REG_POWER_DOWN,
+			      ADMV1355_CHIP_PD_MSK);
+	/* A failed suspend leaves the device running */
+	if (ret)
+		gpiod_set_value_cansleep(st->enable_gpio, 1);
+
+	return ret;
+}
+
+static int admv1355_resume(struct device *dev)
+{
+	struct admv1355_state *st = iio_priv(dev_get_drvdata(dev));
+	int ret;
+
+	guard(mutex)(&st->lock);
+
+	ret = regmap_clear_bits(st->regmap, ADMV1355_REG_POWER_DOWN,
+				ADMV1355_CHIP_PD_MSK);
+	if (ret)
+		return ret;
+
+	gpiod_set_value_cansleep(st->enable_gpio, 1);
+
+	return 0;
+}
+
+static DEFINE_SIMPLE_DEV_PM_OPS(admv1355_pm_ops, admv1355_suspend,
+				admv1355_resume);
+
 static const struct spi_device_id admv1355_id[] = {
 	{ .name = "admv1355" },
 	{ }
@@ -1570,6 +1615,7 @@ static struct spi_driver admv1355_driver = {
 	.driver = {
 		.name = "admv1355",
 		.of_match_table = admv1355_of_match,
+		.pm = pm_sleep_ptr(&admv1355_pm_ops),
 	},
 	.probe = admv1355_probe,
 	.id_table = admv1355_id,

-- 
2.43.0

