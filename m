From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:39 +0200
Subject: [PATCH RFC 35/48] mfd: qcom-spmi-pmic: Describe PM8916 functions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-35-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2630;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=o54eMWv5t8AJKHsfvW2w/ScFkLG8ns5RCtaMF0ZdR08=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIw9Zj6N3i1ZRSiKCz1M5j/uyRo53b1j8kITY
 0cAEo8M9jiJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMPQAKCRCLPIo+Aiko
 1RPqB/9RQqOzcAJwvl59BMISTVdKwSLdyVuwvV4yuXdaZTDqLE1Izn1h+N/hOHcbWkFr9EK/v3w
 EJNRMa/m3H5+e8hFoNdOcFSZI9KjNkSweX9GkcpIiYq8k2EoHU3a+uMGThj5FrJz/iRXjgj65Uk
 ZZDslr1VkeJVSzkaf9M9RjX1Hr21dmZQ5+fErkB3nSDx1aOm66lEmnl7xclshKW9MtIujFzNpZx
 gaBfS+hnC17KmUUIvUlla5E08HGqXBAoRT1E1AeLDXa8wsNIBxFx0mkvOmCG8VyazjQ8vJ0pyXR
 Q+pL65+RoAzluqa4ZJTLhc0rFYJhTym9JAwKqKTkv+gkIb3B
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PM8916 is only supported if each of its functions has a device node, with
register offsets and interrupts being listed in the device tree.

Describe the functions of PM8916, so that they can be created for the
PMIC described by a single device node. The RTC and the watchdog need no
board data, so register them unless they are disabled in the device tree.
Charger, BMS, USB detection and vibrator are not supported yet, boards
using them have to stay with the existing description.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/mfd/qcom-spmi-pmic.c | 39 ++++++++++++++++++++++++++++++++++++++-
 1 file changed, 38 insertions(+), 1 deletion(-)

diff --git a/drivers/mfd/qcom-spmi-pmic.c b/drivers/mfd/qcom-spmi-pmic.c
index 0093eb9434c6..83533707434b 100644
--- a/drivers/mfd/qcom-spmi-pmic.c
+++ b/drivers/mfd/qcom-spmi-pmic.c
@@ -251,6 +251,43 @@ static const struct pmic_spmi_cell pm8150l_cells[] = {
 	PMIC_CELL_LPG("pm8150l-lpg"),
 };
 
+static const struct pmic_spmi_cell pm8916_cells[] = {
+	PMIC_CELL_GPIO("pm8916-gpio"),
+	PMIC_CELL_TEMP_ALARM,
+	PMIC_CELL_PON("pm8916-pon"),
+	PMIC_CELL_PWRKEY,
+	PMIC_CELL_RESIN,
+	PMIC_CELL_RTC(IRQ_TYPE_EDGE_RISING),
+	{
+		.name = "pm8916-wdt",
+		.node = "watchdog",
+		.optional = true,
+		.reg = { 0x800 },
+		PMIC_IRQS(PMIC_IRQ(0x8, 6, IRQ_TYPE_EDGE_RISING)),
+	}, {
+		.name = "qcom-spmi-vadc",
+		.node = "adc",
+		.reg = { 0x3100 },
+		PMIC_IRQS(PMIC_IRQ(0x31, 0, IRQ_TYPE_EDGE_RISING)),
+	}, {
+		.name = "pm8916-mpp",
+		.node = "mpps",
+		.reg = { 0xa000 },
+	},
+	PMIC_CELL_LPG("pm8916-pwm"),
+	{
+		.name = "pm8916-wcd-analog-codec",
+		.node = "audio-codec",
+		.usid = 1,
+		.reg = { 0xf000, 0xf100 },
+		PMIC_IRQS(
+			PMIC_IRQ_NAMED("mbhc_but_rel_det", 0xf0, 4, IRQ_TYPE_NONE),
+			PMIC_IRQ_NAMED("mbhc_but_press_det", 0xf0, 5, IRQ_TYPE_NONE),
+			PMIC_IRQ_NAMED("mbhc_switch_int", 0xf0, 7, IRQ_TYPE_NONE),
+		),
+	},
+};
+
 #define N_USIDS(n)							\
 	(&(const struct pmic_spmi_data) { .num_usids = (n) })
 
@@ -277,7 +314,7 @@ static const struct of_device_id pmic_spmi_id_table[] = {
 	{ .compatible = "qcom,pm8841", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8901", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8909", .data = N_USIDS(2) },
-	{ .compatible = "qcom,pm8916", .data = N_USIDS(2) },
+	{ .compatible = "qcom,pm8916", .data = PMIC_CELLS(2, pm8916_cells) },
 	{ .compatible = "qcom,pm8937", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8941", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8950", .data = N_USIDS(2) },

-- 
2.47.3

