From: Devon Openheim <devopenm@proton.me>
Date: Mon, 21 Dec 2026 12:39:40 +0100
Subject: [PATCH v2 2/4] leds: flash: leds-qcom-flash: Introduce hardware
 operations structure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-pmi8950-flash-led-v2-2-03eea740e2b6@proton.me>
References: <20261221-pmi8950-flash-led-v2-0-03eea740e2b6@proton.me>
In-Reply-To: <20261221-pmi8950-flash-led-v2-0-03eea740e2b6@proton.me>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Fenglin Wu <quic_fenglinw@quicinc.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797853179; l=25324;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=AIUqopvsPpBKuECLUqJeSvoLgYP2SlR5ta8z9aUd9V4=;
 b=bTkQW9zXE2YpDGVg4ZdsrcLJE+JQOCk/pi7vCttVluBxEScx26aORiuupA2AiiuXXfhyDBHvd
 7QXUzcwxk1CD0PYxaavNOTjOwj7g4/ZrnxnJbNBWv53YCqSDmrCEgEC
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Factor out the hardware-specific register programming for 3-channel and
4-channel MVFLASH controllers behind a qcom_flash_hw_ops structure and
per-controller current/resolution limits, and add a shutdown callback so
active flash channels are disabled on remove and system shutdown.

This prepares the driver to support older 2-channel Qualcomm SPMI flash
controllers (such as PMI8950) that have a different register layout and
current resolution without complicating the existing MVFLASH paths.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/leds/flash/leds-qcom-flash.c | 421 +++++++++++++++++++++++++----------
 1 file changed, 306 insertions(+), 115 deletions(-)

diff --git a/drivers/leds/flash/leds-qcom-flash.c b/drivers/leds/flash/leds-qcom-flash.c
index 4e62a210c..3e6580c1a 100644
--- a/drivers/leds/flash/leds-qcom-flash.c
+++ b/drivers/leds/flash/leds-qcom-flash.c
@@ -7,6 +7,7 @@
 #include <linux/bits.h>
 #include <linux/leds.h>
 #include <linux/led-class-flash.h>
+#include <linux/math.h>
 #include <linux/module.h>
 #include <linux/platform_device.h>
 #include <linux/property.h>
@@ -86,6 +87,12 @@
 #define OTST2_MAX_CURRENT_MA		500
 #define OTST3_MAX_CURRENT_MA		200
 
