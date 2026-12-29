From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:13 +0200
Subject: [PATCH RFC v2 17/55] soc: qcom: pbs: Support devices created by
 the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-17-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1775;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=oUHDbpA1TaOyOeAfY81HRt8Wys5pcNhS26K4okBMpr8=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7bxXbMN27/vnu2k7ntQ7Z5unsiGP43lvYlNxuJTX/7lm
 ZbbXGDSyWjMwsDIxSArpsjiU9AyNWZTctiHHVPrYQaxMoFMYeDiFICJLOVm/8PhoSjDvMGxzvLh
 l4c8rApPOhWYWhhZLjTVnZ7Letkl4r1qxeeXSwxvy06czSzvM/n8V82CJulrXLwGKRVWKQYy/H9
 XyOX1Ht2gKSedt2hJfyhHqUSD995dzu01pp+MAtOn/f56cqfK7aL7T42Sc999WHST6fS/7hIWm7
 Yc29CNR97+DuNZ6lOdFZCZwnKK8e/WdvHzQoHtAVdWhHjlra3S/ZGwLn/hvMK/PO9408zKVftmX
 JK8pnjnnqDaCobVnuczJkbM+6vZWtUq2X9S72XVweWLo6+2JEot/sZ44/+0P1L+SU1/cjsO5W7x
 v3uJ0zvROftcwXRHybVfQvkmuhsbXeKq++MT31Xf/8QGAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver depends on the device node of the function for the register base
and matches only by the compatible. This prevents it from being used if the
function is instantiated by the PMIC driver, as such a function has no reg
or compatible properties.

Use the helper which supports both cases and add a platform device ID
table, so that the driver can be matched and loaded for such devices.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/soc/qcom/qcom-pbs.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)

diff --git a/drivers/soc/qcom/qcom-pbs.c b/drivers/soc/qcom/qcom-pbs.c
index e71c91b551f4..878f1704b148 100644
--- a/drivers/soc/qcom/qcom-pbs.c
+++ b/drivers/soc/qcom/qcom-pbs.c
@@ -13,6 +13,7 @@
 #include <linux/regmap.h>
 #include <linux/spmi.h>
 #include <linux/soc/qcom/qcom-pbs.h>
+#include <soc/qcom/qcom-spmi-pmic.h>
 
 #define PBS_CLIENT_TRIG_CTL		0x42
 #define PBS_CLIENT_SW_TRIG_BIT		BIT(7)
@@ -201,7 +202,7 @@ static int qcom_pbs_probe(struct platform_device *pdev)
 		return -EINVAL;
 	}
 
-	ret = device_property_read_u32(pbs->dev, "reg", &val);
+	ret = qcom_pmic_get_base(pdev, 0, &val);
 	if (ret < 0) {
 		dev_err(pbs->dev, "Couldn't find reg, ret = %d\n", ret);
 		return ret;
@@ -220,7 +221,14 @@ static const struct of_device_id qcom_pbs_match_table[] = {
 };
 MODULE_DEVICE_TABLE(of, qcom_pbs_match_table);
 
+static const struct platform_device_id qcom_pbs_id_table[] = {
+	{ .name = "pmi632-pbs" },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, qcom_pbs_id_table);
+
 static struct platform_driver qcom_pbs_driver = {
+	.id_table = qcom_pbs_id_table,
 	.driver = {
 		.name		= "qcom-pbs",
 		.of_match_table	= qcom_pbs_match_table,

-- 
2.47.3

