From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:19 +0200
Subject: [PATCH RFC 15/48] thermal: qcom: adc-tm5: Support devices created
 by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-15-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2171;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=oVntUr5fZpy2s4WrOJF903FmOqIET/C+lDAqxkVTpXQ=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIwqPwY/GdHbmc4D5D24QqrkUyvme8mqxB0oV
 tAP6vGgFxqJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMKgAKCRCLPIo+Aiko
 1bWPB/sEWLyWr3qgLR0bs08xbluc7mzQBSzED70aMVJrCW89geyv1AOLdVFTceMXoFmb89tGtfn
 5dPUiBKymdxWRx+mtKdbv2sgnE2YlPNMEQyfprfo5EUXypFhN4mXiTBBUqQVVu1BtH2WvUHSCmx
 tATdEMPqrBtE1tdLoYjzRfZaTew/PONqCxhQCzKE6s5DgMwzgTTMCImcuFfvBTCDsemr+iJSPfS
 RQ0qQC5j5ITxcI6NtUDU3MlYdp+K422LlNvLa9yAooS3CYwfyhMENzoDuuy0aqkz6jiLDyX3xuM
 Uhze24WofVFLRDr/J9u7fz72gbmgSw9NO5PLqjZeDRA5pbt0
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

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/thermal/qcom/qcom-spmi-adc-tm5.c | 17 +++++++++++++++--
 1 file changed, 15 insertions(+), 2 deletions(-)

diff --git a/drivers/thermal/qcom/qcom-spmi-adc-tm5.c b/drivers/thermal/qcom/qcom-spmi-adc-tm5.c
index 12d30affcc5d..939c4fbc2546 100644
--- a/drivers/thermal/qcom/qcom-spmi-adc-tm5.c
+++ b/drivers/thermal/qcom/qcom-spmi-adc-tm5.c
@@ -20,6 +20,8 @@
 
 #include <linux/unaligned.h>
 
+#include <soc/qcom/qcom-spmi-pmic.h>
+
 #include "../thermal_hwmon.h"
 
 /*
@@ -950,7 +952,7 @@ static int adc_tm5_get_dt_data(struct adc_tm5_chip *adc_tm, struct device_node *
 
 	channels = adc_tm->channels;
 
-	adc_tm->data = of_device_get_match_data(dev);
+	adc_tm->data = platform_get_match_data(to_platform_device(dev));
 	if (!adc_tm->data)
 		adc_tm->data = &adc_tm5_data_pmic;
 
@@ -1002,7 +1004,7 @@ static int adc_tm5_probe(struct platform_device *pdev)
 	if (!regmap)
 		return -ENODEV;
 
-	ret = of_property_read_u32(node, "reg", &reg);
+	ret = qcom_pmic_get_base(pdev, 0, &reg);
 	if (ret)
 		return ret;
 
@@ -1055,7 +1057,18 @@ static const struct of_device_id adc_tm5_match_table[] = {
 };
 MODULE_DEVICE_TABLE(of, adc_tm5_match_table);
 
+static const struct platform_device_id adc_tm5_id_table[] = {
+	{ .name = "qcom-spmi-adc-tm5", .driver_data = (kernel_ulong_t)&adc_tm5_data_pmic },
+	{
+		.name = "qcom-spmi-adc-tm5-gen2",
+		.driver_data = (kernel_ulong_t)&adc_tm5_gen2_data_pmic,
+	},
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, adc_tm5_id_table);
+
 static struct platform_driver adc_tm5_driver = {
+	.id_table = adc_tm5_id_table,
 	.driver = {
 		.name = "qcom-spmi-adc-tm5",
 		.of_match_table = adc_tm5_match_table,

-- 
2.47.3

