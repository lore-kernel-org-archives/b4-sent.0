From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:35 +0200
Subject: [PATCH RFC v2 39/55] mfd: qcom-spmi-pmic: Describe PM8150B
 functions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-39-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4109;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=dLv4RHb20PQ8aP2dQXYBX163cEEqXX/D9ZHU5J8YDDM=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91Ybzav7C/QWNcslIBNP3nHRyq+nBKmbhP6J
 K63x5c5APWJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdWAAKCRCLPIo+Aiko
 1WpFB/wN/ucGU0HbwuorZESVuSVXPuKrL0UiYfw/+pU7rZ+O4tb+97wdX3g50jlV7Vc1GX56b0u
 Pg/pNmd1BdUUPKoS2cLgJxtSAtWUafZ64gXweePtL+cc6FCPK++nbYfMtCMF4snnNuplyIuvoOj
 NP9+4vJ+C6jsN90knL4oEeDLF1UfeE71BLJYeL/Y8sDRcBlWYrPedQhxfdjhrvGaio6iJOpABho
 YgacyZMnbmImVP6JqH6sE7ksFMsgNlzcArQG3SBH1S9GDIoRa3JG6fFAEx70SAgDi74C+N3Jjjj
 /WFFAb+0ezJrQcgkvJn+R28N7S8nFGGtP8RwexB+1PIDt+BL
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver can only handle PM8150B if all its functions are described in
the device tree. List them in the driver to support the bindings which
use a single device node for the PMIC.

Most of the definitions are shared with the PMICs added later. The
interrupts of the Type-C port are defined separately from those of the
PD PHY, as PMI632 has only the former.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/mfd/qcom-spmi-pmic.c | 58 +++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 57 insertions(+), 1 deletion(-)

diff --git a/drivers/mfd/qcom-spmi-pmic.c b/drivers/mfd/qcom-spmi-pmic.c
index f4dd400311a9..c0fb469ef85c 100644
--- a/drivers/mfd/qcom-spmi-pmic.c
+++ b/drivers/mfd/qcom-spmi-pmic.c
@@ -102,6 +102,9 @@ static DEFINE_MUTEX(pmic_spmi_revid_lock);
 #define PMIC_IRQ(_periph, _irq, _type)					\
 	{ .periph = (_periph), .irq = (_irq), .type = (_type) }
 
+#define PMIC_IRQ_NAMED(_name, _periph, _irq, _type)			\
+	{ .name = (_name), .periph = (_periph), .irq = (_irq), .type = (_type) }
+
 #define PMIC_CELL_GPIO(_name)						\
 	{								\
 		.name = (_name),					\
@@ -167,6 +170,48 @@ static DEFINE_MUTEX(pmic_spmi_revid_lock);
 		PMIC_IRQS(PMIC_IRQ(0x61, 1, (_type))),			\
 	}
 
+#define PMIC_CELL_LPG(_name)						\
+	{								\
+		.name = (_name),					\
+		.node = "pwm",						\
+		.usid = 1,						\
+	}
+
+#define PMIC_CELL_VBUS_PM8150B						\
+	{								\
+		.name = "pm8150b-vbus-reg",				\
+		.node = "regulator-usb-vbus",				\
+		.reg = { 0x1100 },					\
+	}
+
+#define PMIC_IRQS_TYPEC_PORT						\
+	PMIC_IRQ_NAMED("or-rid-detect-change", 0x15, 0, IRQ_TYPE_EDGE_RISING), \
+	PMIC_IRQ_NAMED("vpd-detect", 0x15, 1, IRQ_TYPE_EDGE_BOTH), \
+	PMIC_IRQ_NAMED("cc-state-change", 0x15, 2, IRQ_TYPE_EDGE_RISING), \
+	PMIC_IRQ_NAMED("vconn-oc", 0x15, 3, IRQ_TYPE_EDGE_BOTH), \
+	PMIC_IRQ_NAMED("vbus-change", 0x15, 4, IRQ_TYPE_EDGE_RISING), \
+	PMIC_IRQ_NAMED("attach-detach", 0x15, 5, IRQ_TYPE_EDGE_RISING), \
+	PMIC_IRQ_NAMED("legacy-cable-detect", 0x15, 6, IRQ_TYPE_EDGE_BOTH), \
+	PMIC_IRQ_NAMED("try-snk-src-detect", 0x15, 7, IRQ_TYPE_EDGE_RISING)
+
+#define PMIC_CELL_TYPEC_PM8150B						\
+	{								\
+		.name = "pm8150b-typec",				\
+		.node = "typec",					\
+		.reg = { 0x1500, 0x1700 },				\
+		PMIC_IRQS(						\
+			PMIC_IRQS_TYPEC_PORT,				\
+			PMIC_IRQ_NAMED("sig-tx", 0x17, 0, IRQ_TYPE_EDGE_RISING), \
+			PMIC_IRQ_NAMED("sig-rx", 0x17, 1, IRQ_TYPE_EDGE_RISING), \
+			PMIC_IRQ_NAMED("msg-tx", 0x17, 2, IRQ_TYPE_EDGE_RISING), \
+			PMIC_IRQ_NAMED("msg-rx", 0x17, 3, IRQ_TYPE_EDGE_RISING), \
+			PMIC_IRQ_NAMED("msg-tx-failed", 0x17, 4, IRQ_TYPE_EDGE_RISING), \
+			PMIC_IRQ_NAMED("msg-tx-discarded", 0x17, 5, IRQ_TYPE_EDGE_RISING), \
+			PMIC_IRQ_NAMED("msg-rx-discarded", 0x17, 6, IRQ_TYPE_EDGE_RISING), \
+			PMIC_IRQ_NAMED("fr-swap", 0x17, 7, IRQ_TYPE_EDGE_RISING), \
+		),							\
+	}
+
 #define PMIC_CELL_SDAM(_name, _base)					\
 	{								\
 		.name = (_name),					\
@@ -186,6 +231,17 @@ static const struct pmic_spmi_cell pm8150_cells[] = {
 	PMIC_CELL_RTC(IRQ_TYPE_NONE),
 };
 
+static const struct pmic_spmi_cell pm8150b_cells[] = {
+	PMIC_CELL_GPIO("pm8150b-gpio"),
+	PMIC_CELL_ADC5,
+	PMIC_CELL_TEMP_ALARM,
+	PMIC_CELL_ADC_TM5,
+	PMIC_CELL_SDAM("pm8150b-sdam", 0xb000),
+	PMIC_CELL_VBUS_PM8150B,
+	PMIC_CELL_TYPEC_PM8150B,
+	PMIC_CELL_LPG("pm8150b-lpg"),
+};
+
 #define N_USIDS(n)							\
 	(&(const struct pmic_spmi_data) { .num_usids = (n) })
 
@@ -205,7 +261,7 @@ static const struct of_device_id pmic_spmi_id_table[] = {
 	{ .compatible = "qcom,pm8028", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8110", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8150", .data = PMIC_CELLS(2, pm8150_cells) },
-	{ .compatible = "qcom,pm8150b", .data = N_USIDS(2) },
+	{ .compatible = "qcom,pm8150b", .data = PMIC_CELLS(2, pm8150b_cells) },
 	{ .compatible = "qcom,pm8150c", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8150l", .data = N_USIDS(2) },
 	{ .compatible = "qcom,pm8226", .data = N_USIDS(2) },

-- 
2.47.3

