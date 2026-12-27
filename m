From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:42 +0200
Subject: [PATCH RFC 38/48] mfd: qcom-spmi-pmic: Describe PM8350C functions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-38-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1541;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=V4LFxMdSTm9G2jnYleKnbaO+a+GkZeVb3iyA4/5avss=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIxAbbD3r52uPo11ztuJBLPn8RHKnHUu3Vm/n
 4JNjOD/N2GJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMQAAKCRCLPIo+Aiko
 1aCfB/9ps6aO8VeFtaY5u7ejgOHb6KZaqksYGCu4gywqoAMHYKunL0c3pGypi9FZ2OgIjePBToA
 pn6fjPySMFdKl5JKsBVrKi/d1qjs7LUQx6C9FWRTDoAfw6IEHTxU3s+ZR2Bc+MF5dMe2wDReYyF
 UhqVhBts+7S61EGUnZdcEZ1KjFW6KSbBKR7ZTZ4cA2sT8CwjJXQM5JwdKPR/KPLYMU8ZAQ/q12q
 NyaNkS7yCqHvfdXwcySFAtvWbOCTyQh0jq9dmdRY7QBVOAx+ER/Di2JXqNnhLihBa+bug42OlK8
 LOSz6rgDpO7Z8rMFarydjHVHhGQ6RG6dzRU4jZNtImlqJrb3
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

RB3 Gen 2 can't use the new bindings for PM8350C, since the driver has no
description of its functions.

Add one, covering the GPIOs, the temperature alarm and the LPG. The flash
LED controller is not covered yet.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/mfd/qcom-spmi-pmic.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/mfd/qcom-spmi-pmic.c b/drivers/mfd/qcom-spmi-pmic.c
index db28d3815a23..f75af16bd746 100644
--- a/drivers/mfd/qcom-spmi-pmic.c
+++ b/drivers/mfd/qcom-spmi-pmic.c
@@ -275,6 +275,15 @@ static const struct pmic_spmi_cell pm8150l_cells[] = {
 	PMIC_CELL_LPG("pm8150l-lpg"),
 };
 
+static const struct pmic_spmi_cell pm8350c_cells[] = {
+	PMIC_CELL_GPIO_BASE("pm8350c-gpio", 0x8800),
+	PMIC_CELL_TEMP_ALARM_A00,
+	{
+		.name = "pm8350c-pwm",
+		.node = "pwm",
+	},
+};
+
 static const struct pmic_spmi_cell pm8916_cells[] = {
 	PMIC_CELL_GPIO("pm8916-gpio"),
 	PMIC_CELL_TEMP_ALARM,
@@ -337,6 +346,7 @@ static const struct of_device_id pmic_spmi_id_table[] = {
 	{ .compatible = "qcom,pm8150c", .data = PMIC_CELLS(2, pm8150c_cells) },
 	{ .compatible = "qcom,pm8150l", .data = PMIC_CELLS(2, pm8150l_cells) },
 	{ .compatible = "qcom,pm8226", .data = N_USIDS(2) },
+	{ .compatible = "qcom,pm8350c", .data = PMIC_CELLS(1, pm8350c_cells) },
 	{ .compatible = "qcom,pm8841", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8901", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8909", .data = N_USIDS(2) },

-- 
2.47.3

