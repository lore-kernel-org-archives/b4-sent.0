From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:28 +0200
Subject: [PATCH RFC v2 32/55] leds: rgb: leds-qcom-lpg: Wrap the writes to
 SDAM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-32-93df25316059@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=10624;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=rIddyMUMAMzPUf32JWxrMgW2wItIIHT9/wJNT8kxmdg=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM91NqQMGqPSI37V8onsyYxeecEet5rQQvucCT
 AMzCzjVVQiJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdTQAKCRCLPIo+Aiko
 1W8QB/9FY6C81wu1LcuA39M8cnuvHOeW69O0xaRJX+dAPP0az7CupQlHC1jETPjZAMPB0TIU3GH
 JZTogXUHaZCmBe51ADTsi9A6jYCX9mxVBCXcIa9vy52tzPNaCbYAEv6l1q4hi5RcB1F7y6RxGh2
 IGuPMmfO3aKHtuKBrwVn+rRdr/6XhUXmJkqzBhNsO0Xc8oSpG/yxARq+7qXPylXIx4ZY4rJu1Yr
 qYiqosp2gOR7I4vDd9bz0ALlDHebMJ+lHOtzs9gzCJR5qFbQQ7qKkaCCWncVUrrBnSWfPOXquPy
 tNTVg00aMf93TseemK25Iw1SihpL7pYMRiioboy2tGVZoKL+
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver writes to the SDAM modules by passing the register offsets
directly to nvmem_device_write(). This relies on the module being an NVMEM
device of its own and on the offsets in this device being the register
offsets, making it impossible to support any other way of describing the
SDAM.

Add a structure describing the SDAM module and a function for writing to
it. No functional changes.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/leds/rgb/leds-qcom-lpg.c | 100 +++++++++++++++++++++++----------------
 1 file changed, 58 insertions(+), 42 deletions(-)

diff --git a/drivers/leds/rgb/leds-qcom-lpg.c b/drivers/leds/rgb/leds-qcom-lpg.c
index ee49418f97c3..2d85a8d33a4c 100644
--- a/drivers/leds/rgb/leds-qcom-lpg.c
+++ b/drivers/leds/rgb/leds-qcom-lpg.c
@@ -167,6 +167,14 @@ struct lpg_led {
 	struct lpg_channel *channels[] __counted_by(num_channels);
 };
 
