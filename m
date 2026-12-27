From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:10 +0200
Subject: [PATCH RFC 06/48] of: device: Do not report a modalias for nodes
 without a compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-6-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2391;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=KxdwmPhs4QcSIs2fl+bIhYCznXnrT610v5VteUkd0y4=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIwitpkiBKxBvVujNes6bD148ZJPhS1g304Nt
 5M00JPD6ZSJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMIgAKCRCLPIo+Aiko
 1dY2B/9Q8M4/FZrD4qb6nsnD4woYGxNRkQliGBFRccPnMV/PpuhVzbtFR0AcWQ/uWvVs/5QiAtQ
 pgNk1zVOWsMzOltRtD0vnoCWUupjjQgGOLNd3RvYr0XwsWXwmvZLJbwvQ7vCu7o8OrO2PVg6zoD
 wQbo5EXz1WFqHa3NPvUwjVWXVJKFgeSe0XVOixA0VFofczTvkeKBcPxGjZ5+7fhaYRlbblkkAu3
 taY36YCIErkOmEETjo5fZGpATTdtXHD2CTI9OYi7l8gMwmYaVJ0UhZzM4fMQW/ipKLw73+j9A8Z
 KSh6VlvLJRDQ7KbUUS8dHl7UQ9URFDB0nT+FlX1zkzWuuKpA
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Modules are not loaded automatically for platform devices which are
created by the parent driver, but use a device tree subnode without a
compatible for their configuration. For example, the Qualcomm SPMI PMIC
driver is going to create the ADC, RTC, PWM and Type-C devices in this
way. If their drivers are built as modules, udev never loads them and the
devices stay unbound.

Such devices are matched by the platform device ID, so they need the
"platform:<name>" modalias. However, platform_uevent() and modalias_show()
report it only if the OF code returns -ENODEV, which it doesn't do for a
device with its own of_node. Without a compatible the resulting modalias
consists only of the node name and an empty type, "of:NadcT(null)", which
no module can match.

Return -ENODEV for the nodes which have neither compatible nor
device_type, so that the bus code falls back to its own modalias.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/of/device.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/of/device.c b/drivers/of/device.c
index b3dc78f2fa3a..a2f5d19b0307 100644
--- a/drivers/of/device.c
+++ b/drivers/of/device.c
@@ -181,6 +181,12 @@ const void *of_device_get_match_data(const struct device *dev)
 }
 EXPORT_SYMBOL(of_device_get_match_data);
 
+/* Nodes holding only the configuration of a device can't be used to match it */
+static bool of_node_has_modalias(const struct device_node *np)
+{
+	return of_property_present(np, "compatible") || of_node_get_device_type(np);
+}
+
 /**
  * of_device_modalias - Fill buffer with newline terminated modalias string
  * @dev:	Calling device
@@ -191,7 +197,7 @@ ssize_t of_device_modalias(struct device *dev, char *str, ssize_t len)
 {
 	ssize_t sl;
 
-	if (!dev || !dev->of_node || dev_of_node_reused(dev))
+	if (!dev || !of_node_has_modalias(dev->of_node) || dev_of_node_reused(dev))
 		return -ENODEV;
 
 	sl = of_modalias(dev->of_node, str, len - 2);
@@ -253,7 +259,7 @@ int of_device_uevent_modalias(const struct device *dev, struct kobj_uevent_env *
 {
 	int sl;
 
-	if ((!dev) || (!dev->of_node) || dev_of_node_reused(dev))
+	if (!dev || !of_node_has_modalias(dev->of_node) || dev_of_node_reused(dev))
 		return -ENODEV;
 
 	/* Devicetree modalias is tricky, we add it in 2 steps */

-- 
2.47.3