+#define MVFLASH_FAULTS			(LED_FAULT_INPUT_VOLTAGE | \
+					 LED_FAULT_OVER_CURRENT | \
+					 LED_FAULT_SHORT_CIRCUIT | \
+					 LED_FAULT_OVER_TEMPERATURE | \
+					 LED_FAULT_TIMEOUT)
+
 enum hw_type {
 	QCOM_MVFLASH_3CH,
 	QCOM_MVFLASH_4CH,
@@ -165,31 +172,58 @@ static const struct reg_field mvflash_4ch_regs[REG_MAX_COUNT] = {
 	[REG_TORCH_CLAMP]	= REG_FIELD(0xed, 0, 6),
 };
 
+struct qcom_flash_data;
+struct qcom_flash_led;
+
+struct qcom_flash_hw_ops {
+	int (*init)(struct device *dev, struct qcom_flash_data *flash_data);
+	int (*flash_strobe_set)(struct qcom_flash_led *led, bool state);
+	int (*flash_strobe_get)(struct qcom_flash_led *led, bool *state);
+	int (*flash_fault_get)(struct qcom_flash_led *led, u32 *fault);
+	int (*torch_brightness_set)(struct qcom_flash_led *led,
+				    enum led_brightness brightness);
+#if IS_ENABLED(CONFIG_V4L2_FLASH_LED_CLASS)
+	int (*external_strobe_set)(struct qcom_flash_led *led, bool enable);
+#endif
+	void (*shutdown)(struct qcom_flash_data *flash_data);
+};
+
 struct qcom_flash_data {
-	struct v4l2_flash	**v4l2_flash;
-	struct regmap_field     *r_fields[REG_MAX_COUNT];
-	struct mutex		lock;
-	enum hw_type		hw_type;
-	u32			total_ma;
-	u8			leds_count;
-	u8			max_channels;
-	u8			chan_en_bits;
-	u8			revision;
-	u8			torch_clamp;
+	struct v4l2_flash		**v4l2_flash;
+	struct qcom_flash_led		*leds;
+	struct regmap			*regmap;
+	struct regmap_field		*r_fields[REG_MAX_COUNT];
+	const struct qcom_flash_hw_ops	*hw_ops;
+	struct mutex			lock; /* protects HW state and current accounting */
+	enum hw_type			hw_type;
+	u32				reg_base;
+	u32				total_ma;
+	u32				torch_ires_ua;
+	u32				max_flash_current_ua;
+	u32				max_torch_current_ua;
+	u32				max_total_current_ua;
+	u32				flash_faults;
+	u8				leds_count;
+	u8				max_channels;
+	u8				chan_en_bits;
+	u8				revision;
+	u8				torch_clamp;
+	bool				shutting_down;
 };
 
 struct qcom_flash_led {
 	struct qcom_flash_data		*flash_data;
 	struct led_classdev_flash	flash;
-	u32				max_flash_current_ma;
-	u32				max_torch_current_ma;
+	u32				max_flash_current_ua;
+	u32				max_torch_current_ua;
 	u32				max_timeout_ms;
-	u32				flash_current_ma;
+	u32				flash_current_ua;
 	u32				flash_timeout_ms;
 	u32				current_in_use_ma;
 	u8				*chan_id;
 	u8				chan_count;
 	bool				enabled;
+	bool				registered;
 };
 
 static int set_flash_module_en(struct qcom_flash_led *led, bool en)
@@ -202,6 +236,11 @@ static int set_flash_module_en(struct qcom_flash_led *led, bool en)
 		led_mask |= BIT(led->chan_id[i]);
 
 	mutex_lock(&flash_data->lock);
+	if (en && flash_data->shutting_down) {
+		mutex_unlock(&flash_data->lock);
+		return -ESHUTDOWN;
+	}
+
 	if (en)
 		flash_data->chan_en_bits |= led_mask;
 	else
@@ -223,6 +262,11 @@ static int update_allowed_flash_current(struct qcom_flash_led *led, u32 *current
 	int rc = 0;
 
 	mutex_lock(&flash_data->lock);
+	if (strobe && flash_data->shutting_down) {
+		rc = -ESHUTDOWN;
+		goto unlock;
+	}
+
 	/*
 	 * Put previously allocated current into allowed budget in either of these two cases:
 	 * 1) LED is disabled;
@@ -317,7 +361,7 @@ static int update_allowed_flash_current(struct qcom_flash_led *led, u32 *current
 	flash_data->total_ma += led->current_in_use_ma;
 
 	dev_dbg(led->flash.led_cdev.dev, "allowed flash current: %dmA, total current: %dmA\n",
-					led->current_in_use_ma, flash_data->total_ma);
+		led->current_in_use_ma, flash_data->total_ma);
 
 restore:
 	/* Restore to default thermal threshold settings */
@@ -377,7 +421,7 @@ static int set_flash_current(struct qcom_flash_led *led, u32 current_ma, enum le
 				(FLASH_IRES_5MA_VAL_4CH << shift));
 		} else {
 			dev_err(led->flash.led_cdev.dev,
-					"HW type %d is not supported\n", flash_data->hw_type);
+				"HW type %d is not supported\n", flash_data->hw_type);
 			return -EOPNOTSUPP;
 		}
 	}
