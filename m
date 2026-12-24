From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:28:53 +0000
Subject: [PATCH v2 5/6] power: supply: max17042_battery: Read the
 temperature from an io-channel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-max17042-v2-5-56e1d576995b@enser.io>
References: <20261224-b4-max17042-v2-0-56e1d576995b@enser.io>
In-Reply-To: <20261224-b4-max17042-v2-0-56e1d576995b@enser.io>
To: Sebastian Reichel <sre@kernel.org>
Cc: Hans de Goede <hansg@kernel.org>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Sebastian Krzyszkowiak <sebastian.krzyszkowiak@puri.sm>, 
 Purism Kernel Team <kernel@puri.sm>, Rob Herring <robh@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 =?utf-8?q?Andr=C3=A9_Draszik?= <andre.draszik@linaro.org>, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082930; l=3911;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=I0L9iR/n2A/r6Ckr4YeSVRv1mBE+DiEwSiJT1BCnftg=;
 b=EQrplrICalBmQUdJW0nmoogfHZlqDz/74lSIkYk0HLLgFXbiUUwSvUm8gGJ6yeKAj67omjPmf
 2edAL0Es5GYAYEexLkBworvdNA2ylyFtMMD7DBXWYesdWDyvXwURxMX
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the gauge's CONFIG.TEX bit is set, the gauge does not measure
temperature, and its Temp register holds whatever the host last wrote.
The driver still reports that value as the battery temperature and uses
it for the maxim,cold-temp and maxim,over-heat-temp health checks.

On a Samsung Galaxy Tab S7+ (MAX77705 gauge, CONFIG 0x0314 with TEX set,
thermistor on AMUX_THM1 of the PM8150L), the driver reported a constant
18.2 C through six minutes of CPU load that took the PMIC temperature
sensors from 25 to 49 C, and through the three minutes of cooling after.

With TEX set, the gauge also compares its Temp register against the
TALRT_Th alert thresholds, which temp_alert_min and temp_alert_max
program, and uses it for ModelGauge's temperature compensation. This
patch changes only what the driver reports; the next one writes the
reading back to the gauge.

When the device tree names a "temp" io-channel, report the battery
temperature from it. Without one, devm_iio_channel_get() returns -ENODEV
and nothing changes. The IIO consumer API has no stubs, so the
io-channel code is built only with CONFIG_IIO.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/power/supply/Kconfig            |  1 +
 drivers/power/supply/max17042_battery.c | 25 +++++++++++++++++++++++++
 2 files changed, 26 insertions(+)

diff --git a/drivers/power/supply/Kconfig b/drivers/power/supply/Kconfig
index 4e2e862f8a49..c26fe33598a4 100644
--- a/drivers/power/supply/Kconfig
+++ b/drivers/power/supply/Kconfig
@@ -481,6 +481,7 @@ config BATTERY_MAX17040
 config BATTERY_MAX17042
 	tristate "Maxim MAX17042/17047/17050/8997/8966 family Fuel Gauge"
 	depends on I2C
+	depends on IIO || !IIO
 	select REGMAP_I2C
 	help
 	  MAX17042 is fuel-gauge systems for lithium-ion (Li+) batteries
diff --git a/drivers/power/supply/max17042_battery.c b/drivers/power/supply/max17042_battery.c
index 6c7f53dc31fc..339f2b32f3cf 100644
--- a/drivers/power/supply/max17042_battery.c
+++ b/drivers/power/supply/max17042_battery.c
@@ -14,6 +14,7 @@
 #include <linux/module.h>
 #include <linux/slab.h>
 #include <linux/i2c.h>
+#include <linux/iio/consumer.h>
 #include <linux/delay.h>
 #include <linux/interrupt.h>
 #include <linux/math.h>
@@ -95,6 +96,7 @@ struct max17042_chip {
 	int    vmax;	/* in millivolts */
 	int    temp_min;	/* in tenths of degree Celsius */
 	int    temp_max;	/* in tenths of degree Celsius */
+	struct iio_channel *temp_chan;	/* battery thermistor on an external ADC */
 };
 
 static enum power_supply_property max17042_battery_props[] = {
@@ -135,6 +137,16 @@ static int max17042_get_temperature(struct max17042_chip *chip, int *temp)
 	u32 data;
 	struct regmap *map = chip->regmap;
 
+	if (IS_ENABLED(CONFIG_IIO) && chip->temp_chan) {
+		ret = iio_read_channel_processed(chip->temp_chan, temp);
+		if (ret < 0)
+			return ret;
+
+		/* millidegree Celsius to tenths of a degree */
+		*temp /= 100;
+		return 0;
+	}
+
 	ret = regmap_read(map, MAX17042_TEMP, &data);
 	if (ret < 0)
 		return ret;
@@ -1497,6 +1509,18 @@ static int max17042_probe(struct i2c_client *client, struct device *dev, int irq
 		use_default_config = true;
 	}
 
+	/* The IIO consumer API has no stubs */
+	if (IS_ENABLED(CONFIG_IIO)) {
+		chip->temp_chan = devm_iio_channel_get(dev, "temp");
+		if (IS_ERR(chip->temp_chan)) {
+			ret = PTR_ERR(chip->temp_chan);
+			if (ret != -ENODEV)
+				return dev_err_probe(dev, ret,
+						     "failed to get the temp io-channel\n");
+			chip->temp_chan = NULL;
+		}
+	}
+
 	dev_set_drvdata(dev, chip);
 	psy_cfg.drv_data = chip;
 	psy_cfg.fwnode = dev_fwnode(dev);
@@ -1770,3 +1794,4 @@ module_exit(max17042_exit);
 MODULE_AUTHOR("MyungJoo Ham <myungjoo.ham@samsung.com>");
 MODULE_DESCRIPTION("MAX17042 Fuel Gauge");
 MODULE_LICENSE("GPL");
+MODULE_IMPORT_NS("IIO_CONSUMER");

-- 
2.56.1