+/**
+ * struct lpg_sdam - SDAM module used by the LPG
+ * @nvmem:	NVMEM device providing the module
+ */
+struct lpg_sdam {
+	struct nvmem_device *nvmem;
+};
+
 /**
  * struct lpg - LPG device context
  * @dev:	pointer to LPG device
@@ -178,8 +186,8 @@ struct lpg_led {
  * @lut_size:	number of entries in the LUT block
  * @lut_bitmap:	allocation bitmap for LUT entries
  * @pbs_dev:	PBS device
- * @lpg_chan_sdam:	LPG SDAM peripheral device
- * @lut_sdam:	LUT SDAM peripheral device
+ * @chan_sdam:	SDAM with the per-channel data (optional)
+ * @lut_sdam:	SDAM with the LUT (optional)
  * @pbs_en_bitmap:	bitmap for tracking PBS triggers
  * @triled_base: base address of the TRILED block (optional)
  * @triled_src:	power-source for the TRILED
@@ -203,8 +211,8 @@ struct lpg {
 	unsigned long *lut_bitmap;
 
 	struct pbs_dev *pbs_dev;
-	struct nvmem_device *lpg_chan_sdam;
-	struct nvmem_device *lut_sdam;
+	struct lpg_sdam chan_sdam;
+	struct lpg_sdam lut_sdam;
 	unsigned long pbs_en_bitmap;
 
 	u32 triled_base;
@@ -250,23 +258,28 @@ struct lpg_data {
 
 #define PBS_SW_TRIG_BIT		BIT(0)
 
+static int lpg_sdam_write(struct lpg_sdam *sdam, unsigned int reg, u8 val)
+{
+	return nvmem_device_write(sdam->nvmem, reg, 1, &val);
+}
+
 static int lpg_clear_pbs_trigger(struct lpg *lpg, unsigned int lut_mask)
 {
 	u8 val = 0;
 	int rc;
 
-	if (!lpg->lpg_chan_sdam)
+	if (!lpg->chan_sdam.nvmem)
 		return 0;
 
 	lpg->pbs_en_bitmap &= (~lut_mask);
 	if (!lpg->pbs_en_bitmap) {
-		rc = nvmem_device_write(lpg->lpg_chan_sdam, SDAM_REG_PBS_SEQ_EN, 1, &val);
+		rc = lpg_sdam_write(&lpg->chan_sdam, SDAM_REG_PBS_SEQ_EN, val);
 		if (rc < 0)
 			return rc;
 
-		if (lpg->lut_sdam) {
+		if (lpg->lut_sdam.nvmem) {
 			val = PBS_SW_TRIG_BIT;
-			rc = nvmem_device_write(lpg->lpg_chan_sdam, SDAM_PBS_TRIG_CLR, 1, &val);
+			rc = lpg_sdam_write(&lpg->chan_sdam, SDAM_PBS_TRIG_CLR, val);
 			if (rc < 0)
 				return rc;
 		}
@@ -280,16 +293,16 @@ static int lpg_set_pbs_trigger(struct lpg *lpg, unsigned int lut_mask)
 	u8 val = PBS_SW_TRIG_BIT;
 	int rc;
 
-	if (!lpg->lpg_chan_sdam)
+	if (!lpg->chan_sdam.nvmem)
 		return 0;
 
 	if (!lpg->pbs_en_bitmap) {
-		rc = nvmem_device_write(lpg->lpg_chan_sdam, SDAM_REG_PBS_SEQ_EN, 1, &val);
+		rc = lpg_sdam_write(&lpg->chan_sdam, SDAM_REG_PBS_SEQ_EN, val);
 		if (rc < 0)
 			return rc;
 
-		if (lpg->lut_sdam) {
-			rc = nvmem_device_write(lpg->lpg_chan_sdam, SDAM_PBS_TRIG_SET, 1, &val);
+		if (lpg->lut_sdam.nvmem) {
+			rc = lpg_sdam_write(&lpg->chan_sdam, SDAM_PBS_TRIG_SET, val);
 			if (rc < 0)
 				return rc;
 		} else {
@@ -307,10 +320,10 @@ static int lpg_sdam_configure_triggers(struct lpg_channel *chan, u8 set_trig)
 {
 	u32 addr = SDAM_LUT_EN_OFFSET + chan->sdam_offset;
 
-	if (!chan->lpg->lpg_chan_sdam)
+	if (!chan->lpg->chan_sdam.nvmem)
 		return 0;
 
-	return nvmem_device_write(chan->lpg->lpg_chan_sdam, addr, 1, &set_trig);
+	return lpg_sdam_write(&chan->lpg->chan_sdam, addr, set_trig);
 }
 
 static int triled_set(struct lpg *lpg, unsigned int mask, unsigned int enable)
@@ -344,12 +357,12 @@ static int lpg_lut_store_sdam(struct lpg *lpg, struct led_pattern *pattern,
 	for (i = 0; i < len; i++) {
 		brightness = pattern[i].brightness;
 
-		if (lpg->lut_sdam) {
+		if (lpg->lut_sdam.nvmem) {
 			addr = SDAM_LUT_SDAM_LUT_PATTERN_OFFSET + i + idx;
-			rc = nvmem_device_write(lpg->lut_sdam, addr, 1, &brightness);
+			rc = lpg_sdam_write(&lpg->lut_sdam, addr, brightness);
 		} else {
 			addr = SDAM_LPG_SDAM_LUT_PATTERN_OFFSET + i + idx;
-			rc = nvmem_device_write(lpg->lpg_chan_sdam, addr, 1, &brightness);
+			rc = lpg_sdam_write(&lpg->chan_sdam, addr, brightness);
 		}
 
 		if (rc < 0)
@@ -617,7 +630,6 @@ static void lpg_apply_pwm_value(struct lpg_channel *chan)
 
 static void lpg_sdam_apply_lut_control(struct lpg_channel *chan)
 {
-	struct nvmem_device *lpg_chan_sdam = chan->lpg->lpg_chan_sdam;
 	unsigned int lo_idx = chan->pattern_lo_idx;
 	unsigned int hi_idx = chan->pattern_hi_idx;
 	u8 val = 0, conf = 0, lut_offset = 0;
@@ -632,28 +644,31 @@ static void lpg_sdam_apply_lut_control(struct lpg_channel *chan)
 
 	if (!chan->ramp_oneshot)
 		conf |= LPG_PATTERN_CONFIG_REPEAT;
-	if (chan->ramp_hi_pause_ms && lpg->lut_sdam)
+	if (chan->ramp_hi_pause_ms && lpg->lut_sdam.nvmem)
 		conf |= LPG_PATTERN_CONFIG_PAUSE_HI;
-	if (chan->ramp_lo_pause_ms && lpg->lut_sdam)
+	if (chan->ramp_lo_pause_ms && lpg->lut_sdam.nvmem)
 		conf |= LPG_PATTERN_CONFIG_PAUSE_LO;
 
-	if (lpg->lut_sdam) {
+	if (lpg->lut_sdam.nvmem) {
 		lut_offset = SDAM_LUT_SDAM_LUT_PATTERN_OFFSET - SDAM_START_BASE;
 		hi_idx += lut_offset;
 		lo_idx += lut_offset;
 	}
 
-	nvmem_device_write(lpg_chan_sdam, SDAM_PBS_SCRATCH_LUT_COUNTER_OFFSET + chan->sdam_offset, 1, &val);
-	nvmem_device_write(lpg_chan_sdam, SDAM_PATTERN_CONFIG_OFFSET + chan->sdam_offset, 1, &conf);
-	nvmem_device_write(lpg_chan_sdam, SDAM_END_INDEX_OFFSET + chan->sdam_offset, 1, &hi_idx);
-	nvmem_device_write(lpg_chan_sdam, SDAM_START_INDEX_OFFSET + chan->sdam_offset, 1, &lo_idx);
+	lpg_sdam_write(&lpg->chan_sdam,
+		       SDAM_PBS_SCRATCH_LUT_COUNTER_OFFSET + chan->sdam_offset, val);
+	lpg_sdam_write(&lpg->chan_sdam, SDAM_PATTERN_CONFIG_OFFSET + chan->sdam_offset, conf);
+	lpg_sdam_write(&lpg->chan_sdam, SDAM_END_INDEX_OFFSET + chan->sdam_offset, hi_idx);
+	lpg_sdam_write(&lpg->chan_sdam, SDAM_START_INDEX_OFFSET + chan->sdam_offset, lo_idx);
 
 	val = RAMP_STEP_DURATION(chan->ramp_tick_ms);
-	nvmem_device_write(lpg_chan_sdam, SDAM_REG_RAMP_STEP_DURATION, 1, &val);
+	lpg_sdam_write(&lpg->chan_sdam, SDAM_REG_RAMP_STEP_DURATION, val);
 
-	if (lpg->lut_sdam) {
-		nvmem_device_write(lpg_chan_sdam, SDAM_PAUSE_HI_MULTIPLIER_OFFSET + chan->sdam_offset, 1, &hi_pause);
-		nvmem_device_write(lpg_chan_sdam, SDAM_PAUSE_LO_MULTIPLIER_OFFSET + chan->sdam_offset, 1, &lo_pause);
+	if (lpg->lut_sdam.nvmem) {
+		lpg_sdam_write(&lpg->chan_sdam,
+			       SDAM_PAUSE_HI_MULTIPLIER_OFFSET + chan->sdam_offset, hi_pause);
+		lpg_sdam_write(&lpg->chan_sdam,
+			       SDAM_PAUSE_LO_MULTIPLIER_OFFSET + chan->sdam_offset, lo_pause);
 	}
 
 }
@@ -792,7 +807,7 @@ static void lpg_apply(struct lpg_channel *chan)
 	lpg_apply_pwm_value(chan);
 	lpg_apply_control(chan);
 	lpg_apply_sync(chan);
-	if (chan->lpg->lpg_chan_sdam)
+	if (chan->lpg->chan_sdam.nvmem)
 		lpg_sdam_apply_lut_control(chan);
 	else
 		lpg_apply_lut_control(chan);
@@ -1087,7 +1102,7 @@ static int lpg_pattern_set(struct lpg_led *led, struct led_pattern *led_pattern,
 	 * SDAM-based devices without dedicated LUT SDAM require equal
 	 * duration of all steps.
 	 */
