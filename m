From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:44 +0200
Subject: [PATCH RFC 40/48] mfd: qcom-spmi-pmic: Describe PM6125 functions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-40-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1619;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=DC78acbNeEmoAElhdPPYLyDkzxStrlWouY4et7LKQjY=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIxCwlgZx7M1Mx7w7olk8wmZT0OGin0ZIo+UD
 lpKhVyeDNKJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMQgAKCRCLPIo+Aiko
 1ZWsB/9BY0KrslvtQUxXLG8C8Vw3xyhsDKhTXZEV84NXHhbwPWlIIh3y7TwFE1khgrRc4O9Rgqm
 uLZizjAKbUwDLXY8BO3yxQzaBBOefV92ttPciAmA22XBzl3GWUMpe1JkZyeXIJOVow/oKBsLV7J
 e+xSOCSyylKxHRt3ils11elgyF7SN3zUTqu3kl3dBeguN2ehk2ED9Y/qMZ2J8LrNxnFdbv+6gsh
 xYr4cb43DkG4Fo/tXLoNy3pYpL2N9PYsrNANzxXvs9zQNP4bGvorazHOBwRviflIGbaxQP5Hwbn
 BGYqVKsK3hmTBRb5GOdrlBNjo+dRE1JTkiIbpMhIYTZViL0h
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

RB2 can't use the new bindings for PM6125, since the driver has no
description of its functions.

Add one, covering the GPIOs, SDAM, ADC, thermal monitoring, temperature
alarm, the keys, reboot mode and the RTC. The PMIC uses two user IDs, so
set their number too, instead of falling back to the generic entry.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/mfd/qcom-spmi-pmic.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/drivers/mfd/qcom-spmi-pmic.c b/drivers/mfd/qcom-spmi-pmic.c
index 50295a64b1f0..14820fa7ed9e 100644
--- a/drivers/mfd/qcom-spmi-pmic.c
+++ b/drivers/mfd/qcom-spmi-pmic.c
@@ -222,6 +222,18 @@ static DEFINE_MUTEX(pmic_spmi_revid_lock);
 		.reg = { (_base) },					\
 	}
 
+static const struct pmic_spmi_cell pm6125_cells[] = {
+	PMIC_CELL_GPIO("pm6125-gpio"),
+	PMIC_CELL_ADC5,
+	PMIC_CELL_TEMP_ALARM,
+	PMIC_CELL_ADC_TM5,
+	PMIC_CELL_SDAM("pm6125-sdam", 0xb000),
+	PMIC_CELL_PON("pm8998-pon"),
+	PMIC_CELL_PWRKEY,
+	PMIC_CELL_RESIN,
+	PMIC_CELL_RTC(IRQ_TYPE_EDGE_RISING),
+};
+
 static const struct pmic_spmi_cell pm7250b_cells[] = {
 	PMIC_CELL_GPIO("pm7250b-gpio"),
 	PMIC_CELL_ADC5,
@@ -364,6 +376,7 @@ static const struct pmic_spmi_cell pmk8350_cells[] = {
 	})
 
 static const struct of_device_id pmic_spmi_id_table[] = {
+	{ .compatible = "qcom,pm6125", .data = PMIC_CELLS(2, pm6125_cells) },
 	{ .compatible = "qcom,pm660", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm660l", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm7250b", .data = PMIC_CELLS(2, pm7250b_cells) },

-- 
2.47.3

