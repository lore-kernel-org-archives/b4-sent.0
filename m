From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:26 +0200
Subject: [PATCH RFC v2 30/55] watchdog: pm8916_wdt: Support devices created
 by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-30-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2556;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=zCBp2za0/z5c1JO5QC87RHMrRQdQyOTtpTrx+j2hAyk=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91J9t1XyUJDfFjjgkAtJrPcVzgAhfmfKyhKe
 IxpeeopLI6JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdSQAKCRCLPIo+Aiko
 1bxeB/47RJ3PO1x3LGa5VcPbbiyRW6rDR1miezmlxmo6MMfZdjig0La6vgMJ2nctlM9YOQ521nJ
 M9sURmBFrQQpEJLWtou7G/QEtIYM9VP8FvifeOfjy4FtEMMuxcEAPRYNm2fDy5gvBuSm9gnBcKK
 vAE8fp4SzAJxVWepPcfUS74Gjw4fJHDw9cahZGPOZPFUaHSR9N1vOyp7GZs3Ppk77AfqnHRD/yF
 INHSX/7agBiU+2A8FNrzimocJUr0dms8nipf2WSROg9ieWAz8HdXbRDVQXLYl9L3kwTReHMYhRH
 DQcsGzUwDZ+6X1y+Kw8JstWLouNUPz2kg3Q1V+X5TWOa5JX8
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver expects its device to be a child of the PON one and gets the
register base from the device node of the latter. This prevents it from
being used if the watchdog is instantiated by the PMIC driver, as it is
then a direct child of the PMIC and there is no PON device node.

Use the resources of the device if there are any and add a platform
device ID table, so that the driver can be matched and loaded for such
devices.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/watchdog/pm8916_wdt.c | 21 +++++++++++++++++++--
 1 file changed, 19 insertions(+), 2 deletions(-)

diff --git a/drivers/watchdog/pm8916_wdt.c b/drivers/watchdog/pm8916_wdt.c
index 16778c67d429..cf13440df0ca 100644
--- a/drivers/watchdog/pm8916_wdt.c
+++ b/drivers/watchdog/pm8916_wdt.c
@@ -9,6 +9,8 @@
 #include <linux/regmap.h>
 #include <linux/watchdog.h>
 
+#include <soc/qcom/qcom-spmi-pmic.h>
+
 #define PON_POFF_REASON1		0x0c
 #define PON_POFF_REASON1_PMIC_WD	BIT(2)
 #define PON_POFF_REASON2		0x0d
@@ -157,14 +159,22 @@ static int pm8916_wdt_probe(struct platform_device *pdev)
 	 * of the pm8916 mfd device. We want access to the pm8916 registers.
 	 * Retrieve regmap from pm8916 (parent->parent) and base address
 	 * from pm8916-pon (pon).
+	 * If the device is created by the pm8916 mfd driver, it is a direct
+	 * child of the latter and has the base address in its resources.
 	 */
-	wdt->regmap = dev_get_regmap(parent->parent, NULL);
+	if (platform_get_resource(pdev, IORESOURCE_REG, 0)) {
+		wdt->regmap = dev_get_regmap(parent, NULL);
+		err = qcom_pmic_get_base(pdev, 0, &wdt->baseaddr);
+	} else {
+		wdt->regmap = dev_get_regmap(parent->parent, NULL);
+		err = device_property_read_u32(parent, "reg", &wdt->baseaddr);
+	}
+
 	if (!wdt->regmap) {
 		dev_err(dev, "failed to locate regmap\n");
 		return -ENODEV;
 	}
 
-	err = device_property_read_u32(parent, "reg", &wdt->baseaddr);
 	if (err) {
 		dev_err(dev, "failed to get pm8916-pon address\n");
 		return err;
@@ -262,7 +272,14 @@ static const struct of_device_id pm8916_wdt_id_table[] = {
 };
 MODULE_DEVICE_TABLE(of, pm8916_wdt_id_table);
 
+static const struct platform_device_id pm8916_wdt_platform_id_table[] = {
+	{ .name = "pm8916-wdt" },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, pm8916_wdt_platform_id_table);
+
 static struct platform_driver pm8916_wdt_driver = {
+	.id_table = pm8916_wdt_platform_id_table,
 	.probe = pm8916_wdt_probe,
 	.driver = {
 		.name = "pm8916-wdt",

-- 
2.47.3

