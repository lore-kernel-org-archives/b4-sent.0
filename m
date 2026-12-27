From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:08 +0200
Subject: [PATCH RFC 04/48] driver core: platform: Prefer IRQ resources if
 the OF node is reused
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-4-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1596;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=AVeWXECqWhONa1Vj1W3EL4lGOdJGI/vxmxUwq1+zwkQ=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIwg7TACtM4dMslBEUoy6AmP2OsQGVsTcM3Tf
 xL/F9NLHQ6JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMIAAKCRCLPIo+Aiko
 1WZ/B/9HEth8ofEgfXFF7UzzKphbUixYDRdOarXNZdQwX7vVWFKiYTmsqOE029PonOOM5C2WIfn
 odPrNVBy0V4iPlBK4O2AP/jWz4rh6AhldhihfAtt+bZFQ/Jg9gwaZqgxZLE9wyDt9N/B2rM3/q9
 RcgQO/1BvpPI0uhqPgqPY396LL477YQfnJtIrVbpfPBKRrov+xQBVdVQT3Z7Ps6q56zBU80xSWP
 z1831J8xAiOVESmaGuuOftlGxm0Ow+4BFkXGluwp4vmBwhax5hNyCjh/GUjQfEW6OJhR5axzRki
 g7Uv2XApEc3ICEUyyqWnqUv8nXxNNtdhwlCDooTdIxGbnbWO
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A platform device can share the OF node with its parent. If the node
describes interrupts, platform_get_irq() returns the interrupt of the
parent, even if the device has an interrupt resource of its own. For
example, functions of an MFD chip get the interrupt line of the chip
rather than the interrupt provided by its IRQ controller.

The drivers have to work around that by assigning the node only after
getting the interrupt. This is fragile: max77620_thermal does that, but
the node stays assigned after unbinding the driver, so binding it again
returns the interrupt of the parent.

Use the interrupt resource, if there is one, for the devices which reuse
the OF node of another device. The devices which rely on the interrupts
of their parent have no such resource and are not affected.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/base/platform.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/base/platform.c b/drivers/base/platform.c
index 9317bb2ece2a..7e3d874c9208 100644
--- a/drivers/base/platform.c
+++ b/drivers/base/platform.c
@@ -193,7 +193,9 @@ int platform_get_irq_affinity(struct platform_device *dev, unsigned int num,
 	struct fwnode_handle *fwnode = dev_fwnode(&dev->dev);
 	struct resource *r;
 
-	if (is_of_node(fwnode)) {
+	if (is_of_node(fwnode) &&
+	    !(dev_of_node_reused(&dev->dev) &&
+	      platform_get_resource(dev, IORESOURCE_IRQ, num))) {
 		ret = of_irq_get(to_of_node(fwnode), num);
 		if (ret > 0 || ret == -EPROBE_DEFER)
 			goto out;

-- 
2.47.3

