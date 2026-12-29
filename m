From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:27 +0200
Subject: [PATCH RFC v2 31/55] leds: rgb: leds-qcom-lpg: Support devices
 created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-31-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1873;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=IrD70q61yN2AbJhoaWeIrQQ2a0HAwfHwaFO5cfwMC+g=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91LD/8C8fu9DvPSi2fv37FJpzl+G2ff2Si8Q
 Jo26JA7UIeJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdSwAKCRCLPIo+Aiko
 1d6fB/0eNM1bmTsXEtUG8GldJLYihD7oA1TyinA+wEYAebs8CdfVyNrVew1Bh3uv8dHS8FDWqzx
 99dXfCVIY0skqZ2AbTGj/HB1vAk/vCnDNzwp7rE45PKBHB54fGiCzzb15yEc4Ymvs2vNeImioXk
 apz3E3CRXqW6B718WrG+7akqnOwQUPUGsCQedWAoByyerUzj7nQ0/+64PCX4jjkTXBwaLk2Wia8
 fehozBuUODlNNMuTsoDY17WUlpDf8vslva8PQcRJOPyqOxrwTpGhlMR9WOfxTIrHs3wou+66bMg
 NV9FcQz/Rbreoj1fPj/ozbNcHGe2/YDNnR44l37CgOuqjm++
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver depends on the device node of the function for the match
data. This prevents it from being used if the function is instantiated
by the PMIC driver, as such a function has no reg or compatible
properties.

Use platform_get_match_data(), which supports both cases, and add a
platform device ID table, so that the driver can be matched and loaded
for such devices.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/leds/rgb/leds-qcom-lpg.c | 14 +++++++++++++-
 1 file changed, 13 insertions(+), 1 deletion(-)

diff --git a/drivers/leds/rgb/leds-qcom-lpg.c b/drivers/leds/rgb/leds-qcom-lpg.c
index 98e39e03b9a1..ee49418f97c3 100644
--- a/drivers/leds/rgb/leds-qcom-lpg.c
+++ b/drivers/leds/rgb/leds-qcom-lpg.c
@@ -1605,7 +1605,7 @@ static int lpg_probe(struct platform_device *pdev)
 	int ret;
 	int i;
 
-	data = of_device_get_match_data(&pdev->dev);
+	data = platform_get_match_data(pdev);
 	if (!data)
 		return -EINVAL;
 
@@ -1841,7 +1841,19 @@ static const struct of_device_id lpg_of_table[] = {
 };
 MODULE_DEVICE_TABLE(of, lpg_of_table);
 
+static const struct platform_device_id lpg_id_table[] = {
+	{ .name = "pm8150b-lpg", .driver_data = (kernel_ulong_t)&pm8150b_lpg_data },
+	{ .name = "pm8150c-lpg", .driver_data = (kernel_ulong_t)&pm8150l_lpg_data },
+	{ .name = "pm8150l-lpg", .driver_data = (kernel_ulong_t)&pm8150l_lpg_data },
+	{ .name = "pm8350c-pwm", .driver_data = (kernel_ulong_t)&pm8350c_pwm_data },
+	{ .name = "pm8916-pwm", .driver_data = (kernel_ulong_t)&pm8916_pwm_data },
+	{ .name = "pmi632-lpg", .driver_data = (kernel_ulong_t)&pmi632_lpg_data },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, lpg_id_table);
+
 static struct platform_driver lpg_driver = {
+	.id_table = lpg_id_table,
 	.probe = lpg_probe,
 	.driver = {
 		.name = "qcom-spmi-lpg",

-- 
2.47.3

