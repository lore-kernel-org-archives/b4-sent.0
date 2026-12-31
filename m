From: Jiatao Shen <qq2524715857@gmail.com>
Date: Fri, 01 Jan 2027 04:00:13 +0800
Subject: [PATCH v2 1/3] platform/x86: bitland-mifs-wmi: probe optional WMI
 features before exposing them
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-b4-tm2107-v2-v2-1-61f924defe97@gmail.com>
References: <20270101-b4-tm2107-v2-v2-0-61f924defe97@gmail.com>
In-Reply-To: <20270101-b4-tm2107-v2-v2-0-61f924defe97@gmail.com>
To: Mingyou Chen <qby140326@gmail.com>, 
 Ilya Gladyshev <ilya.gladyshev@linux.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: Matias Civadda <matias.civadda2342001@gmail.com>, 
 platform-driver-x86@vger.kernel.org, Jiatao Shen <qq2524715857@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798747212; l=11011;
 i=qq2524715857@gmail.com; s=20261231; h=from:subject:message-id;
 bh=RL8L0BSV8ScBJWuLjn9FFsVn/sGPSqLKwZqv3cEG8Ig=;
 b=4JVZxe0i72/OwMAnwkVVDQpSk9oAcVfUCaNUvhXKVt95cxaLXoMuzA8wGShuNWBCZGu6ZwJNW
 b6Re46JK8YUADXj8+I4eb6YKmS99HNZRsuwZlyrp+2Y2twEVom6ePfJ
X-Developer-Key: i=qq2524715857@gmail.com; a=ed25519;
 pk=k8NTtf5jd3wGCxmLoIfVpRGejbu2lFbrCMZrMtodEDY=
X-Endpoint-Received: by B4 Relay for qq2524715857@gmail.com/20261231 with auth_id=2067
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Currently bitland-mifs-wmi unconditionally registers platform_profile,
hwmon (fan1-3 and CPU temperature), and kbd_backlight LED devices, and
attaches the laptop sysfs attribute group (gpu_mode, kb_mode, fan_boost)
to both the control WMI device and the event WMI device.

On systems whose firmware implements only a subset of MIFS functions
(such as the TIMI Redmi Book Pro 14 2022 / TM2107 with BIOS RMARB4B0P1111,
whose SMM dispatcher only implements 0x0800..0x0C00):
- Querying hwmon or kb_mode fails with -EIO; querying gpu_mode fails
  with -EOPNOTSUPP.
- laptop_kbd_led_get() returns -EIO (-5) as enum led_brightness, which
  is assigned directly to kbd_led.brightness as 4294967291 and causes
  repeated dmesg errors ("Setting an LED's brightness failed (-5)").
- Control sysfs attributes (gpu_mode, kb_mode, fan_boost) are also
  erroneously exposed on the WMI event device (46C93E13-...).

Probe each optional WMI feature with a read-only GET call during control
device probe before registering or exposing it:
- Probe WMI_FN_SYSTEM_PER_MODE before registering platform_profile.
- Probe WMI_FN_FAN_SPEEDS and WMI_FN_CPU_THERMOMETER independently and
  use hwmon_ops.is_visible to expose only supported sensor channels (and
  skip registering hwmon if neither is supported).
- Probe WMI_FN_RGB_KB_BRIGHTNESS before registering kbd_backlight, and
  have laptop_kbd_led_get() return LED_OFF instead of a negative errno
  on WMI errors.
- Probe WMI_FN_GPU_MODE, WMI_FN_RGB_KB_MODE, and WMI_FN_MAX_FAN_SWITCH
  (falling back to fan speed support for write-only fan_boost), and use
  attribute_group.is_visible_const to hide unsupported attributes and
  all control attributes on the WMI event device.
- Guard notifier callbacks when optional devices are not registered.

Tested on TIMI Redmi Book Pro 14 2022 (TM2107, BIOS RMARB4B0P1111):
unsupported hwmon, kbd_backlight, gpu_mode, kb_mode, and fan_boost are
cleanly omitted on both WMI devices with zero dmesg errors.

