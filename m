From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sun, 27 Dec 2026 05:55:11 +0200
Subject: [PATCH RFC 07/48] mfd: core: Allow cells to share the OF node of
 the parent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-spmi-pmic-flat-v1-7-b3488aad9392@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2268;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=0NGFfO74JoetS0bcvI8A4fPh6lTov99O2iOlTwoi+m0=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrMIwjPNfCRlQhYcBFnBT4K7YXV5daWUAS6fmeu
 FRurWqPhrCJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazCMIwAKCRCLPIo+Aiko
 1asVB/9K7Q0P3sVdnju/j8XxZjeCmtrSXT15/7G1Izmo4gqPKe8sIZWBzIXDEC6qIUSwE6JAoAH
 59sH0AKLpERcG1twHjt/88kOWgDLfTXXKyzoCz6Td3719nwzvzKPabhuOGTOlVnQz26IkjvsY4K
 5KptD1G44EczP8rNXh+O4z+ts11/fLYzKDUF2EuhcyYGqD2jI5mDLpFzxugV91DDNm+rgN6hpwt
 sh+YEI/w0gA+g0XwTSqLicZgArRpK9zJhPj6TsCz/N6nwPhf/juuDFAagHtH8ATZjWKOtQuUtK3
 /iCmNY/IB6NA9K1mDxiPunb8F+Qf1LopwT6oHHlnXNnsTgKu
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the functions of an MFD device have no OF nodes of their own, the cells
are created without a node. However, a function still needs one if it is a
provider, like a thermal sensor or a PWM controller, as its consumers
refer to the node of the parent. The function drivers have to replace the
node of the device while probing it.

Add a flag to share the OF node of the parent with the cell and a macro to
define such cells.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/mfd/mfd-core.c   |  3 +++
 include/linux/mfd/core.h | 14 ++++++++++++++
 2 files changed, 17 insertions(+)

diff --git a/drivers/mfd/mfd-core.c b/drivers/mfd/mfd-core.c
index 16ad4fd26357..7f5dae618568 100644
--- a/drivers/mfd/mfd-core.c
+++ b/drivers/mfd/mfd-core.c
@@ -191,6 +191,9 @@ static int mfd_add_device(struct device *parent, int id,
 	if (ret < 0)
 		goto fail_res;
 
+	if (cell->use_parent_of_node)
+		platform_device_set_of_node_from_dev(pdev, parent);
+
 	if (IS_ENABLED(CONFIG_OF) && parent->of_node && cell->of_compatible) {
 		for_each_child_of_node_scoped(parent->of_node, np) {
 			if (of_device_is_compatible(np, cell->of_compatible)) {
diff --git a/include/linux/mfd/core.h b/include/linux/mfd/core.h
index faeea7abd688..12bb550413f8 100644
--- a/include/linux/mfd/core.h
+++ b/include/linux/mfd/core.h
@@ -43,6 +43,14 @@
 #define MFD_CELL_RES(_name, _res) \
 	MFD_CELL_ALL(_name, _res, NULL, 0, 0, NULL, 0, false, NULL)
 
+#define MFD_CELL_PARENT_OF(_name, _res)					\
+	{								\
+		.name = (_name),					\
+		.resources = (_res),					\
+		.num_resources = MFD_RES_SIZE((_res)),			\
+		.use_parent_of_node = true,				\
+	}
+
 #define MFD_CELL_NAME(_name) \
 	MFD_CELL_ALL(_name, NULL, NULL, 0, 0, NULL, 0, false, NULL)
 
@@ -97,6 +105,12 @@ struct mfd_cell {
 	/* Set to 'true' to use 'of_reg' (above) - allows for of_reg=0 */
 	bool use_of_reg;
 
+	/*
+	 * Set to 'true' to share the OF node of the parent, if the cell is
+	 * described by it rather than by a node of its own
+	 */
+	bool use_parent_of_node;
+
 	/*
 	 * These resources can be specified relative to the parent device.
 	 * For accessing hardware you should use resources from the platform dev

-- 
2.47.3

