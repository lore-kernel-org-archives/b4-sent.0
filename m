From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:09 +0200
Subject: [PATCH RFC v2 13/55] soc: qcom: spmi-pmic: Add a helper to get the
 base of a function
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-13-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2127;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=jVSguLv0JrzjMLtxhVS+se0xgincqLTwpuAYmY8SQls=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM90weWTliUELuiZ1R31zRglLPIzd1Tm/0+/HL
 PpeSPRTSviJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdMAAKCRCLPIo+Aiko
 1bqXB/9QV0nD358//ipakpXJVuvQylyGFMTxhCNXf5Skq/+lgWKoVJN3MlspQ3TOMiTtNFJqGRy
 PY42RUAmkAox/cufyY8t5CMFprFSjAg1Guhp2z/kac8dPX8fgIn2/89vb4+9juvTpt7h+9Tdfc/
 ZTjjyLdlmdo8B47/KUFCRvF/gZHquLPv+UHLgmKHmdgqzpw/g5y+F3le2xLs+wmptxJzs3cnYCt
 v0fkSSZdiNdOEKp8wNZEpxGT0q/sD0uGQtJGl6YPW5Nj1HsmjaxQRAUoWOdDgxsmukTGe8NZWhg
 sh2EuqWx0iyP4yazhSRCcmA5H43DtUmPW6Mqn2w4zDpG9cIZ
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Drivers for the functions of the SPMI PMICs get the register base from
the device node of the function. If the PMIC driver instantiates the
function on its own, the device either has a node with just the board
configuration or shares the node with the PMIC. In the latter case the
reg property is the bus address of the PMIC rather than the address of
the function.

Add a helper which gets the base from the resources of the platform
device, if there are any, and falls back to the device node otherwise.
It depends neither on the bus used by the PMIC nor on the driver which
created the device.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 include/soc/qcom/qcom-spmi-pmic.h | 29 +++++++++++++++++++++++++++++
 1 file changed, 29 insertions(+)

diff --git a/include/soc/qcom/qcom-spmi-pmic.h b/include/soc/qcom/qcom-spmi-pmic.h
index 997fa18d70fe..29dc46ccb5de 100644
--- a/include/soc/qcom/qcom-spmi-pmic.h
+++ b/include/soc/qcom/qcom-spmi-pmic.h
@@ -7,6 +7,9 @@
 #define __QCOM_SPMI_PMIC_H__
 
 #include <linux/device.h>
+#include <linux/ioport.h>
+#include <linux/of.h>
+#include <linux/platform_device.h>
 
 #define COMMON_SUBTYPE		0x00
 #define PM8941_SUBTYPE		0x01
@@ -85,4 +88,30 @@ struct qcom_spmi_pmic {
 
 const struct qcom_spmi_pmic *qcom_pmic_get(struct device *dev);
 
+/**
+ * qcom_pmic_get_base() - Get base address of the PMIC function
+ * @pdev: the PMIC function device
+ * @index: index of the register block
+ * @base: returned base address
+ *
+ * Return: 0 on success or a negative error code.
+ */
+static inline int qcom_pmic_get_base(struct platform_device *pdev, unsigned int index,
+				     u32 *base)
+{
+	struct resource *res;
+
+	res = platform_get_resource(pdev, IORESOURCE_REG, index);
+	if (res) {
+		*base = res->start;
+		return 0;
+	}
+
+	/* The reg property is the bus address of the PMIC in such a case */
+	if (dev_of_node_reused(&pdev->dev))
+		return -ENXIO;
+
+	return of_property_read_u32_index(pdev->dev.of_node, "reg", index, base);
+}
+
 #endif /* __QCOM_SPMI_PMIC_H__ */

-- 
2.47.3

