From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:26 +0200
Subject: [PATCH RFC 22/48] Input: pm8941-pwrkey - support devices created
 by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-22-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3333;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=qZFS82hoZDjoThBv9GKikPjlioVQW/BPfWbppExmtwI=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIwx95PGlG7cGrtjKNqnZbMthuWFHUTvya360
 jPCQwOISleJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMMQAKCRCLPIo+Aiko
 1VopB/4gxpKe6kJN41IRHcYgh932cHsNWdBQIt9DG7evVWD7lfkpcxPVbxy9simb/ov4xtRjY0r
 sGJw2CExyKlSMPXl73qurMLYckiP4i0pd/beuAUS9DAvY8rX6u83aepUgNyvVu/fQc1AvIr4HoB
 f/k69U82uGucFqd9MJf4lWm3aD4Pzzxjs0hofFXtR/tfK6h2C0ErDLwRAAz/OnWjqkruJMByxMK
 XifoTaSWZ9ZPtuXJ57ldQ5m+hpPcMvcCQ43jBh9tAuQzh1baNVgYXAg1st0Q+eO2ZUclFiLoAB9
 RJy4iuEYp+el5eQigFB5vV+SLDoGtrvoCfmJyPeIEijwsCO2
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
 drivers/input/misc/pm8941-pwrkey.c | 44 ++++++++++++++++++++++++++++----------
 1 file changed, 33 insertions(+), 11 deletions(-)

diff --git a/drivers/input/misc/pm8941-pwrkey.c b/drivers/input/misc/pm8941-pwrkey.c
index 034db0ccc9b3..666760a42450 100644
--- a/drivers/input/misc/pm8941-pwrkey.c
+++ b/drivers/input/misc/pm8941-pwrkey.c
@@ -18,6 +18,8 @@
 #include <linux/reboot.h>
 #include <linux/regmap.h>
 
+#include <soc/qcom/qcom-spmi-pmic.h>
+
 #define PON_REV2			0x01
 
 #define PON_SUBTYPE			0x05
@@ -271,7 +273,7 @@ static int pm8941_pwrkey_probe(struct platform_device *pdev)
 		return -ENOMEM;
 
 	pwrkey->dev = &pdev->dev;
-	pwrkey->data = of_device_get_match_data(&pdev->dev);
+	pwrkey->data = platform_get_match_data(pdev);
 
 	parent = pdev->dev.parent;
 	regmap_node = pdev->dev.of_node;
@@ -290,18 +292,28 @@ static int pm8941_pwrkey_probe(struct platform_device *pdev)
 		}
 	}
 
-	addr = of_get_address(regmap_node, 0, NULL, NULL);
-	if (!addr) {
-		dev_err(&pdev->dev, "reg property missing\n");
-		return -EINVAL;
-	}
-	pwrkey->baseaddr = be32_to_cpup(addr);
+	if (platform_get_resource(pdev, IORESOURCE_REG, 0)) {
+		error = qcom_pmic_get_base(pdev, 0, &pwrkey->baseaddr);
+		if (error)
+			return error;
 
-	if (pwrkey->data->has_pon_pbs) {
 		/* PON_PBS base address is optional */
-		addr = of_get_address(regmap_node, 1, NULL, NULL);
-		if (addr)
-			pwrkey->pon_pbs_baseaddr = be32_to_cpup(addr);
+		if (pwrkey->data->has_pon_pbs)
+			qcom_pmic_get_base(pdev, 1, &pwrkey->pon_pbs_baseaddr);
+	} else {
+		addr = of_get_address(regmap_node, 0, NULL, NULL);
+		if (!addr) {
+			dev_err(&pdev->dev, "reg property missing\n");
+			return -EINVAL;
+		}
+		pwrkey->baseaddr = be32_to_cpup(addr);
+
+		if (pwrkey->data->has_pon_pbs) {
+			/* PON_PBS base address is optional */
+			addr = of_get_address(regmap_node, 1, NULL, NULL);
+			if (addr)
+				pwrkey->pon_pbs_baseaddr = be32_to_cpup(addr);
+		}
 	}
 
 	pwrkey->irq = platform_get_irq(pdev, 0);
@@ -474,7 +486,17 @@ static const struct of_device_id pm8941_pwr_key_id_table[] = {
 };
 MODULE_DEVICE_TABLE(of, pm8941_pwr_key_id_table);
 
+static const struct platform_device_id pm8941_pwrkey_platform_id_table[] = {
+	{ .name = "pm8941-pwrkey", .driver_data = (kernel_ulong_t)&pwrkey_data },
+	{ .name = "pm8941-resin", .driver_data = (kernel_ulong_t)&resin_data },
+	{ .name = "pmk8350-pwrkey", .driver_data = (kernel_ulong_t)&pon_gen3_pwrkey_data },
+	{ .name = "pmk8350-resin", .driver_data = (kernel_ulong_t)&pon_gen3_resin_data },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, pm8941_pwrkey_platform_id_table);
+
 static struct platform_driver pm8941_pwrkey_driver = {
+	.id_table = pm8941_pwrkey_platform_id_table,
 	.probe = pm8941_pwrkey_probe,
 	.remove = pm8941_pwrkey_remove,
 	.driver = {

-- 
2.47.3

