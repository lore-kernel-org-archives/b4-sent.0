From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:15 +0200
Subject: [PATCH RFC v2 19/55] thermal: qcom: temp-alarm: Support devices
 created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-19-93df25316059@oss.qualcomm.com>
References: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
In-Reply-To: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4109;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=UxUExNMZsDYWhoMLKglo1gJfuPFZK+6Vgi1eSg+NNH8=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM905cmfxsPS3M/2510rZwjv4+Aql9r9fvLjIa
 WPy4HvTCuyJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdOQAKCRCLPIo+Aiko
 1esmB/9pVdAIRVj23oWxp4WaF5YUebHXvsNBx77+KQcaLOfXBWtErb45jxJN5dgWzKrXq89EMc1
 cL+2THFjSHjSeOMCjj4IADFSSQ9Y9IotfsXb/zWvj3pO34N7vOYtGc5kk/Yk5uob+74Ju+QJdeb
 14D5kOqsqzthnMeTwRbgrMCldO1p/qpKU1fskeAQgyIQTaqm2//9s9VE3IRy4kWooT3wrxg4rpH
 0H0WKHZaP9e3Bnc6e+CqAWezkNJ3wEXT8ijmbBMTZVvrFIbJS9FefRcsO7cxzQtBtGdQM8Eiahj
 +XBUYkG4Ue8RE+whTHTNRCKeg3aSwY7667Xk2WzBsqpMmx/L
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver depends on the device node of the function for the register
base and the interrupt. This prevents it from being used by the PMICs
which describe all their functions with a single device node, like
PM8008. The temperature alarm is created by the PMIC driver there and
has neither reg nor compatible properties.

Use the helper which gets the base from the platform device resource if
there is one, and replace the module alias with a platform device ID
table.

The interrupt is named after the device node, which now can be the PMIC
itself. Use a fixed name, matching the node name required by the
bindings.

PM8008 is an I2C device, so let the driver be built without SPMI if the
PM8008 driver is enabled. The driver uses the regmap of its parent and
doesn't need REGMAP_SPMI.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/thermal/qcom/Kconfig                |  4 ++--
 drivers/thermal/qcom/qcom-spmi-temp-alarm.c | 21 ++++++++++++---------
 2 files changed, 14 insertions(+), 11 deletions(-)

diff --git a/drivers/thermal/qcom/Kconfig b/drivers/thermal/qcom/Kconfig
index 2b9a7bd164bb..926ed12ad6f2 100644
--- a/drivers/thermal/qcom/Kconfig
+++ b/drivers/thermal/qcom/Kconfig
@@ -47,8 +47,8 @@ config QCOM_SPMI_ADC_TM5_GEN3
 
 config QCOM_SPMI_TEMP_ALARM
 	tristate "Qualcomm SPMI PMIC Temperature Alarm"
-	depends on OF && SPMI && IIO
-	select REGMAP_SPMI
+	depends on OF && IIO
+	depends on SPMI || MFD_QCOM_PM8008
 	help
 	  This enables a thermal sysfs driver for Qualcomm plug-and-play (QPNP)
 	  PMIC devices. It shows up in sysfs as a thermal sensor with multiple
diff --git a/drivers/thermal/qcom/qcom-spmi-temp-alarm.c b/drivers/thermal/qcom/qcom-spmi-temp-alarm.c
index 9fb63fa36fa7..556656d7f8a8 100644
--- a/drivers/thermal/qcom/qcom-spmi-temp-alarm.c
+++ b/drivers/thermal/qcom/qcom-spmi-temp-alarm.c
@@ -16,6 +16,8 @@
 #include <linux/regmap.h>
 #include <linux/thermal.h>
 
+#include <soc/qcom/qcom-spmi-pmic.h>
+
 #include "../thermal_hwmon.h"
 
 #define QPNP_TM_REG_DIG_MINOR		0x00
@@ -758,13 +760,10 @@ static int qpnp_tm_init(struct qpnp_tm_chip *chip)
 static int qpnp_tm_probe(struct platform_device *pdev)
 {
 	struct qpnp_tm_chip *chip;
-	struct device_node *node;
 	u8 type, subtype, dig_major, dig_minor;
-	u32 res, dig_revision;
+	u32 dig_revision;
 	int ret, irq;
 
-	node = pdev->dev.of_node;
-
 	chip = devm_kzalloc_obj(&pdev->dev, *chip);
 	if (!chip)
 		return -ENOMEM;
@@ -777,7 +776,7 @@ static int qpnp_tm_probe(struct platform_device *pdev)
 	if (!chip->map)
 		return -ENXIO;
 
-	ret = of_property_read_u32(node, "reg", &res);
+	ret = qcom_pmic_get_base(pdev, 0, &chip->base);
 	if (ret < 0)
 		return ret;
 
@@ -794,8 +793,6 @@ static int qpnp_tm_probe(struct platform_device *pdev)
 			return ret;
 	}
 
-	chip->base = res;
-
 	ret = qpnp_tm_read(chip, QPNP_TM_REG_TYPE, &type);
 	if (ret < 0)
 		return dev_err_probe(&pdev->dev, ret,
@@ -877,7 +874,7 @@ static int qpnp_tm_probe(struct platform_device *pdev)
 	devm_thermal_add_hwmon_sysfs(&pdev->dev, chip->tz_dev);
 
 	ret = devm_request_threaded_irq(&pdev->dev, irq, NULL, qpnp_tm_isr,
-					IRQF_ONESHOT, node->name, chip);
+					IRQF_ONESHOT, "temp-alarm", chip);
 	if (ret < 0)
 		return ret;
 
@@ -892,7 +889,14 @@ static const struct of_device_id qpnp_tm_match_table[] = {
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
@@ -901,7 +905,6 @@ static struct platform_driver qpnp_tm_driver = {
 };
 module_platform_driver(qpnp_tm_driver);
 
-MODULE_ALIAS("platform:spmi-temp-alarm");
 MODULE_DESCRIPTION("QPNP PMIC Temperature Alarm driver");
 MODULE_LICENSE("GPL v2");
 MODULE_IMPORT_NS("IIO_CONSUMER");

-- 
2.47.3

