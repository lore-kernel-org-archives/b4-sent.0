From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:28:54 +0000
Subject: [PATCH v2 6/6] power: supply: max17042_battery: Write the
 io-channel temperature to the gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261224-b4-max17042-v2-6-56e1d576995b@enser.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082930; l=4167;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=7TlHNLcHH4+b8LC0NDcof/HyMsr7zCAKACwnrLiHQac=;
 b=u6VvuYADXXgY6uejfLet46JukK5F/k+3b/skUvcPt6aYc9L0W1zOgOs2HHlXtzRdAdU7DwzFx
 bXtMu21/eiUB5HX/j5UZg61vV3A9+kSfW1hXdKMfH10O8moc38kdC+9
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When CONFIG.TEX is set, the gauge does not measure temperature. It uses
whatever the host wrote to its Temp register for the TALRT_Th alerts,
which temp_alert_min and temp_alert_max program, and for ModelGauge's
temperature compensation. With the previous patch the driver reports
the battery temperature from an io-channel, but nothing writes it to
the gauge, so the alerts and the compensation still work from a stale
value.

When the temperature comes from an io-channel and TEX is set, write
each reading to Temp: on every temperature read, at probe, on resume,
and every 20 s from a deferrable work item in between. TEX is checked
on each write, as a power-on reset of the gauge restores CONFIG's
default.

Suggested-by: André Draszik <andre.draszik@linaro.org>
Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/power/supply/max17042_battery.c | 45 +++++++++++++++++++++++++++++++++
 1 file changed, 45 insertions(+)

diff --git a/drivers/power/supply/max17042_battery.c b/drivers/power/supply/max17042_battery.c
index 339f2b32f3cf..5fb313c36293 100644
--- a/drivers/power/supply/max17042_battery.c
+++ b/drivers/power/supply/max17042_battery.c
@@ -73,6 +73,10 @@
 #define MAX17055_DNR_POLL_US		10000
 #define MAX17055_DNR_TIMEOUT_US		2000000
 #define MAX17055_INIT_RETRY_DELAY_MS	10000
+/* CONFIG.TEX: the gauge takes its temperature from the host */
+#define MAX17042_CONFIG_TEX		BIT(8)
+/* How often the io-channel temperature is written to the gauge */
+#define MAX17042_TEMP_WRITE_MS		20000
 #define MAX17055_REFRESH_POLL_US		10000
 #define MAX17055_REFRESH_TIMEOUT_US	1000000
 
@@ -97,6 +101,7 @@ struct max17042_chip {
 	int    temp_min;	/* in tenths of degree Celsius */
 	int    temp_max;	/* in tenths of degree Celsius */
 	struct iio_channel *temp_chan;	/* battery thermistor on an external ADC */
+	struct delayed_work temp_work;	/* writes temp_chan's reading to the gauge */
 };
 
 static enum power_supply_property max17042_battery_props[] = {
@@ -144,6 +149,15 @@ static int max17042_get_temperature(struct max17042_chip *chip, int *temp)
 
 		/* millidegree Celsius to tenths of a degree */
 		*temp /= 100;
+
+		/*
+		 * With CONFIG.TEX set, the gauge uses its Temp register, which
+		 * only the host writes, for the TALRT_Th alerts and for its
+		 * temperature compensation. 1/256 degree Celsius per LSB.
+		 */
+		if (regmap_test_bits(map, MAX17042_CONFIG, MAX17042_CONFIG_TEX) > 0)
+			regmap_write(map, MAX17042_TEMP,
+				     (u16)DIV_ROUND_CLOSEST(*temp * 256, 10));
 		return 0;
 	}
 
@@ -157,6 +171,25 @@ static int max17042_get_temperature(struct max17042_chip *chip, int *temp)
 	return 0;
 }
 
+static void max17042_temp_worker(struct work_struct *work)
+{
+	struct max17042_chip *chip = container_of(to_delayed_work(work),
+						  struct max17042_chip, temp_work);
+	int temp;
+
+	/* The read writes the temperature to the gauge */
+	max17042_get_temperature(chip, &temp);
+	queue_delayed_work(system_freezable_wq, &chip->temp_work,
+			   msecs_to_jiffies(MAX17042_TEMP_WRITE_MS));
+}
+
+static void max17042_cancel_temp_work(void *data)
+{
+	struct max17042_chip *chip = data;
+
+	cancel_delayed_work_sync(&chip->temp_work);
+}
+
 static int max17042_get_status(struct max17042_chip *chip, int *status)
 {
 	int ret, charge_full, charge_now;
@@ -1591,6 +1624,15 @@ static int max17042_probe(struct i2c_client *client, struct device *dev, int irq
 
 	chip->irq = irq;
 
+	if (chip->temp_chan) {
+		INIT_DEFERRABLE_WORK(&chip->temp_work, max17042_temp_worker);
+		ret = devm_add_action_or_reset(dev, max17042_cancel_temp_work,
+					       chip);
+		if (ret)
+			return ret;
+		queue_delayed_work(system_freezable_wq, &chip->temp_work, 0);
+	}
+
 	ret = regmap_read(chip->regmap, MAX17042_STATUS, &val);
 	if (ret)
 		return dev_err_probe(dev, ret, "failed to read status\n");
@@ -1679,6 +1721,9 @@ static int max17042_resume(struct device *dev)
 		max17042_enable_soc_alerts(chip);
 	}
 
+	if (chip->temp_chan)
+		mod_delayed_work(system_freezable_wq, &chip->temp_work, 0);
+
 	return 0;
 }
 

-- 
2.56.1

