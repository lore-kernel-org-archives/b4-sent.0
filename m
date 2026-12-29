From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:29 +0200
Subject: [PATCH RFC v2 33/55] leds: rgb: leds-qcom-lpg: Support SDAM
 described by the NVMEM cells
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-33-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=5935;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=wGhO4EBvdp1I+S6V3Ud407LwprrIu4QCLn0Px8u1Z7E=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91OpTXrYYikeICjT1SNj0MteGw4jiZc+tHt9
 HC4ytKNd3OJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdTgAKCRCLPIo+Aiko
 1Z6+B/9/vzEJSXGjXBZBCy+KeYlJaAvRuqW19+PI4qSLHesYsESfinXZmvj18W0Vj8Ot9eu0Nsr
 eSk4m/ObcLHRYD841RjKGTCD41J2WyR3tvDQvmPz+sprBg5tJ4iIWQTIZ3RQk5VXBKeF00jiong
 cPRwotRw+awT0Dt1Qy0ltGIhNzPQiRhpyuF3B9nQtgWJ+ShtgBstOVqku+TcZXfBLSo0xojYDFu
 pjKni4eImYNhc6S7XUSIjuHTQndB9Y66QwN6aJFppkPRAdW/BfwqUQC7TSuEFfqhSatvlIzlKMJ
 WLSrMgM55q2jZD7/w9pGPiQX45AknMLqVueafCfm9z4Tji3e
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver expects each SDAM module to be a separate NVMEM device. The
PMICs described by a single node have one NVMEM device for all SDAM
modules, so the driver can't tell which part of it should be used. The PBS
trigger registers are not accessible through that device either.

Get the modules from the NVMEM cells, if they are present, and use the
function provided by the SDAM driver to control the trigger. Use the cells
only to find the location of the module and write individual bytes: the
module also contains the counters updated by the PMIC, so it can't be
written as a whole. Reject the registers outside of the cell, as the
device of a single module does, since they belong to another module.

Existing DTs, which use the nvmem property, are handled as before.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/leds/rgb/Kconfig         |  1 +
 drivers/leds/rgb/leds-qcom-lpg.c | 63 ++++++++++++++++++++++++++++++++--------
 2 files changed, 52 insertions(+), 12 deletions(-)

diff --git a/drivers/leds/rgb/Kconfig b/drivers/leds/rgb/Kconfig
index 309282ea7401..423fe6643ea3 100644
--- a/drivers/leds/rgb/Kconfig
+++ b/drivers/leds/rgb/Kconfig
@@ -117,6 +117,7 @@ config LEDS_QCOM_LPG
 	tristate "LED support for Qualcomm LPG"
 	depends on OF
 	depends on PWM
+	depends on NVMEM_SPMI_SDAM || !NVMEM_SPMI_SDAM
 	depends on QCOM_PBS || !QCOM_PBS
 	depends on SPMI
 	help
diff --git a/drivers/leds/rgb/leds-qcom-lpg.c b/drivers/leds/rgb/leds-qcom-lpg.c
index 2d85a8d33a4c..ac61e49cc6a0 100644
--- a/drivers/leds/rgb/leds-qcom-lpg.c
+++ b/drivers/leds/rgb/leds-qcom-lpg.c
@@ -16,6 +16,7 @@
 #include <linux/regmap.h>
 #include <linux/slab.h>
 #include <linux/soc/qcom/qcom-pbs.h>
+#include <linux/soc/qcom/qcom-spmi-sdam.h>
 
 #define LPG_SUBTYPE_REG		0x05
 #define  LPG_SUBTYPE_LPG	0x2
