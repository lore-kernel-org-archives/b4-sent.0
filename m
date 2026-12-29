From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:18 +0200
Subject: [PATCH RFC v2 22/55] pinctrl: qcom: spmi-gpio: Support devices
 created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-22-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2821;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=MSc86oOm2wYUXvUvHTIx4pAF+1mMlTnb6817/O0tkYQ=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM909FkFzRbiIwlHYFYhKfUxtv0/1ZXAi0am7f
 bvwwymUnMuJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdPQAKCRCLPIo+Aiko
 1X0oCACh5BJUcjxtURaM8jsz2leVx9pECqc2I7xHePpJwLcfyn4zuLIP315cHnqA/fMRETDa9mj
 /cZ6tv8vidG05Wa+qQ2rmNwZbQbOFlNqKcteQED4/tviS7rSCLpELJglzGZc9lZ9Hj4j2LqWiPK
 DhVIse4sjD3a61jYc4fr1SqNn33mAux3vs6O1cbqeYf+hg+XkK5caHJo3d6ct1Hc1Q5gH3Uyf45
 ZYwijuA+KyRh/+0imLe5x36XNLgeBn+N8CtweQQ3+OKejaHX3JDyDd9xa1nD/RdJWGT6r29rzax
 wDIs9M9aGfEtPp8axSb1ya0gvi8THT456HZfKr0JZlTL5nFh
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver depends on the device node of the function for the register
base and the match data. This prevents it from being used if the
function is instantiated by the PMIC driver, as such a function has no
reg or compatible properties.

Use the helpers which support both cases and add a platform device ID
table, so that the driver can be matched and loaded for such devices.
With an ID table the platform bus no longer matches the devices by the
driver name, so drop the platform:qcom-spmi-gpio alias.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pinctrl/qcom/pinctrl-spmi-gpio.c | 23 ++++++++++++++++++++---
 1 file changed, 20 insertions(+), 3 deletions(-)

diff --git a/drivers/pinctrl/qcom/pinctrl-spmi-gpio.c b/drivers/pinctrl/qcom/pinctrl-spmi-gpio.c
index 7c4266efaa27..b4ed6fe2232d 100644
--- a/drivers/pinctrl/qcom/pinctrl-spmi-gpio.c
+++ b/drivers/pinctrl/qcom/pinctrl-spmi-gpio.c
@@ -23,6 +23,8 @@
 
 #include <dt-bindings/pinctrl/qcom,pmic-gpio.h>
 
+#include <soc/qcom/qcom-spmi-pmic.h>
+
 #include "../core.h"
 #include "../pinctrl-utils.h"
 
@@ -1110,13 +1112,13 @@ static int pmic_gpio_probe(struct platform_device *pdev)
 	int ret, npins, i;
 	u32 reg;
 
-	ret = of_property_read_u32(dev->of_node, "reg", &reg);
+	ret = qcom_pmic_get_base(pdev, 0, &reg);
 	if (ret < 0) {
 		dev_err(dev, "missing base address");
 		return ret;
 	}
 
-	npins = (uintptr_t) device_get_match_data(&pdev->dev);
+	npins = (uintptr_t)platform_get_match_data(pdev);
 
 	state = devm_kzalloc_obj(dev, *state);
 	if (!state)
@@ -1321,7 +1323,23 @@ static const struct of_device_id pmic_gpio_of_match[] = {
 
 MODULE_DEVICE_TABLE(of, pmic_gpio_of_match);
 
+static const struct platform_device_id pmic_gpio_id_table[] = {
+	{ .name = "pm6125-gpio", .driver_data = 9 },
+	{ .name = "pm7250b-gpio", .driver_data = 12 },
+	{ .name = "pm7325-gpio", .driver_data = 10 },
+	{ .name = "pm8150-gpio", .driver_data = 10 },
+	{ .name = "pm8150b-gpio", .driver_data = 12 },
+	{ .name = "pm8150c-gpio", .driver_data = 12 },
+	{ .name = "pm8150l-gpio", .driver_data = 12 },
+	{ .name = "pm8350c-gpio", .driver_data = 9 },
+	{ .name = "pmi632-gpio", .driver_data = 8 },
+	{ .name = "pmk8350-gpio", .driver_data = 4 },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, pmic_gpio_id_table);
+
 static struct platform_driver pmic_gpio_driver = {
+	.id_table = pmic_gpio_id_table,
 	.driver = {
 		   .name = "qcom-spmi-gpio",
 		   .of_match_table = pmic_gpio_of_match,
@@ -1334,5 +1352,4 @@ module_platform_driver(pmic_gpio_driver);
 
 MODULE_AUTHOR("Ivan T. Ivanov <iivanov@mm-sol.com>");
 MODULE_DESCRIPTION("Qualcomm SPMI PMIC GPIO pin control driver");
-MODULE_ALIAS("platform:qcom-spmi-gpio");
 MODULE_LICENSE("GPL v2");

-- 
2.47.3

