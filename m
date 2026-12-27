From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:45 +0200
Subject: [PATCH RFC 41/48] mfd: qcom-spmi-pmic: Describe PMI632 functions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-41-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1972;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=I+lFch2SZbDa2pr9PjcIHKLB9gxsau0eHXWoWwUkRvo=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIxDTI+vjPO9+H9IWXEQQyXYXjyJGNXH529nT
 cg9vfDZc/qJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMQwAKCRCLPIo+Aiko
 1f2XB/9Uof3SZLAq1IUvB7qacn5XwvyhMOywBNal8EYnZlnKXdYr4H0BTFUn17Y5EiUR016Xsw0
 9voa3sjhluApYmiarzxWO2ejMldhxrG0kYkZ4tIWq/bdoa+evFUxO0ICoZnWYjlF6Ep0IW2NINK
 lqKgIhynf4LM1aeIp9EugnRX9F31BPfnN1YeRhoxOhc0X3hPKbjqAdw/p/MwUt0dYNOpDS5GroU
 muCHuDzaHn9uSSMxuXZj+y6H27DoI00shDTT+EdLvskXFyzCfKLkASm++CMFkqDf2PpN08q3Gn/
 s5e8wqZRwwYE4O0N/bYCpWtvUskg9o06PnO6vLJ4qc5+z/PJ
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

RB2 can't use the new bindings for PMI632, since the driver has no
description of its functions.

Add one. The PMIC is similar to PM8150B, but its Type-C port controller has
no PD PHY and the LPG keeps its data in one of the SDAM modules, using PBS
to run the patterns. The charger and the vibrator are not covered yet. The
PMIC uses two user IDs, so set their number too, instead of falling back to
the generic entry.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/mfd/qcom-spmi-pmic.c | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/drivers/mfd/qcom-spmi-pmic.c b/drivers/mfd/qcom-spmi-pmic.c
index 14820fa7ed9e..9d8453f8b174 100644
--- a/drivers/mfd/qcom-spmi-pmic.c
+++ b/drivers/mfd/qcom-spmi-pmic.c
@@ -333,6 +333,25 @@ static const struct pmic_spmi_cell pm8916_cells[] = {
 	},
 };
 
+static const struct pmic_spmi_cell pmi632_cells[] = {
+	PMIC_CELL_GPIO("pmi632-gpio"),
+	PMIC_CELL_ADC5,
+	PMIC_CELL_TEMP_ALARM,
+	PMIC_CELL_ADC_TM5,
+	PMIC_CELL_SDAM("pmi632-sdam", 0xb000),
+	PMIC_CELL_VBUS_PM8150B,
+	{
+		.name = "pmi632-typec",
+		.node = "typec",
+		.reg = { 0x1500 },
+		PMIC_IRQS(PMIC_IRQS_TYPEC_PORT),
+	}, {
+		.name = "pmi632-pbs",
+		.reg = { 0x7400 },
+	},
+	PMIC_CELL_LPG("pmi632-lpg"),
+};
+
 static const struct pmic_spmi_cell pmk8350_cells[] = {
 	PMIC_CELL_GPIO_BASE("pmk8350-gpio", 0xb000),
 	PMIC_CELL_SDAM("pmk8350-sdam", 0x7000),
@@ -403,6 +422,7 @@ static const struct of_device_id pmic_spmi_id_table[] = {
 	{ .compatible = "qcom,pm8998", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pma8084", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pmd9635", .data = N_USIDS(2) },
+	{ .compatible = "qcom,pmi632", .data = PMIC_CELLS(2, pmi632_cells) },
 	{ .compatible = "qcom,pmi8950", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pmi8962", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pmi8994", .data = N_USIDS(2) },

-- 
2.47.3