@@ -170,9 +171,15 @@ struct lpg_led {
 /**
  * struct lpg_sdam - SDAM module used by the LPG
  * @nvmem:	NVMEM device providing the module
+ * @cell:	NVMEM cell covering the module, NULL if @nvmem is a single module
+ * @offset:	offset of @cell in @nvmem
+ * @size:	size of @cell
  */
 struct lpg_sdam {
 	struct nvmem_device *nvmem;
+	struct nvmem_cell *cell;
+	unsigned int offset;
+	size_t size;
 };
 
 /**
@@ -260,12 +267,27 @@ struct lpg_data {
 
 static int lpg_sdam_write(struct lpg_sdam *sdam, unsigned int reg, u8 val)
 {
+	if (sdam->cell) {
+		if (reg < SDAM_START_BASE || reg - SDAM_START_BASE >= sdam->size)
+			return -EINVAL;
+
+		reg += sdam->offset - SDAM_START_BASE;
+	}
+
 	return nvmem_device_write(sdam->nvmem, reg, 1, &val);
 }
 
+static int lpg_sdam_set_pbs_trigger(struct lpg_sdam *sdam, bool enable)
+{
+	if (sdam->cell)
+		return qcom_sdam_set_pbs_trigger(sdam->cell, enable);
+
+	return lpg_sdam_write(sdam, enable ? SDAM_PBS_TRIG_SET : SDAM_PBS_TRIG_CLR,
+			      PBS_SW_TRIG_BIT);
+}
+
 static int lpg_clear_pbs_trigger(struct lpg *lpg, unsigned int lut_mask)
 {
-	u8 val = 0;
 	int rc;
 
 	if (!lpg->chan_sdam.nvmem)
@@ -273,13 +295,12 @@ static int lpg_clear_pbs_trigger(struct lpg *lpg, unsigned int lut_mask)
 
 	lpg->pbs_en_bitmap &= (~lut_mask);
 	if (!lpg->pbs_en_bitmap) {
-		rc = lpg_sdam_write(&lpg->chan_sdam, SDAM_REG_PBS_SEQ_EN, val);
+		rc = lpg_sdam_write(&lpg->chan_sdam, SDAM_REG_PBS_SEQ_EN, 0);
 		if (rc < 0)
 			return rc;
 
 		if (lpg->lut_sdam.nvmem) {
-			val = PBS_SW_TRIG_BIT;
-			rc = lpg_sdam_write(&lpg->chan_sdam, SDAM_PBS_TRIG_CLR, val);
+			rc = lpg_sdam_set_pbs_trigger(&lpg->chan_sdam, false);
 			if (rc < 0)
 				return rc;
 		}
@@ -302,7 +323,7 @@ static int lpg_set_pbs_trigger(struct lpg *lpg, unsigned int lut_mask)
 			return rc;
 
 		if (lpg->lut_sdam.nvmem) {
-			rc = lpg_sdam_write(&lpg->chan_sdam, SDAM_PBS_TRIG_SET, val);
+			rc = lpg_sdam_set_pbs_trigger(&lpg->chan_sdam, true);
 			if (rc < 0)
 				return rc;
 		} else {
@@ -1560,21 +1581,39 @@ static int lpg_init_lut(struct lpg *lpg)
 	return 0;
 }
 
+static int lpg_get_sdam(struct lpg *lpg, struct lpg_sdam *sdam, const char *id)
+{
+	if (!of_property_present(lpg->dev->of_node, "nvmem-cells")) {
+		sdam->nvmem = devm_nvmem_device_get(lpg->dev, id);
+		return PTR_ERR_OR_ZERO(sdam->nvmem);
+	}
+
+	sdam->cell = devm_nvmem_cell_get(lpg->dev, id);
+	if (IS_ERR(sdam->cell))
+		return PTR_ERR(sdam->cell);
+
+	sdam->nvmem = nvmem_cell_device(sdam->cell, &sdam->offset, &sdam->size);
+
+	return PTR_ERR_OR_ZERO(sdam->nvmem);
+}
+
 static int lpg_init_sdam(struct lpg *lpg)
 {
 	int i, sdam_count, rc;
 	u8 val = 0;
 
-	sdam_count = of_property_count_strings(lpg->dev->of_node, "nvmem-names");
+	sdam_count = of_property_count_strings(lpg->dev->of_node, "nvmem-cell-names");
+	if (sdam_count <= 0)
+		sdam_count = of_property_count_strings(lpg->dev->of_node, "nvmem-names");
 	if (sdam_count <= 0)
 		return 0;
 	if (sdam_count > SDAM_MAX_DEVICES)
 		return -EINVAL;
 
 	/* Get the 1st SDAM device for LPG/LUT config */
-	lpg->chan_sdam.nvmem = devm_nvmem_device_get(lpg->dev, "lpg_chan_sdam");
-	if (IS_ERR(lpg->chan_sdam.nvmem))
-		return dev_err_probe(lpg->dev, PTR_ERR(lpg->chan_sdam.nvmem),
+	rc = lpg_get_sdam(lpg, &lpg->chan_sdam, "lpg_chan_sdam");
+	if (rc)
+		return dev_err_probe(lpg->dev, rc,
 				"Failed to get LPG chan SDAM device\n");
 
 	if (sdam_count == 1) {
@@ -1585,9 +1624,9 @@ static int lpg_init_sdam(struct lpg *lpg)
 					"Failed to get PBS client device\n");
 	} else if (sdam_count == 2) {
 		/* Get the 2nd SDAM device for LUT pattern */
-		lpg->lut_sdam.nvmem = devm_nvmem_device_get(lpg->dev, "lut_sdam");
-		if (IS_ERR(lpg->lut_sdam.nvmem))
-			return dev_err_probe(lpg->dev, PTR_ERR(lpg->lut_sdam.nvmem),
+		rc = lpg_get_sdam(lpg, &lpg->lut_sdam, "lut_sdam");
+		if (rc)
+			return dev_err_probe(lpg->dev, rc,
 					"Failed to get LPG LUT SDAM device\n");
 	}
 

-- 
2.47.3

