From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:30 +0200
Subject: [PATCH RFC v2 34/55] regulator: qcom_usb_vbus: Support devices
 created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-34-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2219;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=9MqVl2c3vXbuNwbsLh9arGQtKJy/mG8zHvmrpG759bg=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91QuwnOMCBnIp3pfUGB1EmZx9o7SCnHG4f26
 idzdzUjarKJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdUAAKCRCLPIo+Aiko
 1UBHCACJAcEynFvn5V2qZLeFuuhPHJHGeZTLAJOIDvnRPSyst/zc1eY7D+9elfPvBCNa3Pyotmw
 MjGaVh+AsybJhmu0lHE1vARXJircMqbBMGGbbaDgAQVl/HNgIB17KlImBZltUwpm5zze6MtPgrO
 pTQXyUN7cEccFd68gdJ4mFLZwEDwC42OASoMHBw0h1cuSb6era8P0M1GeuwWX6/OsUGnbR8ZvgB
 D7JDPRD5p632KnR15WNnHF4pisjR9IOL5WS2ejdAlmk6pP65i0ubh6EkDnZTYcMUm6tvDIer+ai
 17ozNyw4DOIPRv3wi2asz3Hd9ZNPPBzOiXR8Y0CIuGTLbgD9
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

Acked-by: Mark Brown <broonie@kernel.org>
Reviewed-by: Bryan O'Donoghue <bryan.odonoghue@linaro.org>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/regulator/qcom_usb_vbus-regulator.c | 13 +++++++++++--
 1 file changed, 11 insertions(+), 2 deletions(-)

diff --git a/drivers/regulator/qcom_usb_vbus-regulator.c b/drivers/regulator/qcom_usb_vbus-regulator.c
index 6ead9820d7cc..056d2002ec1b 100644
--- a/drivers/regulator/qcom_usb_vbus-regulator.c
+++ b/drivers/regulator/qcom_usb_vbus-regulator.c
@@ -13,6 +13,8 @@
 #include <linux/regulator/of_regulator.h>
 #include <linux/regmap.h>
 
+#include <soc/qcom/qcom-spmi-pmic.h>
+
 #define CMD_OTG				0x40
 #define OTG_EN				BIT(0)
 #define OTG_CURRENT_LIMIT_CFG		0x52
@@ -136,13 +138,13 @@ static int qcom_usb_vbus_regulator_probe(struct platform_device *pdev)
 	int ret;
 	u32 base;
 
-	ret = of_property_read_u32(dev->of_node, "reg", &base);
+	ret = qcom_pmic_get_base(pdev, 0, &base);
 	if (ret < 0) {
 		dev_err(dev, "no base address found\n");
 		return ret;
 	}
 
-	data = of_device_get_match_data(dev);
+	data = platform_get_match_data(pdev);
 	if (!data)
 		return -EINVAL;
 
@@ -207,7 +209,14 @@ static const struct of_device_id qcom_usb_vbus_regulator_match[] = {
 };
 MODULE_DEVICE_TABLE(of, qcom_usb_vbus_regulator_match);
 
+static const struct platform_device_id qcom_usb_vbus_regulator_id_table[] = {
+	{ .name = "pm8150b-vbus-reg", .driver_data = (kernel_ulong_t)&pm8150b_data },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, qcom_usb_vbus_regulator_id_table);
+
 static struct platform_driver qcom_usb_vbus_regulator_driver = {
+	.id_table = qcom_usb_vbus_regulator_id_table,
 	.driver		= {
 		.name	= "qcom-usb-vbus-regulator",
 		.probe_type = PROBE_PREFER_ASYNCHRONOUS,

-- 
2.47.3

