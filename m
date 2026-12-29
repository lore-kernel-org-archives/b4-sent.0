From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:23 +0200
Subject: [PATCH RFC v2 27/55] rtc: pm8xxx: Support devices created by the
 PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-27-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2178;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=78uzlh4LgtATs2gkWueZOZmknx/V6ELoSRxvF8WDiCs=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91FKufSwrfztN3HwGaU3gSDsiZqMjstkiTC4
 RUtj4ZD25qJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdRQAKCRCLPIo+Aiko
 1awMB/9MV1W8wv/RA/k5v1h2fXJzhcE2Kxu5i6Q4qwWuojcC/EeLLwkMn9V378QIVNfJKHwVFu1
 Xr72vO6AILxbVROTO9NwRh4h3x6EujAxWKj2v4eOQRSX+CSZeAk2Rld5GCwUZjg7fw3cjrPSRbt
 TuJc8m3BSF+wL19mtJYcHmnzdIFya8+XdppO+XiI3zVAXoETejPAD78p1gvVG2IoVB3a7mcz8cN
 Z3hX4F8DGtcYHyeFJk8dF4Mth204KIR2avFyyxEeYAGZsTp56k3sW3pzNG6BqJDed2n413idsI1
 vCvhJqa2EEjQ2I3kg9iA/dAyH3EfkUQrQOMTNqThDz3R52Hr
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
 drivers/rtc/rtc-pm8xxx.c | 16 ++++++++++++----
 1 file changed, 12 insertions(+), 4 deletions(-)

diff --git a/drivers/rtc/rtc-pm8xxx.c b/drivers/rtc/rtc-pm8xxx.c
index 40b6b62116dc..38b0e19993d8 100644
--- a/drivers/rtc/rtc-pm8xxx.c
+++ b/drivers/rtc/rtc-pm8xxx.c
@@ -561,6 +561,13 @@ static const struct of_device_id pm8xxx_id_table[] = {
 };
 MODULE_DEVICE_TABLE(of, pm8xxx_id_table);
 
+static const struct platform_device_id pm8xxx_platform_id_table[] = {
+	{ .name = "pm8941-rtc", .driver_data = (kernel_ulong_t)&pm8941_regs },
+	{ .name = "pmk8350-rtc", .driver_data = (kernel_ulong_t)&pmk8350_regs },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, pm8xxx_platform_id_table);
+
 static int pm8xxx_rtc_probe_offset(struct pm8xxx_rtc *rtc_dd)
 {
 	int rc;
@@ -594,19 +601,19 @@ static int pm8xxx_rtc_probe_offset(struct pm8xxx_rtc *rtc_dd)
 
 static int pm8xxx_rtc_probe(struct platform_device *pdev)
 {
-	const struct of_device_id *match;
+	const struct pm8xxx_rtc_regs *regs;
 	struct pm8xxx_rtc *rtc_dd;
 	int rc;
 
-	match = of_match_node(pm8xxx_id_table, pdev->dev.of_node);
-	if (!match)
+	regs = platform_get_match_data(pdev);
+	if (!regs)
 		return -ENXIO;
 
 	rtc_dd = devm_kzalloc_obj(&pdev->dev, *rtc_dd);
 	if (rtc_dd == NULL)
 		return -ENOMEM;
 
-	rtc_dd->regs = match->data;
+	rtc_dd->regs = regs;
 	rtc_dd->dev = &pdev->dev;
 
 	rtc_dd->regmap = dev_get_regmap(pdev->dev.parent, NULL);
@@ -673,6 +680,7 @@ static void pm8xxx_shutdown(struct platform_device *pdev)
 }
 
 static struct platform_driver pm8xxx_rtc_driver = {
+	.id_table = pm8xxx_platform_id_table,
 	.probe		= pm8xxx_rtc_probe,
 	.shutdown	= pm8xxx_shutdown,
 	.driver	= {

-- 
2.47.3

