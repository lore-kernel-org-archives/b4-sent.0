From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:02 +0200
Subject: [PATCH RFC v2 06/55] pinctrl: qcom: spmi-mpp: Report the direction
 of MPPs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-6-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2055;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=L7V3cXlmaM1Fr9CL8HOoU5n2c69wT+iku3XH+Lg/JzQ=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM90mQuGM5T10hl9kvS8HMYy82+Dv8tnFrsIEk
 Ijh5O/m+lqJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdJgAKCRCLPIo+Aiko
 1a+mB/wPwyu6nJkcIkB6QWNlO52O7XGMcxUOjC/E9psPfDrF9ocDVTde9kFf4zboJMP1xJRW+Z0
 DVLY/WNC/A9AaT6Q0aEuDxYW4ZFugAXuWLhis+3i7o6aGf2Y6hG1N8uA6FrTXi0D4+1jHhowCRM
 hr6BlEioNfJJglPddivOAyoAm31YGGxNkuj/QM3GjbM/L3ag3zPcPHWVVRmI1JKeACs10rnOrbq
 mRBB058zlHC2Yv2WEciLYs4Y+Fs7HJT8Z8X9vCP0fc0c3vDktsMAPg8F2WTxx7wr7+/15KHRwxS
 T3IkPxlrf6PUbXn4NWD7JjrvPie2bT49WCF53FSBRAa8R44S
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MPP driver doesn't implement the get_direction callback, so gpiolib
and its users, like libgpiod, can't tell whether an MPP line is an input
or an output, while the lines of the GPIO blocks of the same PMICs
report their direction.

Implement get_direction. An MPP in one of the digital modes is an output
if its output is enabled and an input otherwise: since the direction
changes became exclusive, a GPIO direction change leaves the MPP either
in the digital input or in the digital output mode. A disabled MPP, or
one in an analog or in the current sink mode, has no GPIO direction.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pinctrl/qcom/pinctrl-spmi-mpp.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c b/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c
index eec1183596c0..c30d1d960b77 100644
--- a/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c
+++ b/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c
@@ -593,6 +593,20 @@ static int pmic_mpp_direction_output(struct gpio_chip *chip,
 				   ARRAY_SIZE(configs));
 }
 
+static int pmic_mpp_get_direction(struct gpio_chip *chip, unsigned int pin)
+{
+	struct pmic_mpp_state *state = gpiochip_get_data(chip);
+	struct pmic_mpp_pad *pad;
+
+	pad = state->ctrl->desc->pins[pin].drv_data;
+
+	if (!pad->is_enabled || pad->function != PMIC_MPP_DIGITAL ||
+	    (!pad->input_enabled && !pad->output_enabled))
+		return -EINVAL;
+
+	return pad->output_enabled ? GPIO_LINE_DIRECTION_OUT : GPIO_LINE_DIRECTION_IN;
+}
+
 static int pmic_mpp_get(struct gpio_chip *chip, unsigned pin)
 {
 	struct pmic_mpp_state *state = gpiochip_get_data(chip);
@@ -650,6 +664,7 @@ static void pmic_mpp_dbg_show(struct seq_file *s, struct gpio_chip *chip)
 }
 
 static const struct gpio_chip pmic_mpp_gpio_template = {
+	.get_direction		= pmic_mpp_get_direction,
 	.direction_input	= pmic_mpp_direction_input,
 	.direction_output	= pmic_mpp_direction_output,
 	.get			= pmic_mpp_get,

-- 
2.47.3

