From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:06 +0200
Subject: [PATCH RFC v2 10/55] driver core: platform: Prefer IRQ resources
 if the OF node is reused
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-10-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3301;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=NofdT/9xyAeeOOcM+vPpAH0ENggJZRsqTUE5bQg7xHA=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM90sQnHdWUmU7ifVKf9A1w+MJcRkyyqY3UeBc
 8kulj0tflWJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdLAAKCRCLPIo+Aiko
 1bbfB/4roWxN1vzXdcS3LM9MaaTU8wj5I/NzcvNjN4xb/7MTk5rEZ5ONchhvgrQgTieRe5vR78t
 0zDsbtC1F3e+mnWNtAvQ0ml+yzmar4SWuJETjyJ1RfBo2vgxuzbUbc5up3onGvJT8na7OWxAeDs
 gjwe8TubK4sdlYdzOEVEkicGhNscP7QMBi79KG4igiqIPEi4HxQC3/H8FEmY7BVoRFOjIf2FCuA
 q/7lJLi3Bu143Sw6hLxSCLXZ/P6qyW0dV8/UVz0GESHYoT8IqSngBzd/Xk/Sm3KwPI2dLfNw8vx
 1sJ6x/H3m5OMvEuJzOqK+pgXEQMV8gMwwFS7r1Pt0yjCuleE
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

Use only the interrupt resources, if there are any, for the devices which
reuse the OF node of another device, and do not look up the affinity of
their interrupts in that node either. The devices which rely on the
interrupts of their parent have no such resources and are not affected.
Document the order in which the interrupts are looked up.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/base/platform.c | 15 +++++++++++++--
 1 file changed, 13 insertions(+), 2 deletions(-)

diff --git a/drivers/base/platform.c b/drivers/base/platform.c
index 01941af9e36e..8096b1e6cf29 100644
--- a/drivers/base/platform.c
+++ b/drivers/base/platform.c
@@ -150,6 +150,12 @@ devm_platform_ioremap_resource_byname(struct platform_device *pdev,
 EXPORT_SYMBOL_GPL(devm_platform_ioremap_resource_byname);
 #endif /* CONFIG_HAS_IOMEM */
 
+static bool platform_has_own_irqs(struct platform_device *dev)
+{
+	return dev_of_node_reused(&dev->dev) &&
+	       platform_get_resource(dev, IORESOURCE_IRQ, 0);
+}
+
 static const struct cpumask *get_irq_affinity(struct platform_device *dev,
 					      unsigned int num)
 {
@@ -157,7 +163,7 @@ static const struct cpumask *get_irq_affinity(struct platform_device *dev,
 #ifndef CONFIG_SPARC
 	struct fwnode_handle *fwnode = dev_fwnode(&dev->dev);
 
-	if (is_of_node(fwnode))
+	if (is_of_node(fwnode) && !platform_has_own_irqs(dev))
 		mask = of_irq_get_affinity(to_of_node(fwnode), num);
 	else if (is_acpi_device_node(fwnode))
 		mask = acpi_irq_get_affinity(ACPI_HANDLE_FWNODE(fwnode), num);
@@ -177,6 +183,11 @@ static const struct cpumask *get_irq_affinity(struct platform_device *dev,
  * the request_irq() APIs. Optional affinity information is provided in the
  * affinity pointer if available, and NULL otherwise.
  *
+ * The interrupt is looked up in the device tree node of the device first and
+ * then in its IORESOURCE_IRQ resources. A device sharing the node with another
+ * device, like a function of an MFD chip, uses only its resources if it has
+ * any, as the interrupts of the node belong to the other device.
+ *
  * Return: non-zero interrupt number on success, negative error number on failure.
  */
 int platform_get_irq_affinity(struct platform_device *dev, unsigned int num,
@@ -193,7 +204,7 @@ int platform_get_irq_affinity(struct platform_device *dev, unsigned int num,
 	struct fwnode_handle *fwnode = dev_fwnode(&dev->dev);
 	struct resource *r;
 
-	if (is_of_node(fwnode)) {
+	if (is_of_node(fwnode) && !platform_has_own_irqs(dev)) {
 		ret = of_irq_get(to_of_node(fwnode), num);
 		if (ret > 0 || ret == -EPROBE_DEFER)
 			goto out;

-- 
2.47.3

