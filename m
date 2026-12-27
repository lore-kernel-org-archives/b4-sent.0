From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:41 +0200
Subject: [PATCH RFC 37/48] mfd: qcom-spmi-pmic: Describe PM7325 functions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-37-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2407;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=xDp/LLzvQf+4fyi48IEt6Jprj7MilnoAkTxFVOQQ0j4=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIw/cBikbgFMz9iB38Iq3X0iHYU+qxMZdMCEO
 isQSxtkleyJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMPwAKCRCLPIo+Aiko
 1Vn0B/9Da3v15cjRdoS7af+YS4hAeygBc4W13afncytGwXyHRwZSP2ooED5Sh3WZ/Puj0dgC4SH
 49rBV5dDGbyRbQi12FWfZDv9appsX2PGye8JxPpEeeCeTZuikDWE6whs/FlRNA6RHcfBVhauw92
 B7xunqfIfFsJJYxjXN8HnWujhjZMRSCCLKWvuX9VPiP2kIQ0galCZEBIHE+kr43bUW+ch6pEJIo
 pLq651OeQH2ZSGDFNe/yP9NaNIhi4w8zFLqLgKWEOOdUWnlPsa+0b5lL7uI2YPIE3YmxPS037CV
 poHBW79fyGC5nQMR15u3Ccj2oeHElZQ7E1Qoo1lwM3xKEf9v
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

RB3 Gen 2 can't use the new bindings for PM7325, since the driver has no
description of its functions.

Add one, covering the GPIOs and the temperature alarm. They are located at
different addresses compared to the older PMICs. The PMIC uses just one
user ID, so its node is told apart from the existing bindings only by the
lack of

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
#address-cells. All existing nodes have it.
---
 drivers/mfd/qcom-spmi-pmic.c | 20 ++++++++++++++++++--
 1 file changed, 18 insertions(+), 2 deletions(-)

diff --git a/drivers/mfd/qcom-spmi-pmic.c b/drivers/mfd/qcom-spmi-pmic.c
index 0d8f1a915ac8..db28d3815a23 100644
--- a/drivers/mfd/qcom-spmi-pmic.c
+++ b/drivers/mfd/qcom-spmi-pmic.c
@@ -100,11 +100,21 @@ static DEFINE_MUTEX(pmic_spmi_revid_lock);
 #define PMIC_IRQ_NAMED(_name, _periph, _irq, _type)			\
 	{ .name = (_name), .periph = (_periph), .irq = (_irq), .type = (_type) }
 
-#define PMIC_CELL_GPIO(_name)						\
+#define PMIC_CELL_GPIO_BASE(_name, _base)				\
 	{								\
 		.name = (_name),					\
 		.prop = "gpio-controller",				\
-		.reg = { 0xc000 },					\
+		.reg = { (_base) },					\
+	}
+
+#define PMIC_CELL_GPIO(_name)	PMIC_CELL_GPIO_BASE(_name, 0xc000)
+
+#define PMIC_CELL_TEMP_ALARM_A00					\
+	{								\
+		.name = "spmi-temp-alarm",				\
+		.prop = "#thermal-sensor-cells",			\
+		.reg = { 0xa00 },					\
+		PMIC_IRQS(PMIC_IRQ(0xa, 0, IRQ_TYPE_EDGE_BOTH)),	\
 	}
 
 #define PMIC_CELL_TEMP_ALARM						\
@@ -221,6 +231,11 @@ static const struct pmic_spmi_cell pm7250b_cells[] = {
 	PMIC_CELL_TYPEC_PM8150B,
 };
 
+static const struct pmic_spmi_cell pm7325_cells[] = {
+	PMIC_CELL_GPIO_BASE("pm7325-gpio", 0x8800),
+	PMIC_CELL_TEMP_ALARM_A00,
+};
+
 static const struct pmic_spmi_cell pm8150_cells[] = {
 	PMIC_CELL_GPIO("pm8150-gpio"),
 	PMIC_CELL_ADC5,
@@ -311,6 +326,7 @@ static const struct of_device_id pmic_spmi_id_table[] = {
 	{ .compatible = "qcom,pm660", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm660l", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm7250b", .data = PMIC_CELLS(2, pm7250b_cells) },
+	{ .compatible = "qcom,pm7325", .data = PMIC_CELLS(1, pm7325_cells) },
 	{ .compatible = "qcom,pm8004", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8005", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8019", .data = N_USIDS(2) },

-- 
2.47.3