-	if (lpg->lut_base || lpg->lut_sdam) {
+	if (lpg->lut_base || lpg->lut_sdam.nvmem) {
 		lo_pause = pattern[0].delta_t;
 		hi_pause = pattern[actual_len - 1].delta_t;
 	} else {
@@ -1424,7 +1439,7 @@ static int lpg_add_led(struct lpg *lpg, struct fwnode_handle *fw)
 		cdev->blink_set = lpg_blink_mc_set;
 
 		/* Register pattern accessors if we have a LUT block or when using PPG */
-		if (lpg->lut_base || lpg->lpg_chan_sdam) {
+		if (lpg->lut_base || lpg->chan_sdam.nvmem) {
 			cdev->pattern_set = lpg_pattern_mc_set;
 			cdev->pattern_clear = lpg_pattern_mc_clear;
 		}
@@ -1438,7 +1453,7 @@ static int lpg_add_led(struct lpg *lpg, struct fwnode_handle *fw)
 		cdev->blink_set = lpg_blink_single_set;
 
 		/* Register pattern accessors if we have a LUT block or when using PPG */
-		if (lpg->lut_base || lpg->lpg_chan_sdam) {
+		if (lpg->lut_base || lpg->chan_sdam.nvmem) {
 			cdev->pattern_set = lpg_pattern_single_set;
 			cdev->pattern_clear = lpg_pattern_single_clear;
 		}
@@ -1447,7 +1462,7 @@ static int lpg_add_led(struct lpg *lpg, struct fwnode_handle *fw)
 	if (!fwnode_property_read_string(fw, "linux,default-trigger", &trigger))
 		cdev->default_trigger = trigger;
 
-	if (lpg->lpg_chan_sdam)
+	if (lpg->chan_sdam.nvmem)
 		cdev->max_brightness = PPG_MAX_LED_BRIGHTNESS;
 	else
 		cdev->max_brightness = LPG_RESOLUTION_9BIT - 1;
@@ -1557,9 +1572,9 @@ static int lpg_init_sdam(struct lpg *lpg)
 		return -EINVAL;
 
 	/* Get the 1st SDAM device for LPG/LUT config */
-	lpg->lpg_chan_sdam = devm_nvmem_device_get(lpg->dev, "lpg_chan_sdam");
-	if (IS_ERR(lpg->lpg_chan_sdam))
-		return dev_err_probe(lpg->dev, PTR_ERR(lpg->lpg_chan_sdam),
+	lpg->chan_sdam.nvmem = devm_nvmem_device_get(lpg->dev, "lpg_chan_sdam");
+	if (IS_ERR(lpg->chan_sdam.nvmem))
+		return dev_err_probe(lpg->dev, PTR_ERR(lpg->chan_sdam.nvmem),
 				"Failed to get LPG chan SDAM device\n");
 
 	if (sdam_count == 1) {
@@ -1570,9 +1585,9 @@ static int lpg_init_sdam(struct lpg *lpg)
 					"Failed to get PBS client device\n");
 	} else if (sdam_count == 2) {
 		/* Get the 2nd SDAM device for LUT pattern */
-		lpg->lut_sdam = devm_nvmem_device_get(lpg->dev, "lut_sdam");
-		if (IS_ERR(lpg->lut_sdam))
-			return dev_err_probe(lpg->dev, PTR_ERR(lpg->lut_sdam),
+		lpg->lut_sdam.nvmem = devm_nvmem_device_get(lpg->dev, "lut_sdam");
+		if (IS_ERR(lpg->lut_sdam.nvmem))
+			return dev_err_probe(lpg->dev, PTR_ERR(lpg->lut_sdam.nvmem),
 					"Failed to get LPG LUT SDAM device\n");
 	}
 
@@ -1580,8 +1595,9 @@ static int lpg_init_sdam(struct lpg *lpg)
 		struct lpg_channel *chan = &lpg->channels[i];
 
 		if (chan->sdam_offset) {
-			rc = nvmem_device_write(lpg->lpg_chan_sdam,
-				SDAM_PBS_SCRATCH_LUT_COUNTER_OFFSET + chan->sdam_offset, 1, &val);
+			rc = lpg_sdam_write(&lpg->chan_sdam,
+					    SDAM_PBS_SCRATCH_LUT_COUNTER_OFFSET + chan->sdam_offset,
+					    val);
 			if (rc < 0)
 				return rc;
 

-- 
2.47.3

