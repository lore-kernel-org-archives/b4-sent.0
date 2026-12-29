From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:31 +0200
Subject: [PATCH RFC v2 35/55] usb: typec: qcom-pmic-typec: Support devices
 created by the PMIC driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-35-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2720;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=RMXOedHKDOtwnMNlcRcxlEN3JVh4e53ae5oeYoU2w3Y=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91SmVzOBH6F2zh8fg7kf+eZI7+x7cEsLOaDM
 cib62Gr+yuJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdUgAKCRCLPIo+Aiko
 1cG+B/4xCWTzirEQ/s5ctEtE4FeiPHAH2LCPhP3qlfyldt10CC1BYuthi5X0U5TuXIW9xSf7ZDD
 rtyYS95dJyM6OIJG2L0vREnKs3gGN7pMPDsyn7E4MU3NBXJPk1oJuYxuSq3REcTGkO36+1rRN7a
 kuccRePfDWVPPBDGdyFz+vukfoMUxWRMBW+ESuo+oHVemZn0tY3NXBMhFHpibYCgzM+5qop442o
 EwACrdAZL78yar7ZYE5+IsCc6Y3u1P5Q88ufRzY25kQPk7uyf3lVQ1oh+gf+opT02c6b1MfRexE
 xdXgdetkgb5mzx2OMBqkQdMl5++7QX8r+ZDR2gHwLfeQGP0z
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

Reviewed-by: Bryan O'Donoghue <bryan.odonoghue@linaro.org>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/tcpm/qcom/qcom_pmic_typec.c | 17 +++++++++++++----
 1 file changed, 13 insertions(+), 4 deletions(-)

diff --git a/drivers/usb/typec/tcpm/qcom/qcom_pmic_typec.c b/drivers/usb/typec/tcpm/qcom/qcom_pmic_typec.c
index 58d1e6aae637..7ca2d5fecaf2 100644
--- a/drivers/usb/typec/tcpm/qcom/qcom_pmic_typec.c
+++ b/drivers/usb/typec/tcpm/qcom/qcom_pmic_typec.c
@@ -14,6 +14,8 @@
 
 #include <drm/bridge/aux-bridge.h>
 
+#include <soc/qcom/qcom-spmi-pmic.h>
+
 #include "qcom_pmic_typec.h"
 #include "qcom_pmic_typec_pdphy.h"
 #include "qcom_pmic_typec_port.h"
@@ -32,14 +34,13 @@ static int qcom_pmic_typec_probe(struct platform_device *pdev)
 {
 	struct pmic_typec *tcpm;
 	struct device *dev = &pdev->dev;
-	struct device_node *np = dev->of_node;
 	const struct pmic_typec_resources *res;
 	struct regmap *regmap;
 	struct auxiliary_device *bridge_dev;
 	u32 base;
 	int ret;
 
-	res = of_device_get_match_data(dev);
+	res = platform_get_match_data(pdev);
 	if (!res)
 		return -ENODEV;
 
@@ -56,7 +57,7 @@ static int qcom_pmic_typec_probe(struct platform_device *pdev)
 		return -ENODEV;
 	}
 
-	ret = of_property_read_u32_index(np, "reg", 0, &base);
+	ret = qcom_pmic_get_base(pdev, 0, &base);
 	if (ret)
 		return ret;
 
@@ -66,7 +67,7 @@ static int qcom_pmic_typec_probe(struct platform_device *pdev)
 		return ret;
 
 	if (res->pdphy_res) {
-		ret = of_property_read_u32_index(np, "reg", 1, &base);
+		ret = qcom_pmic_get_base(pdev, 1, &base);
 		if (ret)
 			return ret;
 
@@ -151,7 +152,15 @@ static const struct of_device_id qcom_pmic_typec_table[] = {
 };
 MODULE_DEVICE_TABLE(of, qcom_pmic_typec_table);
 
+static const struct platform_device_id qcom_pmic_typec_id_table[] = {
+	{ .name = "pm8150b-typec", .driver_data = (kernel_ulong_t)&pm8150b_typec_res },
+	{ .name = "pmi632-typec", .driver_data = (kernel_ulong_t)&pmi632_typec_res },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, qcom_pmic_typec_id_table);
+
 static struct platform_driver qcom_pmic_typec_driver = {
+	.id_table = qcom_pmic_typec_id_table,
 	.driver = {
 		.name = "qcom,pmic-typec",
 		.of_match_table = qcom_pmic_typec_table,

-- 
2.47.3