Note: Developed with Google Antigravity (Gemini) assistance (firmware
analysis, patch drafting, and review); all changes were reviewed, built,
and tested on hardware by the submitter.

Signed-off-by: Jiatao Shen <qq2524715857@gmail.com>
---
 drivers/platform/x86/bitland-mifs-wmi.c | 172 +++++++++++++++++++++++---------
 1 file changed, 127 insertions(+), 45 deletions(-)

diff --git a/drivers/platform/x86/bitland-mifs-wmi.c b/drivers/platform/x86/bitland-mifs-wmi.c
index e0f7911..bdd14b2 100644
--- a/drivers/platform/x86/bitland-mifs-wmi.c
+++ b/drivers/platform/x86/bitland-mifs-wmi.c
@@ -301,8 +301,14 @@ struct bitland_mifs_wmi_data {
 	struct device *hwmon_dev;
 	struct device *pp_dev;
 	const struct bitland_mifs_quirks *quirks;
+	enum bitland_wmi_device_type dev_type;
 	enum platform_profile_option saved_profile;
 	bool profile_saved;
+	bool has_fan_speeds;
+	bool has_cpu_temp;
+	bool has_gpu_mode;
+	bool has_kb_mode;
+	bool has_fan_boost;
 };
 
 static int bitland_mifs_wmi_call(struct bitland_mifs_wmi_data *data,
@@ -361,6 +367,17 @@ static int bitland_mifs_wmi_call(struct bitland_mifs_wmi_data *data,
 	return 0;
 }
 
+static bool bitland_mifs_fn_supported(struct bitland_mifs_wmi_data *data,
+				      enum bitland_mifs_function fn)
+{
+	struct bitland_mifs_input input = {
+		.operation = cpu_to_le16(WMI_METHOD_GET),
+		.function = cpu_to_le16(fn),
+	};
+
+	return bitland_mifs_wmi_call(data, &input, NULL) == 0;
+}
+
 static int laptop_profile_get(struct device *dev,
 			      enum platform_profile_option *profile)
 {
@@ -664,8 +681,24 @@ static const struct hwmon_channel_info *laptop_hwmon_info[] = {
 	NULL
 };
 
+static umode_t laptop_hwmon_is_visible(const void *drvdata,
+				       enum hwmon_sensor_types type,
+				       u32 attr, int channel)
+{
+	const struct bitland_mifs_wmi_data *data = drvdata;
+
+	switch (type) {
+	case hwmon_temp:
+		return data->has_cpu_temp ? 0444 : 0;
+	case hwmon_fan:
+		return data->has_fan_speeds ? 0444 : 0;
+	default:
+		return 0;
+	}
+}
+
 static const struct hwmon_ops laptop_hwmon_ops = {
-	.visible = 0444,
+	.is_visible = laptop_hwmon_is_visible,
 	.read = laptop_hwmon_read,
 	.read_string = laptop_hwmon_read_string,
 };
@@ -703,7 +736,7 @@ static enum led_brightness laptop_kbd_led_get(struct led_classdev *led_cdev)
 
 	ret = bitland_mifs_wmi_call(data, &input, &res);
 	if (ret)
-		return ret;
+		return LED_OFF;
 
 	return res.data[0];
 }
@@ -853,7 +886,31 @@ static const struct attribute *const laptop_attrs[] = {
 	&dev_attr_fan_boost.attr,
 	NULL,
 };
-ATTRIBUTE_GROUPS(laptop);
+
+static umode_t laptop_attr_is_visible(struct kobject *kobj,
+				      const struct attribute *attr, int idx)
+{
+	struct device *dev = kobj_to_dev(kobj);
+	struct bitland_mifs_wmi_data *data = dev_get_drvdata(dev);
+
+	if (data->dev_type != BITLAND_WMI_CONTROL)
+		return 0;
+
+	if (attr == &dev_attr_gpu_mode.attr)
+		return data->has_gpu_mode ? attr->mode : 0;
+	if (attr == &dev_attr_kb_mode.attr)
+		return data->has_kb_mode ? attr->mode : 0;
+	if (attr == &dev_attr_fan_boost.attr)
+		return data->has_fan_boost ? attr->mode : 0;
+
+	return 0;
+}
+
+static const struct attribute_group laptop_group = {
+	.attrs_const = laptop_attrs,
+	.is_visible_const = laptop_attr_is_visible,
+};
+__ATTRIBUTE_GROUPS(laptop);
 
 static const struct key_entry bitland_mifs_wmi_keymap[] = {
 	{ KE_KEY, BI_HOTKEY_CODE(WMI_EVENT_OPEN_APP, 1, 0), { KEY_PROG1 } },
@@ -920,22 +977,26 @@ static int bitland_notifier_callback(struct notifier_block *nb,
 
 	switch (action) {
 	case BITLAND_NOTIFY_KBD_BRIGHTNESS:
-		brightness = data;
-		led_classdev_notify_brightness_hw_changed(&data_ctx->kbd_led,
-							  *brightness);
+		if (data_ctx->kbd_led.dev) {
+			brightness = data;
+			led_classdev_notify_brightness_hw_changed(&data_ctx->kbd_led,
+								  *brightness);
+		}
 		break;
 	case BITLAND_NOTIFY_PLATFORM_PROFILE:
-		platform_profile_notify(data_ctx->pp_dev);
+		if (data_ctx->pp_dev)
+			platform_profile_notify(data_ctx->pp_dev);
 		break;
 	case BITLAND_NOTIFY_PLATFORM_PROFILE_CYCLE:
 		if (data_ctx->pp_dev)
 			platform_profile_cycle();
 		break;
 	case BITLAND_NOTIFY_HWMON:
-		fan_info = data;
-
-		hwmon_notify_event(data_ctx->hwmon_dev, hwmon_fan,
-				   hwmon_fan_input, fan_info->channel);
+		if (data_ctx->hwmon_dev) {
+			fan_info = data;
+			hwmon_notify_event(data_ctx->hwmon_dev, hwmon_fan,
+					   hwmon_fan_input, fan_info->channel);
+		}
 		break;
 	}
 
@@ -960,6 +1021,7 @@ static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
 		return -ENOMEM;
 
 	drv_data->wdev = wdev;
+	drv_data->dev_type = dev_type;
 
 	ret = devm_mutex_init(&wdev->dev, &drv_data->lock);
 	if (ret)
@@ -995,46 +1057,66 @@ static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
 		return input_register_device(drv_data->input_dev);
 	}
 
-	/* Register platform profile */
-	drv_data->pp_dev = devm_platform_profile_register(&wdev->dev, DRV_NAME, drv_data,
-							  &laptop_profile_ops);
-	if (IS_ERR(drv_data->pp_dev))
-		return PTR_ERR(drv_data->pp_dev);
+	/* Probe optional sysfs attribute capabilities */
+	drv_data->has_fan_speeds = bitland_mifs_fn_supported(drv_data, WMI_FN_FAN_SPEEDS);
+	drv_data->has_cpu_temp = bitland_mifs_fn_supported(drv_data, WMI_FN_CPU_THERMOMETER);
+	drv_data->has_gpu_mode = bitland_mifs_fn_supported(drv_data, WMI_FN_GPU_MODE);
+	drv_data->has_kb_mode = bitland_mifs_fn_supported(drv_data, WMI_FN_RGB_KB_MODE);
+	/*
+	 * WMI_FN_MAX_FAN_SWITCH may be write-only on some firmware, so keep
+	 * fan_boost exposed whenever fan speed reporting is supported.
+	 */
+	drv_data->has_fan_boost = drv_data->has_fan_speeds ||
+				  bitland_mifs_fn_supported(drv_data, WMI_FN_MAX_FAN_SWITCH);
+
+	/* Register platform profile only when supported by firmware */
+	if (bitland_mifs_fn_supported(drv_data, WMI_FN_SYSTEM_PER_MODE)) {
+		drv_data->pp_dev = devm_platform_profile_register(&wdev->dev, DRV_NAME,
+								  drv_data,
+								  &laptop_profile_ops);
+		if (IS_ERR(drv_data->pp_dev))
+			return PTR_ERR(drv_data->pp_dev);
+
+		if (bitland_has_battery_entries(drv_data->quirks)) {
+			drv_data->ac_notifier.notifier_call = bitland_ac_notify;
+			ret = register_acpi_notifier(&drv_data->ac_notifier);
+			if (ret)
+				return ret;
+
+			ret = devm_add_action_or_reset(&wdev->dev,
+						       bitland_ac_notifier_unregister,
+						       &drv_data->ac_notifier);
+			if (ret)
+				return ret;
+		}
+	}
 
-	if (bitland_has_battery_entries(drv_data->quirks)) {
-		drv_data->ac_notifier.notifier_call = bitland_ac_notify;
-		ret = register_acpi_notifier(&drv_data->ac_notifier);
-		if (ret)
-			return ret;
+	/* Register hwmon only when fan speed or CPU temperature is supported */
+	if (drv_data->has_fan_speeds || drv_data->has_cpu_temp) {
+		drv_data->hwmon_dev = devm_hwmon_device_register_with_info(&wdev->dev,
+									   "bitland_mifs",
+									   drv_data,
+									   &laptop_chip_info,
+									   NULL);
+		if (IS_ERR(drv_data->hwmon_dev))
+			return PTR_ERR(drv_data->hwmon_dev);
+	}
 
-		ret = devm_add_action_or_reset(&wdev->dev,
-					       bitland_ac_notifier_unregister,
-					       &drv_data->ac_notifier);
+	/* Register keyboard LED only when supported by firmware */
+	if (bitland_mifs_fn_supported(drv_data, WMI_FN_RGB_KB_BRIGHTNESS)) {
+		drv_data->kbd_led.max_brightness = 3;
+		drv_data->kbd_led.brightness_set_blocking = laptop_kbd_led_set;
+		drv_data->kbd_led.brightness_get = laptop_kbd_led_get;
+		drv_data->kbd_led.brightness = laptop_kbd_led_get(&drv_data->kbd_led);
+		drv_data->kbd_led.flags = LED_CORE_SUSPENDRESUME |
+					  LED_BRIGHT_HW_CHANGED |
+					  LED_REJECT_NAME_CONFLICT;
+		ret = devm_led_classdev_register_ext(&wdev->dev, &drv_data->kbd_led,
+						     &init_data);
 		if (ret)
 			return ret;
 	}
 
-	/* Register hwmon */
-	drv_data->hwmon_dev = devm_hwmon_device_register_with_info(&wdev->dev,
-								   "bitland_mifs",
-								   drv_data,
-								   &laptop_chip_info,
-								   NULL);
-	if (IS_ERR(drv_data->hwmon_dev))
-		return PTR_ERR(drv_data->hwmon_dev);
-
-	/* Register keyboard LED */
-	drv_data->kbd_led.max_brightness = 3;
-	drv_data->kbd_led.brightness_set_blocking = laptop_kbd_led_set;
-	drv_data->kbd_led.brightness_get = laptop_kbd_led_get;
-	drv_data->kbd_led.brightness = laptop_kbd_led_get(&drv_data->kbd_led);
-	drv_data->kbd_led.flags = LED_CORE_SUSPENDRESUME |
-				  LED_BRIGHT_HW_CHANGED |
-				  LED_REJECT_NAME_CONFLICT;
-	ret = devm_led_classdev_register_ext(&wdev->dev, &drv_data->kbd_led, &init_data);
-	if (ret)
-		return ret;
-
 	drv_data->notifier.notifier_call = bitland_notifier_callback;
 	return devm_blocking_notifier_chain_register(&wdev->dev,
 						     &bitland_notifier_list,

-- 
2.98.0

