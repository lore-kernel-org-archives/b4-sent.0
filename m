From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:09 +0200
Subject: [PATCH RFC 05/48] driver core: platform: Add
 platform_get_match_data()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-5-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2184;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=3KG067nrTBsO6cwxnuAvdQvzlYftmw9cOKQjS3khD1s=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIwh8m9ZP7ZR4kKMonuuyaEYxpy76pADRRo3G
 R4jrbEowECJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMIQAKCRCLPIo+Aiko
 1dhqB/9px+EKyK5rXy4i/N5JUigM9rqcT5qYViPLtYIp/brCwLsDv3Bcu9m6y2ZFhoe/gZ9R7vz
 5eGa18RY3mdbZxvhsSJS2eF4A6fxEtFyEFXvHXJ/FA9wkAaou0/d3dypHiJmrwZXO4Y6FC3fFTY
 YbUA21Q42+XSm3q5MgOw7oFS9yJ3i8QbVvs8pmxJvmYA/aX3z8qatYWCHIu6GU3CAVFJ6PO2sPy
 W9PmQe/WbXpZoDh55R7Rrv1GzCASGAcAje+nOMEU/SytINKW5obptI+KhcajTbUNbVPJcze+qIY
 6HXzR6pOz1N6FzKDU/Htw3yGtNRXdxCWlZ09T2dbIVXiaS4V
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A platform device can be matched either by the firmware node or by the
platform device ID table. device_get_match_data() handles only the former
case, so the drivers which support both have to look at the ID table entry
on their own.

Add a helper which checks both, similar to i2c_get_match_data() and
spi_get_device_match_data().

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/base/platform.c         | 26 ++++++++++++++++++++++++++
 include/linux/platform_device.h |  2 ++
 2 files changed, 28 insertions(+)

diff --git a/drivers/base/platform.c b/drivers/base/platform.c
index 7e3d874c9208..766c77d661f0 100644
--- a/drivers/base/platform.c
+++ b/drivers/base/platform.c
@@ -1232,6 +1232,32 @@ platform_match_id(const struct platform_device_id *id, struct platform_device *p
 	return NULL;
 }
 
+/**
+ * platform_get_match_data - get match data of a platform device
+ * @pdev: platform device
+ *
+ * Get the data from the firmware match table of the driver and, if there is
+ * none, from its platform device ID table.
+ *
+ * Return: match data or NULL if there is none.
+ */
+const void *platform_get_match_data(const struct platform_device *pdev)
+{
+	const struct platform_device_id *id;
+	const void *data;
+
+	data = device_get_match_data(&pdev->dev);
+	if (data)
+		return data;
+
+	id = platform_get_device_id(pdev);
+	if (!id)
+		return NULL;
+
+	return (const void *)id->driver_data;
+}
+EXPORT_SYMBOL_GPL(platform_get_match_data);
+
 #ifdef CONFIG_PM_SLEEP
 
 static int platform_legacy_suspend(struct device *dev, pm_message_t mesg)
diff --git a/include/linux/platform_device.h b/include/linux/platform_device.h
index 3bd0f1f0d870..60ffe95fe794 100644
--- a/include/linux/platform_device.h
+++ b/include/linux/platform_device.h
@@ -43,6 +43,8 @@ struct platform_device {
 
 #define platform_get_device_id(pdev)	((pdev)->id_entry)
 
+const void *platform_get_match_data(const struct platform_device *pdev);
+
 #define dev_is_platform(dev) ((dev)->bus == &platform_bus_type)
 #define to_platform_device(x) container_of((x), struct platform_device, dev)
 

-- 
2.47.3

