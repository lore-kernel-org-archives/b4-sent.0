From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:16:57 +0200
Subject: [PATCH RFC v2 01/55] pinctrl: qcom: spmi-mpp: Use the MPP
 peripherals for the interrupts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-1-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1430;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=IImmyEoI6RhR0y3kwTQkcsMNd7Xgd5oeN4pr1+JaHDc=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM90fCbxi58SKc5J8XAbJrswvX5fDEjI6VqPa8
 A+pbFByMFqJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdHwAKCRCLPIo+Aiko
 1QIcB/0d2OX38hkoBMQGXKLhAtbxJ4plw6WlMnVSFRVtYxOXMOMISh1ZRjPNPuzLKUDf6jotT3K
 33OjyBBMjSUmdfXc+ZibjjlYQspAnS7zqBfyH49++4pOv75+LrtS2MMD1+n1YfTX91/Vy0xseQi
 WpoqLMf1aluE3x3qRBElWQTVT88UIkcIwsk9OxNRbDYhPn+Xq5HLY1cnem6b9vOO7WTlyXkpllj
 A90Emi4Rqr/RFT8hzV5ROEIWW8/+qdUE/WJ3YrX+hk8wgx+2uLPiChdqddd4vfNuawYD1E7k2Ym
 z9geY5t5zQgFqdJgD+wFQ4cuSPIkvfqaSODsFrAnLxP2etic
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The interrupt of MPP n is translated to the interrupt of the SPMI
peripheral 0xc0 + n. The MPP blocks are the peripherals starting at
0xa0 on all SPMI PMICs, while 0xc0 is where the GPIO blocks start.
Requesting the interrupt of an MPP therefore unmasks and receives the
interrupt of the GPIO with the same index (or fails if the PMIC has no
such GPIO) instead of the MPP one.

Translate the MPP interrupts to the peripherals of the MPPs. The GPIO
driver had the same translation fixed by commit d36a97736b2c
("pinctrl: qcom: spmi-gpio: correct parent irqspec translation"), the
MPP driver was not updated at that time.

Fixes: afe6777f2ebc ("pinctrl: qcom: spmi-mpp: add support for hierarchical IRQ chip")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pinctrl/qcom/pinctrl-spmi-mpp.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c b/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c
index 9ad07bb28eeb..1d1130d38c21 100644
--- a/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c
+++ b/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c
@@ -817,7 +817,7 @@ static int pmic_mpp_child_to_parent_hwirq(struct gpio_chip *chip,
 					   unsigned int *parent_hwirq,
 					   unsigned int *parent_type)
 {
-	*parent_hwirq = child_hwirq + 0xc0;
+	*parent_hwirq = child_hwirq + 0xa0;
 	*parent_type = child_type;
 
 	return 0;

-- 
2.47.3