@@ -417,6 +461,12 @@ static int set_flash_strobe(struct qcom_flash_led *led, enum led_strobe strobe,
 	u8 strobe_sel, chan_en, chan_id, chan_mask = 0;
 	int rc, i;
 
+	mutex_lock(&flash_data->lock);
+	if (state && flash_data->shutting_down) {
+		rc = -ESHUTDOWN;
+		goto unlock;
+	}
+
 	/* Set SW strobe config for all channels connected to the LED */
 	for (i = 0; i < led->chan_count; i++) {
 		chan_id = led->chan_id[i];
@@ -430,10 +480,10 @@ static int set_flash_strobe(struct qcom_flash_led *led, enum led_strobe strobe,
 			FIELD_PREP(FLASH_HW_STROBE_TRIGGER_SEL_BIT, STROBE_LEVEL_TRIGGER_VAL) |
 			FIELD_PREP(FLASH_STROBE_POLARITY_BIT, STROBE_ACTIVE_HIGH_VAL);
 
-		rc = regmap_fields_write(
-				flash_data->r_fields[REG_CHAN_STROBE], chan_id, strobe_sel);
+		rc = regmap_fields_write(flash_data->r_fields[REG_CHAN_STROBE],
+					 chan_id, strobe_sel);
 		if (rc)
-			return rc;
+			goto unlock;
 
 		chan_mask |= BIT(chan_id);
 	}
@@ -442,47 +492,35 @@ static int set_flash_strobe(struct qcom_flash_led *led, enum led_strobe strobe,
 	chan_en = state ? chan_mask : 0;
 	rc = regmap_field_update_bits(flash_data->r_fields[REG_CHAN_EN], chan_mask, chan_en);
 	if (rc)
-		return rc;
+		goto unlock;
 
 	led->enabled = state;
-	return 0;
-}
 
-static inline struct qcom_flash_led *flcdev_to_qcom_fled(struct led_classdev_flash *flcdev)
-{
-	return container_of(flcdev, struct qcom_flash_led, flash);
-}
-
-static int qcom_flash_brightness_set(struct led_classdev_flash *fled_cdev, u32 brightness)
-{
-	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
-
-	led->flash_current_ma = min_t(u32, led->max_flash_current_ma, brightness / UA_PER_MA);
-	return 0;
+unlock:
+	mutex_unlock(&flash_data->lock);
+	return rc;
 }
 
-static int qcom_flash_timeout_set(struct led_classdev_flash *fled_cdev, u32 timeout)
+static int qcom_mvflash_init(struct device *dev, struct qcom_flash_data *flash_data)
 {
-	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
-
-	led->flash_timeout_ms = timeout / USEC_PER_MSEC;
-	return 0;
+	return regmap_field_write(flash_data->r_fields[REG_TORCH_CLAMP],
+				  flash_data->torch_clamp);
 }
 
-static int qcom_flash_strobe_set(struct led_classdev_flash *fled_cdev, bool state)
+static int qcom_mvflash_strobe_set(struct qcom_flash_led *led, bool state)
 {
-	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
+	u32 current_ma = led->flash_current_ua / UA_PER_MA;
 	int rc;
 
 	rc = set_flash_strobe(led, SW_STROBE, false);
 	if (rc)
 		return rc;
 
-	rc = update_allowed_flash_current(led, &led->flash_current_ma, state);
+	rc = update_allowed_flash_current(led, &current_ma, state);
 	if (rc < 0)
 		return rc;
 
-	rc = set_flash_current(led, led->flash_current_ma, FLASH_MODE);
+	rc = set_flash_current(led, current_ma, FLASH_MODE);
 	if (rc)
 		return rc;
 
@@ -497,17 +535,14 @@ static int qcom_flash_strobe_set(struct led_classdev_flash *fled_cdev, bool stat
 	return set_flash_strobe(led, SW_STROBE, state);
 }
 
-static int qcom_flash_strobe_get(struct led_classdev_flash *fled_cdev, bool *state)
+static int qcom_mvflash_strobe_get(struct qcom_flash_led *led, bool *state)
 {
-	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
-
 	*state = led->enabled;
 	return 0;
 }
 
-static int qcom_flash_fault_get(struct led_classdev_flash *fled_cdev, u32 *fault)
+static int qcom_mvflash_fault_get(struct qcom_flash_led *led, u32 *fault)
 {
-	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
 	struct qcom_flash_data *flash_data = led->flash_data;
 	u8 shift, chan_id, chan_mask = 0;
 	u8 ot_mask = 0, oc_mask = 0, uv_mask = 0;
@@ -581,12 +616,11 @@ static int qcom_flash_fault_get(struct led_classdev_flash *fled_cdev, u32 *fault
 	return 0;
 }
 
-static int qcom_flash_led_brightness_set(struct led_classdev *led_cdev,
-					enum led_brightness brightness)
+static int qcom_mvflash_torch_set(struct qcom_flash_led *led,
+				  enum led_brightness brightness)
 {
-	struct led_classdev_flash *fled_cdev = lcdev_to_flcdev(led_cdev);
-	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
-	u32 current_ma = brightness * led->max_torch_current_ma / LED_FULL;
+	u32 current_ma = DIV_ROUND_CLOSEST(brightness * led->max_torch_current_ua,
+					   LED_FULL * UA_PER_MA);
 	bool enable = !!brightness;
 	int rc;
 
@@ -618,6 +652,96 @@ static int qcom_flash_led_brightness_set(struct led_classdev *led_cdev,
 	return set_flash_strobe(led, SW_STROBE, enable);
 }
 
+#if IS_ENABLED(CONFIG_V4L2_FLASH_LED_CLASS)
+static int qcom_mvflash_external_strobe_set(struct qcom_flash_led *led, bool enable)
+{
+	int rc;
+
+	rc = set_flash_module_en(led, enable);
+	if (rc)
+		return rc;
+
+	if (enable)
+		return set_flash_strobe(led, HW_STROBE, true);
+
+	return set_flash_strobe(led, SW_STROBE, false);
+}
+#endif
+
+static void qcom_mvflash_shutdown(struct qcom_flash_data *flash_data)
+{
+	mutex_lock(&flash_data->lock);
+	flash_data->shutting_down = true;
+	regmap_field_write(flash_data->r_fields[REG_CHAN_EN], 0);
+	regmap_field_write(flash_data->r_fields[REG_MODULE_EN], 0);
+	flash_data->chan_en_bits = 0;
+	flash_data->total_ma = 0;
+	mutex_unlock(&flash_data->lock);
+}
+
+static const struct qcom_flash_hw_ops qcom_mvflash_ops = {
+	.init = qcom_mvflash_init,
+	.flash_strobe_set = qcom_mvflash_strobe_set,
+	.flash_strobe_get = qcom_mvflash_strobe_get,
+	.flash_fault_get = qcom_mvflash_fault_get,
+	.torch_brightness_set = qcom_mvflash_torch_set,
+#if IS_ENABLED(CONFIG_V4L2_FLASH_LED_CLASS)
+	.external_strobe_set = qcom_mvflash_external_strobe_set,
+#endif
+	.shutdown = qcom_mvflash_shutdown,
+};
+
+static inline struct qcom_flash_led *flcdev_to_qcom_fled(struct led_classdev_flash *flcdev)
+{
+	return container_of(flcdev, struct qcom_flash_led, flash);
+}
+
+static int qcom_flash_brightness_set(struct led_classdev_flash *fled_cdev, u32 brightness)
+{
+	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
+
+	led->flash_current_ua = min_t(u32, led->max_flash_current_ua, brightness);
+	return 0;
+}
+
+static int qcom_flash_timeout_set(struct led_classdev_flash *fled_cdev, u32 timeout)
+{
+	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
+
+	led->flash_timeout_ms = timeout / USEC_PER_MSEC;
+	return 0;
+}
+
+static int qcom_flash_strobe_set(struct led_classdev_flash *fled_cdev, bool state)
+{
+	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
+
+	return led->flash_data->hw_ops->flash_strobe_set(led, state);
+}
+
+static int qcom_flash_strobe_get(struct led_classdev_flash *fled_cdev, bool *state)
+{
+	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
+
+	return led->flash_data->hw_ops->flash_strobe_get(led, state);
+}
+
+static int qcom_flash_fault_get(struct led_classdev_flash *fled_cdev, u32 *fault)
+{
+	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
+
+	return led->flash_data->hw_ops->flash_fault_get(led, fault);
+}
+
+static int qcom_flash_led_brightness_set(struct led_classdev *led_cdev,
+					 enum led_brightness brightness)
+{
+	struct led_classdev_flash *fled_cdev = lcdev_to_flcdev(led_cdev);
+	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
+
+	return led->flash_data->hw_ops->torch_brightness_set(led, brightness);
+}
+
 static const struct led_flash_ops qcom_flash_ops = {
 	.flash_brightness_set = qcom_flash_brightness_set,
 	.strobe_set = qcom_flash_strobe_set,
@@ -631,16 +755,8 @@ static int qcom_flash_external_strobe_set(struct v4l2_flash *v4l2_flash, bool en
 {
 	struct led_classdev_flash *fled_cdev = v4l2_flash->fled_cdev;
 	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
-	int rc;
-
-	rc = set_flash_module_en(led, enable);
-	if (rc)
-		return rc;
 
-	if (enable)
-		return set_flash_strobe(led, HW_STROBE, true);
-	else
-		return set_flash_strobe(led, SW_STROBE, false);
+	return led->flash_data->hw_ops->external_strobe_set(led, enable);
 }
 
 static enum led_brightness
@@ -648,22 +764,22 @@ qcom_flash_intensity_to_led_brightness(struct v4l2_flash *v4l2_flash, s32 intens
 {
 	struct led_classdev_flash *fled_cdev = v4l2_flash->fled_cdev;
 	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
-	u32 current_ma = intensity / UA_PER_MA;
+	u32 current_ua;
 
-	current_ma = min_t(u32, current_ma, led->max_torch_current_ma);
-	if (!current_ma)
+	if (intensity <= 0)
 		return LED_OFF;
 
-	return (current_ma * LED_FULL) / led->max_torch_current_ma;
+	current_ua = min_t(u32, intensity, led->max_torch_current_ua);
+	return DIV_ROUND_CLOSEST(current_ua * LED_FULL, led->max_torch_current_ua);
 }
 
 static s32 qcom_flash_brightness_to_led_intensity(struct v4l2_flash *v4l2_flash,
-					enum led_brightness brightness)
+						  enum led_brightness brightness)
 {
 	struct led_classdev_flash *fled_cdev = v4l2_flash->fled_cdev;
 	struct qcom_flash_led *led = flcdev_to_qcom_fled(fled_cdev);
 
-	return (brightness * led->max_torch_current_ma * UA_PER_MA) / LED_FULL;
+	return DIV_ROUND_CLOSEST(brightness * led->max_torch_current_ua, LED_FULL);
 }
 
 static const struct v4l2_flash_ops qcom_v4l2_flash_ops = {
@@ -673,7 +789,8 @@ static const struct v4l2_flash_ops qcom_v4l2_flash_ops = {
 };
 
 static int
-qcom_flash_v4l2_init(struct device *dev, struct qcom_flash_led *led, struct fwnode_handle *fwnode)
+qcom_flash_v4l2_init(struct device *dev, struct qcom_flash_led *led,
+		     struct fwnode_handle *fwnode, int index)
 {
 	struct qcom_flash_data *flash_data = led->flash_data;
 	struct v4l2_flash_config v4l2_cfg = { 0 };
@@ -683,40 +800,38 @@ qcom_flash_v4l2_init(struct device *dev, struct qcom_flash_led *led, struct fwno
 	if (!(led->flash.led_cdev.flags & LED_DEV_CAP_FLASH))
 		return 0;
 
-	intensity->min = intensity->step = TORCH_IRES_UA * led->chan_count;
-	intensity->max = led->max_torch_current_ma * UA_PER_MA;
+	intensity->min = flash_data->torch_ires_ua * led->chan_count;
+	intensity->step = intensity->min;
+	intensity->max = led->max_torch_current_ua;
 	intensity->val = min_t(u32, intensity->max, TORCH_CURRENT_DEFAULT_UA);
 
 	strscpy(v4l2_cfg.dev_name, led->flash.led_cdev.dev->kobj.name,
-					sizeof(v4l2_cfg.dev_name));
+		sizeof(v4l2_cfg.dev_name));
 
 	v4l2_cfg.has_external_strobe = true;
-	v4l2_cfg.flash_faults = LED_FAULT_INPUT_VOLTAGE |
-				LED_FAULT_OVER_CURRENT |
-				LED_FAULT_SHORT_CIRCUIT |
-				LED_FAULT_OVER_TEMPERATURE |
-				LED_FAULT_TIMEOUT;
+	v4l2_cfg.flash_faults = flash_data->flash_faults;
 
 	v4l2_flash = v4l2_flash_init(dev, fwnode, &led->flash, &qcom_v4l2_flash_ops, &v4l2_cfg);
 	if (IS_ERR(v4l2_flash))
 		return PTR_ERR(v4l2_flash);
 
-	flash_data->v4l2_flash[flash_data->leds_count] = v4l2_flash;
+	flash_data->v4l2_flash[index] = v4l2_flash;
 	return 0;
 }
-# else
+#else
 static int
-qcom_flash_v4l2_init(struct device *dev, struct qcom_flash_led *led, struct fwnode_handle *fwnode)
+qcom_flash_v4l2_init(struct device *dev, struct qcom_flash_led *led,
+		     struct fwnode_handle *fwnode, int index)
 {
 	return 0;
 }
 #endif
 
-static int qcom_flash_register_led_device(struct device *dev,
-		struct fwnode_handle *node, struct qcom_flash_led *led)
+static int qcom_flash_parse_led_dt(struct device *dev,
+				   struct fwnode_handle *node,
+				   struct qcom_flash_led *led)
 {
 	struct qcom_flash_data *flash_data = led->flash_data;
-	struct led_init_data init_data;
 	struct led_classdev_flash *flash = &led->flash;
 	struct led_flash_setting *brightness, *timeout;
 	u32 current_ua, timeout_us;
@@ -732,7 +847,7 @@ static int qcom_flash_register_led_device(struct device *dev,
 
 	if (count > flash_data->max_channels) {
 		dev_err(dev, "led-sources count %u exceeds maximum channel count %u\n",
-				count, flash_data->max_channels);
+			count, flash_data->max_channels);
 		return -EINVAL;
 	}
 
@@ -748,9 +863,9 @@ static int qcom_flash_register_led_device(struct device *dev,
 		return -ENOMEM;
 
 	for (i = 0; i < count; i++) {
-		if ((channels[i] == 0) || (channels[i] > flash_data->max_channels)) {
+		if (channels[i] == 0 || channels[i] > flash_data->max_channels) {
 			dev_err(dev, "led-source out of HW support range [1-%u]\n",
-					flash_data->max_channels);
+				flash_data->max_channels);
 			return -EINVAL;
 		}
 
@@ -769,10 +884,10 @@ static int qcom_flash_register_led_device(struct device *dev,
 		return -EINVAL;
 	}
 
-	current_ua = min_t(u32, current_ua, TORCH_CURRENT_MAX_UA * led->chan_count);
-	led->max_torch_current_ma = current_ua / UA_PER_MA;
+	current_ua = min_t(u32, current_ua, flash_data->max_torch_current_ua * led->chan_count);
+	led->max_torch_current_ua = current_ua;
 
-	torch_clamp = (current_ua / led->chan_count) / TORCH_IRES_UA;
+	torch_clamp = (current_ua / led->chan_count) / flash_data->torch_ires_ua;
 	if (torch_clamp != 0)
 		torch_clamp--;
 
@@ -784,12 +899,13 @@ static int qcom_flash_register_led_device(struct device *dev,
 		rc = fwnode_property_read_u32(node, "flash-max-microamp", &current_ua);
 		if (rc < 0) {
 			dev_err(dev, "Failed to read flash-max-microamp property, rc=%d\n",
-					rc);
+				rc);
 			return rc;
 		}
 
-		current_ua = min_t(u32, current_ua, FLASH_CURRENT_MAX_UA * led->chan_count);
-		current_ua = min_t(u32, current_ua, FLASH_TOTAL_CURRENT_MAX_UA);
+		current_ua = min_t(u32, current_ua,
+				   flash_data->max_flash_current_ua * led->chan_count);
+		current_ua = min_t(u32, current_ua, flash_data->max_total_current_ua);
 
 		/* Initialize flash class LED device brightness settings */
 		brightness = &flash->brightness;
@@ -797,13 +913,13 @@ static int qcom_flash_register_led_device(struct device *dev,
 		brightness->max = current_ua;
 		brightness->val = min_t(u32, current_ua, FLASH_CURRENT_DEFAULT_UA);
 
-		led->max_flash_current_ma = current_ua / UA_PER_MA;
-		led->flash_current_ma = brightness->val / UA_PER_MA;
+		led->max_flash_current_ua = current_ua;
+		led->flash_current_ua = brightness->val;
 
 		rc = fwnode_property_read_u32(node, "flash-max-timeout-us", &timeout_us);
 		if (rc < 0) {
 			dev_err(dev, "Failed to read flash-max-timeout-us property, rc=%d\n",
-					rc);
+				rc);
 			return rc;
 		}
 
@@ -820,25 +936,62 @@ static int qcom_flash_register_led_device(struct device *dev,
 	}
 
 	flash->led_cdev.brightness_set_blocking = qcom_flash_led_brightness_set;
+	return 0;
+}
 
-	init_data.fwnode = node;
-	init_data.devicename = NULL;
-	init_data.default_label = NULL;
-	init_data.devname_mandatory = false;
+static int qcom_flash_register_led_device(struct device *dev,
+					  struct fwnode_handle *node,
+					  struct qcom_flash_led *led,
+					  int index)
+{
+	struct led_init_data init_data = {
+		.fwnode = node,
+		.devicename = NULL,
+		.default_label = NULL,
+		.devname_mandatory = false,
+	};
+	int rc;
 
-	rc = devm_led_classdev_flash_register_ext(dev, flash, &init_data);
+	rc = led_classdev_flash_register_ext(dev, &led->flash, &init_data);
 	if (rc < 0) {
 		dev_err(dev, "Register flash LED classdev failed, rc=%d\n", rc);
 		return rc;
 	}
 
-	return qcom_flash_v4l2_init(dev, led, node);
+	led->registered = true;
+	return qcom_flash_v4l2_init(dev, led, node, index);
+}
+
+static void qcom_flash_led_unregister(struct qcom_flash_data *flash_data)
+{
+	int i;
+
+	for (i = flash_data->leds_count - 1; i >= 0; i--) {
+		if (flash_data->v4l2_flash[i]) {
+			v4l2_flash_release(flash_data->v4l2_flash[i]);
+			flash_data->v4l2_flash[i] = NULL;
+		}
+
+		if (flash_data->leds[i].registered) {
+			led_classdev_flash_unregister(&flash_data->leds[i].flash);
+			flash_data->leds[i].registered = false;
+		}
+	}
+}
+
+static void qcom_mvflash_setup(struct qcom_flash_data *flash_data)
+{
+	flash_data->hw_ops = &qcom_mvflash_ops;
+	flash_data->torch_ires_ua = TORCH_IRES_UA;
+	flash_data->max_flash_current_ua = FLASH_CURRENT_MAX_UA;
+	flash_data->max_torch_current_ua = TORCH_CURRENT_MAX_UA;
+	flash_data->max_total_current_ua = FLASH_TOTAL_CURRENT_MAX_UA;
+	flash_data->flash_faults = MVFLASH_FAULTS;
 }
 
 static int qcom_flash_led_probe(struct platform_device *pdev)
 {
 	struct qcom_flash_data *flash_data;
-	struct qcom_flash_led *led;
 	struct device *dev = &pdev->dev;
 	struct regmap *regmap;
 	struct reg_field *regs;
@@ -861,6 +1014,9 @@ static int qcom_flash_led_probe(struct platform_device *pdev)
 		return rc;
 	}
 
+	flash_data->regmap = regmap;
+	flash_data->reg_base = reg_base;
+
 	rc = regmap_read(regmap, reg_base + FLASH_TYPE_REG, &val);
 	if (rc < 0) {
 		dev_err(dev, "Read flash LED module type failed, rc=%d\n", rc);
@@ -912,6 +1068,8 @@ static int qcom_flash_led_probe(struct platform_device *pdev)
 		return -ENODEV;
 	}
 
+	qcom_mvflash_setup(flash_data);
+
 	for (i = 0; i < REG_MAX_COUNT; i++)
 		regs[i].reg += reg_base;
 
@@ -928,33 +1086,55 @@ static int qcom_flash_led_probe(struct platform_device *pdev)
 	count = device_get_child_node_count(dev);
 	if (count == 0 || count > flash_data->max_channels) {
 		dev_err(dev, "No child or child count exceeds %d\n", flash_data->max_channels);
-		return -EINVAL;
+		rc = -EINVAL;
+		goto err_mutex;
 	}
 
 	flash_data->v4l2_flash = devm_kzalloc_objs(dev, *flash_data->v4l2_flash,
 						   count);
-	if (!flash_data->v4l2_flash)
-		return -ENOMEM;
+	if (!flash_data->v4l2_flash) {
+		rc = -ENOMEM;
+		goto err_mutex;
+	}
+
+	flash_data->leds = devm_kzalloc_objs(dev, *flash_data->leds, count);
+	if (!flash_data->leds) {
+		rc = -ENOMEM;
+		goto err_mutex;
+	}
 
 	device_for_each_child_node_scoped(dev, child) {
-		led = devm_kzalloc_obj(dev, *led);
-		if (!led) {
-			rc = -ENOMEM;
-			goto release;
-		}
+		struct qcom_flash_led *led = &flash_data->leds[flash_data->leds_count];
 
 		led->flash_data = flash_data;
-		rc = qcom_flash_register_led_device(dev, child, led);
+		rc = qcom_flash_parse_led_dt(dev, child, led);
 		if (rc < 0)
-			goto release;
+			goto err_mutex;
 
 		flash_data->leds_count++;
 	}
 
-	return regmap_field_write(flash_data->r_fields[REG_TORCH_CLAMP], flash_data->torch_clamp);
+	rc = flash_data->hw_ops->init(dev, flash_data);
+	if (rc < 0)
+		goto err_mutex;
+
+	i = 0;
+	device_for_each_child_node_scoped(dev, child) {
+		rc = qcom_flash_register_led_device(dev, child,
+						    &flash_data->leds[i], i);
+		if (rc < 0)
+			goto release;
+		i++;
+	}
+
+	return 0;
+
 release:
-	while (flash_data->v4l2_flash[flash_data->leds_count] && flash_data->leds_count)
-		v4l2_flash_release(flash_data->v4l2_flash[flash_data->leds_count--]);
+	qcom_flash_led_unregister(flash_data);
+	if (flash_data->hw_ops->shutdown)
+		flash_data->hw_ops->shutdown(flash_data);
+err_mutex:
+	mutex_destroy(&flash_data->lock);
 	return rc;
 }
 
@@ -962,12 +1142,22 @@ static void qcom_flash_led_remove(struct platform_device *pdev)
 {
 	struct qcom_flash_data *flash_data = platform_get_drvdata(pdev);
 
-	while (flash_data->v4l2_flash[flash_data->leds_count] && flash_data->leds_count)
-		v4l2_flash_release(flash_data->v4l2_flash[flash_data->leds_count--]);
+	qcom_flash_led_unregister(flash_data);
+
+	if (flash_data->hw_ops->shutdown)
+		flash_data->hw_ops->shutdown(flash_data);
 
 	mutex_destroy(&flash_data->lock);
 }
 
+static void qcom_flash_led_shutdown(struct platform_device *pdev)
+{
+	struct qcom_flash_data *flash_data = platform_get_drvdata(pdev);
+
+	if (flash_data->hw_ops->shutdown)
+		flash_data->hw_ops->shutdown(flash_data);
+}
+
 static const struct of_device_id qcom_flash_led_match_table[] = {
 	{ .compatible = "qcom,spmi-flash-led" },
 	{ }
@@ -981,6 +1171,7 @@ static struct platform_driver qcom_flash_led_driver = {
 	},
 	.probe = qcom_flash_led_probe,
 	.remove = qcom_flash_led_remove,
+	.shutdown = qcom_flash_led_shutdown,
 };
 
 module_platform_driver(qcom_flash_led_driver);

-- 
2.56.1

