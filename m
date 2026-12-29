From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:24 +0200
Subject: [PATCH RFC v2 28/55] power: reset: qcom-pon: Support devices
 created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-28-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2568;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=s2Pr5WvPswMisHE9ER9WTB9DwhmFfCQD7/AyNCypCwE=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91GTr6duO1vvnRg5QKvCM+sKy/s//6Rq0vAp
 9pm5eu4bJKJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdRgAKCRCLPIo+Aiko
 1dZmB/9FY3NKjdVctQgSHMX0vA04kUXmnDeR/4xT+yZZrDcq8yMo6KAXjECbLVwlzE4NwEejFSL
 qOh438Xdt3KigZe0o7ZFrA2XAefQzZ7V6AwvCUvIXg8D1iEjBpU7rCY9xKdeNqh7ZHJ0kx4M55G
 77rCDRtuSnFHOFnCwFb2vh0CMRbATKFyfaiJPL3yitDBK9rjpfxHNp/3ascThNm+nE1CIQAJqZb
 3JL3u9av7AHeIODdbNp6DnJKHTmKakXaDGnRsObTtG4D3xsoopByKNjcL80g0A3wRnR72ucty/g
 7XFa1IYFnye5yFrb6IZvQLVOu3tl3Yic12dR6cjWfT/ST2Im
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

The device node might be shared with the PMIC, so don't try to populate
its children in this case. The PMIC driver creates power key devices.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/power/reset/qcom-pon.c | 16 ++++++++++++++--
 1 file changed, 14 insertions(+), 2 deletions(-)

diff --git a/drivers/power/reset/qcom-pon.c b/drivers/power/reset/qcom-pon.c
index 112d1bcefedf..600d08a9f6b5 100644
--- a/drivers/power/reset/qcom-pon.c
+++ b/drivers/power/reset/qcom-pon.c
@@ -12,6 +12,7 @@
 #include <linux/reboot-mode.h>
 #include <linux/regmap.h>
 #include <linux/spmi.h>
+#include <soc/qcom/qcom-spmi-pmic.h>
 
 #define PON_SOFT_RB_SPARE		0x8f
 
@@ -73,7 +74,7 @@ static int qcom_pon_probe(struct platform_device *pdev)
 	if (IS_ERR(sub_sdev))
 		return PTR_ERR(sub_sdev);
 
-	error = device_property_read_u32(dev, "reg", &qcom_pon_regmap_config.reg_base);
+	error = qcom_pmic_get_base(pdev, 0, &qcom_pon_regmap_config.reg_base);
 	if (error)
 		return error;
 
@@ -81,7 +82,7 @@ static int qcom_pon_probe(struct platform_device *pdev)
 	if (IS_ERR(pon->regmap))
 		return PTR_ERR(pon->regmap);
 
-	reason_shift = (long)of_device_get_match_data(&pdev->dev);
+	reason_shift = (long)platform_get_match_data(pdev);
 
 	if (reason_shift != NO_REASON_SHIFT) {
 		pon->reboot_mode.dev = &pdev->dev;
@@ -96,6 +97,9 @@ static int qcom_pon_probe(struct platform_device *pdev)
 
 	platform_set_drvdata(pdev, pon);
 
+	if (dev_of_node_reused(dev))
+		return 0;
+
 	return devm_of_platform_populate(&pdev->dev);
 }
 
@@ -109,7 +113,15 @@ static const struct of_device_id qcom_pon_id_table[] = {
 };
 MODULE_DEVICE_TABLE(of, qcom_pon_id_table);
 
+static const struct platform_device_id qcom_pon_platform_id_table[] = {
+	{ .name = "pm8916-pon", .driver_data = GEN1_REASON_SHIFT },
+	{ .name = "pm8998-pon", .driver_data = GEN2_REASON_SHIFT },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, qcom_pon_platform_id_table);
+
 static struct platform_driver qcom_pon_driver = {
+	.id_table = qcom_pon_platform_id_table,
 	.probe = qcom_pon_probe,
 	.driver = {
 		.name = "qcom-pon",

-- 
2.47.3

