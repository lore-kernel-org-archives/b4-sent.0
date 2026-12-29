From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:32 +0200
Subject: [PATCH RFC v2 36/55] ASoC: codecs: msm8916-wcd-analog: Support
 devices created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-36-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1970;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=vSleoLz25TceV6GwGNdnFzduLVGKinoqgmHteQissuI=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91TEs39my1EirFI3w9ZkOMB+7dHymCbThP65
 LBy4DU/ju2JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdUwAKCRCLPIo+Aiko
 1dTjCACNdycZcYxD+JrphTeYpSon3tGdcHeC1qBfkZCBzMO/bDzKPaaqA2K2yrp9Zvu/LR3eO1i
 52uAsQ5qtGF3jRnWCYfAwC0ISVdjd2xkPRXQIKUdSwyttIXeXJWR8fv7Ye8KGEmS7yL7YshoU67
 uDOQSSxUuyPImtYED4w7MVwkNLLNbqcSW5rkTgEegm5pd2hPOWNW0LPReT+/0EwnWX3NrbDDfUK
 leoLDt5CKQvKrdrSg7lclDyXaeBtAnfm1rYv0RCks4J0lg6di9BQGB/dKrE1IW6HbSQ0I50iYik
 dmk2tkSltaOe+UvcqERwrkRN2F5XRR9mSXqsqPIP+UP3+0ND
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver gets the initial register values from the OF match data. This
prevents it from being used if the codec is instantiated by the PMIC
driver, as such a device has no compatible property.

Use the helper which supports both cases and add a platform device ID
table, so that the driver can be matched and loaded for such devices.

Acked-by: Mark Brown <broonie@kernel.org>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 sound/soc/codecs/msm8916-wcd-analog.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/sound/soc/codecs/msm8916-wcd-analog.c b/sound/soc/codecs/msm8916-wcd-analog.c
index b7ce8e9447de..b771f80bea21 100644
--- a/sound/soc/codecs/msm8916-wcd-analog.c
+++ b/sound/soc/codecs/msm8916-wcd-analog.c
@@ -862,7 +862,7 @@ static int pm8916_wcd_analog_probe(struct snd_soc_component *component)
 	snd_soc_component_write(component, CDC_D_PERPH_RESET_CTL4, 0x01);
 	snd_soc_component_write(component, CDC_A_PERPH_RESET_CTL4, 0x01);
 
-	wcd_reg_init_data = of_device_get_match_data(component->dev);
+	wcd_reg_init_data = platform_get_match_data(to_platform_device(component->dev));
 
 	for (reg = 0; reg < wcd_reg_init_data->seq_size; reg++)
 		snd_soc_component_write(component, wcd_reg_init_data->seq[reg].reg,
@@ -1397,7 +1397,14 @@ static const struct of_device_id pm8916_wcd_analog_spmi_match_table[] = {
 
 MODULE_DEVICE_TABLE(of, pm8916_wcd_analog_spmi_match_table);
 
+static const struct platform_device_id pm8916_wcd_analog_spmi_id_table[] = {
+	{ .name = "pm8916-wcd-analog-codec", .driver_data = (kernel_ulong_t)&pm8916_data },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, pm8916_wcd_analog_spmi_id_table);
+
 static struct platform_driver pm8916_wcd_analog_spmi_driver = {
+	.id_table = pm8916_wcd_analog_spmi_id_table,
 	.driver = {
 		   .name = "qcom,pm8916-wcd-spmi-codec",
 		   .of_match_table = pm8916_wcd_analog_spmi_match_table,

-- 
2.47.3

