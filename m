From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:22 +0200
Subject: [PATCH RFC v2 26/55] iio: adc: qcom-spmi-vadc: Support devices
 created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-26-93df25316059@oss.qualcomm.com>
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
 linux-sound@vger.kernel.org, 
 Jonathan Cameron <jonathan.cameron@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2046;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=txpyjPfRM5PwXX00fmPfAEiqmoUB6IKjb9DXXvxrcAM=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91D1uD5BMgiLQlrp5G7cu/TcleuZUFeDWsRt
 PxrsEXeo3qJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdQwAKCRCLPIo+Aiko
 1bLBB/9CqZJPfjvzO2rWySl8/eK7NerqThr64tc7oxNYXPj1e4Lp9YeRR3AyN3Y3shG8OuoHDS5
 JTLfNNVlECXqiSUVreFNfvfRWOmcB2xB2+09eB1mxGLg8a5IFHvvnulzGGjQ1SlXVB1deo8qRax
 1XG00gcXBxPHpz20niPa+1oqeS8hA1u74TLxqOY6lpIBy8wfNK+RsRXXmR3aHtXrJvqCDHEhfj8
 0jRoLop6lXlDQv6WpiQsHHtI3mqwBnEps6EwE6kvXnxcbizSeBdfi8xuwhypESGJ5Q3/rlFLIp1
 d1m2OUKGbBpkUV93QMYuvazrGnSKOMpATKMmqizh3bPEXc7h
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver depends on the device node of the function for the register
base. This prevents it from being used if the function is instantiated by
the PMIC driver, as such a function has no reg or compatible properties.

Use the helper which supports both cases and add a platform device ID
table, so that the driver can be matched and loaded for such devices.

Acked-by: Jonathan Cameron <jonathan.cameron@oss.qualcomm.com>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/iio/adc/qcom-spmi-vadc.c | 12 ++++++++++--
 1 file changed, 10 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/adc/qcom-spmi-vadc.c b/drivers/iio/adc/qcom-spmi-vadc.c
index ea7571c5cedf..37378c99df67 100644
--- a/drivers/iio/adc/qcom-spmi-vadc.c
+++ b/drivers/iio/adc/qcom-spmi-vadc.c
@@ -19,6 +19,8 @@
 #include <linux/slab.h>
 #include <linux/log2.h>
 
+#include <soc/qcom/qcom-spmi-pmic.h>
+
 #include <dt-bindings/iio/qcom,spmi-vadc.h>
 
 /* VADC register and bit definitions */
@@ -873,7 +875,7 @@ static int vadc_probe(struct platform_device *pdev)
 	if (!regmap)
 		return -ENODEV;
 
-	ret = device_property_read_u32(dev, "reg", &reg);
+	ret = qcom_pmic_get_base(pdev, 0, &reg);
 	if (ret < 0)
 		return ret;
 
@@ -934,7 +936,14 @@ static const struct of_device_id vadc_match_table[] = {
 };
 MODULE_DEVICE_TABLE(of, vadc_match_table);
 
+static const struct platform_device_id vadc_id_table[] = {
+	{ .name = "qcom-spmi-vadc" },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, vadc_id_table);
+
 static struct platform_driver vadc_driver = {
+	.id_table = vadc_id_table,
 	.driver = {
 		   .name = "qcom-spmi-vadc",
 		   .of_match_table = vadc_match_table,
@@ -943,7 +952,6 @@ static struct platform_driver vadc_driver = {
 };
 module_platform_driver(vadc_driver);
 
-MODULE_ALIAS("platform:qcom-spmi-vadc");
 MODULE_DESCRIPTION("Qualcomm SPMI PMIC voltage ADC driver");
 MODULE_LICENSE("GPL v2");
 MODULE_AUTHOR("Stanimir Varbanov <svarbanov@mm-sol.com>");

-- 
2.47.3

