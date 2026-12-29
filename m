From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:16:59 +0200
Subject: [PATCH RFC v2 03/55] gpiolib: Drop
 gpiochip_populate_parent_fwspec_fourcell()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-3-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2863;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=lCIDFFJurdbRw+hGdS3qWh69ZvrPyZM2urWoZDTI2Fg=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM90i7Y+wperGVdULZMmPwHKDsRHxqc+PSp2Iz
 znHZ3+UdtKJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdIgAKCRCLPIo+Aiko
 1UieB/4uHeIFm/smuMARAZJQ5D/KU1o+rAjfW0zzBh4HduV7KyQ6UaNeza402MI+ME7MGaWgwog
 Xco0yXwXp5mSal771IJAVq8CLQluyw5UDj43bFPSLPrzersYCjNimaXFrdAUydIWIPKO/opAn5C
 r3GtA+pejQJA3pd6OEY9mdZd3qFv/s0dfUQCk0zQyuHXWBNNfsiIAUq5C1lt6SWE/WkNzemEdmz
 7pA3t2SO/wLsZTl0QDndKoTUekDNSMnH3L+3GPMH1Et/8KLhDMk06cF2iFB8mw1m3XE5a+Sb15c
 +k1N+w7i0yz1lGVEZt7WLfkVUXgj2sEn0yOgJsyRbzvcM5mH
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Qualcomm SPMI PMIC MPP driver was the only user of
gpiochip_populate_parent_fwspec_fourcell(). Now that it uses its own
callback, which fills in the user ID of the PMIC, the helper has no
users left. It also hard-codes the first and the third cells to zero,
a layout that only ever matched the SPMI interrupts of the PMIC at user
ID 0, so it isn't a good fit for new users either.

Remove the helper together with its prototype and the reference to it
in the documentation of the populate_parent_alloc_arg callback.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/gpio/gpiolib.c      | 18 ------------------
 include/linux/gpio/driver.h |  8 +-------
 2 files changed, 1 insertion(+), 25 deletions(-)

diff --git a/drivers/gpio/gpiolib.c b/drivers/gpio/gpiolib.c
index 213d0c302892..68af94d59d5f 100644
--- a/drivers/gpio/gpiolib.c
+++ b/drivers/gpio/gpiolib.c
@@ -1972,24 +1972,6 @@ int gpiochip_populate_parent_fwspec_twocell(struct gpio_chip *gc,
 }
 EXPORT_SYMBOL_GPL(gpiochip_populate_parent_fwspec_twocell);
 
-int gpiochip_populate_parent_fwspec_fourcell(struct gpio_chip *gc,
-					     union gpio_irq_fwspec *gfwspec,
-					     unsigned int parent_hwirq,
-					     unsigned int parent_type)
-{
-	struct irq_fwspec *fwspec = &gfwspec->fwspec;
-
-	fwspec->fwnode = gc->irq.parent_domain->fwnode;
-	fwspec->param_count = 4;
-	fwspec->param[0] = 0;
-	fwspec->param[1] = parent_hwirq;
-	fwspec->param[2] = 0;
-	fwspec->param[3] = parent_type;
-
-	return 0;
-}
-EXPORT_SYMBOL_GPL(gpiochip_populate_parent_fwspec_fourcell);
-
 #else
 
 static struct irq_domain *gpiochip_hierarchy_create_domain(struct gpio_chip *gc)
diff --git a/include/linux/gpio/driver.h b/include/linux/gpio/driver.h
index 40da47e79d0d..bf48f11979e4 100644
--- a/include/linux/gpio/driver.h
+++ b/include/linux/gpio/driver.h
@@ -110,9 +110,7 @@ struct gpio_irq_chip {
 	 *
 	 * This optional callback allocates and populates the specific struct
 	 * for the parent's IRQ domain. If this is not specified, then
-	 * &gpiochip_populate_parent_fwspec_twocell will be used. A four-cell
-	 * variant named &gpiochip_populate_parent_fwspec_fourcell is also
-	 * available.
+	 * &gpiochip_populate_parent_fwspec_twocell will be used.
 	 */
 	int (*populate_parent_alloc_arg)(struct gpio_chip *gc,
 					 union gpio_irq_fwspec *fwspec,
@@ -689,10 +687,6 @@ int gpiochip_populate_parent_fwspec_twocell(struct gpio_chip *gc,
 					    union gpio_irq_fwspec *gfwspec,
 					    unsigned int parent_hwirq,
 					    unsigned int parent_type);
-int gpiochip_populate_parent_fwspec_fourcell(struct gpio_chip *gc,
-					     union gpio_irq_fwspec *gfwspec,
-					     unsigned int parent_hwirq,
-					     unsigned int parent_type);
 
 #endif /* CONFIG_IRQ_DOMAIN_HIERARCHY */
 

-- 
2.47.3

