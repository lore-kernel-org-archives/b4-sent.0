From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:43 +0200
Subject: [PATCH RFC 39/48] mfd: qcom-spmi-pmic: Describe PMK8350 functions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-39-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2223;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=bPiRDpGdM3rxKmtYj+5dcs/jcjaYWACIeQYGo9+3e9k=;
 b=owEBbAGT/pANAwAKAYs8ij4CKSjVAcsmYgBrMIxBtLhwRMPjokG/WEL69rtBBaHEHNACXyMmo
 kTIlzIBP0qJATIEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMQQAKCRCLPIo+Aiko
 1fEAB/ik9pqgEWBDisRvCr2PJmPyPsRYu/ELv77AuUtJTXHvqieOMDfeVYD/X/xPTJyiI5jNSsS
 ULMZ/acBc0t0SNMy6r+C+SSlcJFV1sxcvK6q/DbIPif7TCfj734H2/zJAm/5NvqVjSD9d99yOZW
 2FcJf5rwuRyTOs1du2gqyTxKzBRq9YO8Y5f+VUWOuhNyqW9DHGy4Bv1Rr2zKB86S3ktrAGeEMp0
 E2p6q43sqmqjAfO0Qx69bOdPOoq5OYufoF5jm4dkvm2RBymU6MAWaIK2pg6vez24qhrx85JLq82
 ac0xmpPNvMAH6tNj2KIeqXconAwfgqE1QmKcmxvOvIN7LAk=
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

RB3 Gen 2 can't use the new bindings for PMK8350, since the driver has no
description of its functions.

Add one, covering the GPIOs, SDAM, ADC, thermal monitoring, the keys and
the RTC. The reboot mode is stored in SDAM, so it doesn't need a function
of its own.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/mfd/qcom-spmi-pmic.c | 33 +++++++++++++++++++++++++++++++++
 1 file changed, 33 insertions(+)

diff --git a/drivers/mfd/qcom-spmi-pmic.c b/drivers/mfd/qcom-spmi-pmic.c
index f75af16bd746..50295a64b1f0 100644
--- a/drivers/mfd/qcom-spmi-pmic.c
+++ b/drivers/mfd/qcom-spmi-pmic.c
@@ -321,6 +321,38 @@ static const struct pmic_spmi_cell pm8916_cells[] = {
 	},
 };
 
+static const struct pmic_spmi_cell pmk8350_cells[] = {
+	PMIC_CELL_GPIO_BASE("pmk8350-gpio", 0xb000),
+	PMIC_CELL_SDAM("pmk8350-sdam", 0x7000),
+	{
+		.name = "qcom-spmi-adc7",
+		.node = "adc",
+		.reg = { 0x3100 },
+		PMIC_IRQS(PMIC_IRQ(0x31, 0, IRQ_TYPE_EDGE_RISING)),
+	}, {
+		.name = "qcom-spmi-adc-tm5-gen2",
+		.node = "adc-tm",
+		.reg = { 0x3400 },
+		PMIC_IRQS(PMIC_IRQ(0x34, 0, IRQ_TYPE_EDGE_RISING)),
+	}, {
+		.name = "pmk8350-pwrkey",
+		.node = "pwrkey",
+		.reg = { 0x1300, 0x800 },
+		PMIC_IRQS(PMIC_IRQ(0x13, 7, IRQ_TYPE_EDGE_BOTH)),
+	}, {
+		.name = "pmk8350-resin",
+		.node = "resin",
+		.reg = { 0x1300, 0x800 },
+		PMIC_IRQS(PMIC_IRQ(0x13, 6, IRQ_TYPE_EDGE_BOTH)),
+	}, {
+		.name = "pmk8350-rtc",
+		.node = "rtc",
+		.optional = true,
+		.reg = { 0x6100, 0x6200 },
+		PMIC_IRQS(PMIC_IRQ(0x62, 1, IRQ_TYPE_EDGE_RISING)),
+	},
+};
+
 #define N_USIDS(n)							\
 	(&(const struct pmic_spmi_data) { .num_usids = (n) })
 
@@ -363,6 +395,7 @@ static const struct of_device_id pmic_spmi_id_table[] = {
 	{ .compatible = "qcom,pmi8994", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pmi8998", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pmk8002", .data = N_USIDS(2) },
+	{ .compatible = "qcom,pmk8350", .data = PMIC_CELLS(1, pmk8350_cells) },
 	{ .compatible = "qcom,pmp8074", .data = N_USIDS(2) },
 	{ .compatible = "qcom,smb2351", .data = N_USIDS(2) },
 	{ .compatible = "qcom,spmi-pmic", .data = N_USIDS(1) },

-- 
2.47.3

