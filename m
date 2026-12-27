From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:18 +0200
Subject: [PATCH RFC 14/48] thermal: qcom: temp-alarm: Support devices
 created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-14-b3488aad9392@oss.qualcomm.com>
References: <20261227-b4-spmi-pmic-flat-v1-0-b3488aad9392@oss.qualcomm.com>
In-Reply-To: <20261227-b4-spmi-pmic-flat-v1-0-b3488aad9392@oss.qualcomm.com>
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Pavel Machek <pavel@kernel.org>, Griffin Kroah-Hartman <griffin@kroah.com>, 
 Bjorn Andersson <andersson@kernel.org>, Dmitry Baryshkov <lumag@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Saravana Kannan <saravanak@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Srinivas Kandagatla <srini@kernel.org>, Amit Kucheria <amitk@kernel.org>, 
 Thara Gopinath <thara.gopinath@gmail.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Bartosz Golaszewski <brgl@kernel.org>, 
 Linus Walleij <linusw@kernel.org>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Sebastian Reichel <sre@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Nam Tran <trannamatk@gmail.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-leds@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 mfd@lists.linux.dev, driver-core@lists.linux.dev, linux-pm@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-iio@vger.kernel.org, 
 linux-rtc@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-watchdog@vger.kernel.org, linux-usb@vger.kernel.org, 
 linux-sound@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4047;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=Aprblhi8jrR1b4u+9zA6LV/R2C1rGaSfrB/RSbVKMq4=;
 b=kA0DAAoBizyKPgIpKNUByyZiAGswjCnI31vyQBaLlnFGlyESHWn67i+o8TnrNYiPMmyMoXeND
 okBMwQAAQoAHRYhBExwhJVcsmNW8LiVf4s8ij4CKSjVBQJrMIwpAAoJEIs8ij4CKSjV+eIH/jC5
 BOAH69DZvdHUYUHM8tnw8kgmAJ0T+PDIQVP0qImwsMTu/9cqpyMcY3z3ZHe9OKeNy7M/TYmsWpY
 FFB2txhijf1/g23HqM9IaIkEceTHDhga1fLeLlnj8vrf99ZkjcLrwjC+qcUsBw2q8yf4oKYQZO1
 C0Pt3LwViewzE4HpjcLsT6zF96P4ZXr/yS+4hPYXMv+H3pjJol7BlyQEQAusN9zKbcc/zptiDqM
 nOEBv37hns5NbhmsqA4InMqPzDHa8ApmwtjAFux/bXmEkEeKsAvf+VGxjT6VTLDSJt78bQcClts
 gcAovdG7qRqEiaQ8Pi5qRUrvt2z/PgXS0tOVFHc=
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver depends on the device node of the function for the register
base and the interrupt. This prevents it from being used by the PMICs
which describe all their functions with a single device node, like
PM8008. The temperature alarm is created by the PMIC driver there and
has neither reg nor compatible properties.

Get the base from the platform device resource if there is one and
replace the module alias with a platform device ID table.

There is also nothing to specify the trigger type of the interrupt for
such devices, in which case it is enabled without selecting any of the
edges and never fires. Use both edges by default, as most of the device
trees do. The type specified in the device tree still has a priority.

The interrupt is named after the device node, which now can be the PMIC
itself. Use a fixed name, matching the node name required by the
bindings.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/thermal/qcom/qcom-spmi-temp-alarm.c | 35 ++++++++++++++++++++---------
 1 file changed, 24 insertions(+), 11 deletions(-)

diff --git a/drivers/thermal/qcom/qcom-spmi-temp-alarm.c b/drivers/thermal/qcom/qcom-spmi-temp-alarm.c
index 9fb63fa36fa7..4b047587fe30 100644
--- a/drivers/thermal/qcom/qcom-spmi-temp-alarm.c
+++ b/drivers/thermal/qcom/qcom-spmi-temp-alarm.c
@@ -10,6 +10,7 @@
 #include <linux/err.h>
 #include <linux/iio/consumer.h>
 #include <linux/interrupt.h>
+#include <linux/irq.h>
 #include <linux/module.h>
 #include <linux/of.h>
 #include <linux/platform_device.h>
@@ -758,13 +759,12 @@ static int qpnp_tm_init(struct qpnp_tm_chip *chip)
 static int qpnp_tm_probe(struct platform_device *pdev)
 {
 	struct qpnp_tm_chip *chip;
-	struct device_node *node;
+	struct resource *res;
 	u8 type, subtype, dig_major, dig_minor;
-	u32 res, dig_revision;
+	unsigned long irq_flags = IRQF_ONESHOT;
+	u32 dig_revision;
 	int ret, irq;
 
-	node = pdev->dev.of_node;
-
 	chip = devm_kzalloc_obj(&pdev->dev, *chip);
 	if (!chip)
 		return -ENOMEM;
@@ -777,9 +777,14 @@ static int qpnp_tm_probe(struct platform_device *pdev)
 	if (!chip->map)
 		return -ENXIO;
 
-	ret = of_property_read_u32(node, "reg", &res);
-	if (ret < 0)
-		return ret;
+	res = platform_get_resource(pdev, IORESOURCE_REG, 0);
+	if (res) {
+		chip->base = res->start;
+	} else {
+		ret = of_property_read_u32(pdev->dev.of_node, "reg", &chip->base);
+		if (ret < 0)
+			return ret;
+	}
 
 	irq = platform_get_irq(pdev, 0);
 	if (irq < 0)
@@ -794,8 +799,6 @@ static int qpnp_tm_probe(struct platform_device *pdev)
 			return ret;
 	}
 
-	chip->base = res;
-
 	ret = qpnp_tm_read(chip, QPNP_TM_REG_TYPE, &type);
 	if (ret < 0)
 		return dev_err_probe(&pdev->dev, ret,
@@ -876,8 +879,12 @@ static int qpnp_tm_probe(struct platform_device *pdev)
 
 	devm_thermal_add_hwmon_sysfs(&pdev->dev, chip->tz_dev);
 
+	/* MFD cells do not specify the trigger type */
+	if (irq_get_trigger_type(irq) == IRQ_TYPE_NONE)
+		irq_flags |= IRQF_TRIGGER_RISING | IRQF_TRIGGER_FALLING;
+
 	ret = devm_request_threaded_irq(&pdev->dev, irq, NULL, qpnp_tm_isr,
-					IRQF_ONESHOT, node->name, chip);
+					irq_flags, "temp-alarm", chip);
 	if (ret < 0)
 		return ret;
 
@@ -892,7 +899,14 @@ static const struct of_device_id qpnp_tm_match_table[] = {
 };
 MODULE_DEVICE_TABLE(of, qpnp_tm_match_table);
 
+static const struct platform_device_id qpnp_tm_id_table[] = {
+	{ .name = "spmi-temp-alarm" },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, qpnp_tm_id_table);
+
 static struct platform_driver qpnp_tm_driver = {
+	.id_table = qpnp_tm_id_table,
 	.driver = {
 		.name = "spmi-temp-alarm",
 		.of_match_table = qpnp_tm_match_table,
@@ -901,7 +915,6 @@ static struct platform_driver qpnp_tm_driver = {
 };
 module_platform_driver(qpnp_tm_driver);
 
-MODULE_ALIAS("platform:spmi-temp-alarm");
 MODULE_DESCRIPTION("QPNP PMIC Temperature Alarm driver");
 MODULE_LICENSE("GPL v2");
 MODULE_IMPORT_NS("IIO_CONSUMER");

-- 
2.47.3

