From: Qianyou Wu <qianywu@gmail.com>
Date: Mon, 28 Dec 2026 20:09:06 +0800
Subject: [PATCH v3 2/3] platform/x86: bitland-mifs-wmi: Support battery
 charge end threshold
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-b4-bitland-mifs-tm2424-v3-2-84f407de38f5@gmail.com>
References: <20261228-b4-bitland-mifs-tm2424-v3-0-84f407de38f5@gmail.com>
In-Reply-To: <20261228-b4-bitland-mifs-tm2424-v3-0-84f407de38f5@gmail.com>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 platform-driver-x86@vger.kernel.org
Cc: Mingyou Chen <qby140326@gmail.com>, Chris <chris@miget.com>, 
 Qianyou Wu <qianywu@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798459745; l=9607;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=u50c1k1RPSXiWrZe/pfPTYbJopqhHJn+6eo2naRbHO4=;
 b=/yVku1vB4gy0R0eDpZPAKX1+t1WYUjHyIR/9Z3TRXDkLNINWLyx0ngGIUSQXOwZbxS5f/R6YX
 XUamX6HX+naC5tcpa3DHzJsoGPKCA0jnB8sES6dEwBhelCZDYFYYdgG
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Xiaomi Book Pro 14 2026 (TM2424) firmware exposes battery charging
limits through WMI function 0x1000, sub-command 0x02, supporting
discrete end thresholds of 40%, 50%, 60%, 70%, 80%, 90%, and 100%.

Hook into the ACPI battery via devm_acpi_battery_hook_register() and
power_supply_register_extension() to expose the standard sysfs
charge_control_end_threshold property when BITLAND_FEATURE_CHARGE_LIMIT
is set in model quirks, and enable it on tm2424_quirks. Per the
power_supply ABI, accept values in 0..100 and round them to the nearest
supported threshold, and serialize get/set accesses under battery_lock
across the 80 ms threshold latch delay. Add depends on ACPI_BATTERY to
Kconfig.

Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---
 drivers/platform/x86/Kconfig            |   1 +
 drivers/platform/x86/bitland-mifs-wmi.c | 176 ++++++++++++++++++++++++++++++++
 2 files changed, 177 insertions(+)

diff --git a/drivers/platform/x86/Kconfig b/drivers/platform/x86/Kconfig
index 8097f51be..c38e9391b 100644
--- a/drivers/platform/x86/Kconfig
+++ b/drivers/platform/x86/Kconfig
@@ -111,6 +111,7 @@ config GIGABYTE_WMI
 
 config BITLAND_MIFS_WMI
 	tristate "Bitland MIFS (MiInterface) WMI driver"
+	depends on ACPI_BATTERY
 	depends on ACPI_WMI
 	depends on HWMON
 	depends on INPUT
diff --git a/drivers/platform/x86/bitland-mifs-wmi.c b/drivers/platform/x86/bitland-mifs-wmi.c
index f6b7d793e..49316b054 100644
--- a/drivers/platform/x86/bitland-mifs-wmi.c
+++ b/drivers/platform/x86/bitland-mifs-wmi.c
@@ -11,6 +11,7 @@
 #include <linux/array_size.h>
 #include <linux/bits.h>
 #include <linux/container_of.h>
+#include <linux/delay.h>
 #include <linux/dev_printk.h>
 #include <linux/dmi.h>
 #include <linux/device.h>
@@ -23,6 +24,8 @@
 #include <linux/input/sparse-keymap.h>
 #include <linux/kernel.h>
 #include <linux/leds.h>
+#include <linux/math.h>
+#include <linux/minmax.h>
 #include <linux/module.h>
 #include <linux/notifier.h>
 #include <linux/platform_profile.h>
@@ -35,6 +38,7 @@
 #include <linux/unaligned.h>
 #include <linux/units.h>
 #include <linux/wmi.h>
+#include <acpi/battery.h>
 
 #define BI_HOTKEY_CODE(id, low, high) \
 	(((u32)(high) << 24) | ((u32)(low) << 16) | ((u32)(id) << 8) | WMI_EVENT_TYPE_HOTKEY)
@@ -58,6 +62,7 @@ enum bitland_mifs_function {
 	WMI_FN_TP_LOCK			= 0x0C00,
 	WMI_FN_FAN_SPEEDS		= 0x0D00,
 	WMI_FN_RGB_KB_MODE		= 0x1000,
+	WMI_FN_BATTERY			= 0x1000,
 	WMI_FN_RGB_KB_COLOR		= 0x1100,
 	WMI_FN_RGB_KB_BRIGHTNESS	= 0x1200,
 	WMI_FN_SYSTEM_AC_TYPE		= 0x1300,
@@ -67,6 +72,10 @@ enum bitland_mifs_function {
 	WMI_FN_CPU_POWER		= 0x1700,
 };
 
+enum bitland_mifs_battery_subcmd {
+	WMI_BAT_CHARGE_LIMIT	= 0x02,
+};
+
 enum bitland_mifs_return_code {
 	WMI_RETURN_CODE_SUCCESS			= 0x8000,
 	WMI_RETURN_CODE_UNKNOWN_FUNCTION	= 0xE000,
@@ -99,6 +108,7 @@ struct bitland_profile_entry {
 #define BITLAND_FEATURE_FAN_BOOST	BIT(2)
 #define BITLAND_FEATURE_HWMON		BIT(3)
 #define BITLAND_FEATURE_KBD_LED		BIT(4)
+#define BITLAND_FEATURE_CHARGE_LIMIT	BIT(5)
 
 #define BITLAND_DEFAULT_FEATURES (BITLAND_FEATURE_GPU_MODE | \
 				  BITLAND_FEATURE_RGB_MODE | \
@@ -183,6 +193,7 @@ static const struct bitland_profile_entry tm2424_profile_entries[] = {
 static const struct bitland_mifs_quirks tm2424_quirks = {
 	.profile_entries = tm2424_profile_entries,
 	.num_profile_entries = ARRAY_SIZE(tm2424_profile_entries),
+	.supported_features = BITLAND_FEATURE_CHARGE_LIMIT,
 	.skip_ac_type_check = true,
 };
 
@@ -311,7 +322,9 @@ struct bitland_mifs_wmi_data {
 	struct wmi_device *wdev;
 	struct mutex lock;		/* Protects WMI calls */
 	struct mutex profile_lock;	/* Serializes profile changes */
+	struct mutex battery_lock;	/* Serializes charge threshold updates */
 	struct led_classdev kbd_led;
+	struct acpi_battery_hook battery_hook;
 	struct notifier_block notifier;
 	struct notifier_block ac_notifier;
 	struct input_dev *input_dev;
@@ -864,6 +877,155 @@ static const DEVICE_ATTR_RW(gpu_mode);
 static const DEVICE_ATTR_RW(kb_mode);
 static const DEVICE_ATTR_WO(fan_boost);
 
+struct bitland_charge_limit_entry {
+	u8 wmi_val;
+	u8 percent;
+};
+
+static const struct bitland_charge_limit_entry bitland_charge_limit_map[] = {
+	{ 0x00, 100 },
+	{ 0x04, 90 },
+	{ 0x01, 80 },
+	{ 0x05, 70 },
+	{ 0x06, 60 },
+	{ 0x07, 50 },
+	{ 0x08, 40 },
+};
+
+static int bitland_charge_limit_get(struct bitland_mifs_wmi_data *data, int *pct)
+{
+	struct bitland_mifs_input input = {
+		.operation = cpu_to_le16(WMI_METHOD_GET),
+		.function = cpu_to_le16(WMI_FN_BATTERY),
+	};
+	struct bitland_mifs_output_head_rc res;
+	u32 code;
+	size_t i;
+	int ret;
+
+	guard(mutex)(&data->battery_lock);
+
+	put_unaligned_le16(WMI_BAT_CHARGE_LIMIT, &input.payload[0]);
+	ret = bitland_mifs_wmi_call(data, &input, &res);
+	if (ret)
+		return ret;
+
+	code = get_unaligned_le32(&res.data[2]);
+	for (i = 0; i < ARRAY_SIZE(bitland_charge_limit_map); i++) {
+		if (bitland_charge_limit_map[i].wmi_val == code) {
+			*pct = bitland_charge_limit_map[i].percent;
+			return 0;
+		}
+	}
+
+	return -EPROTO;
+}
+
+static int bitland_charge_limit_set(struct bitland_mifs_wmi_data *data, int pct)
+{
+	struct bitland_mifs_input input = {
+		.operation = cpu_to_le16(WMI_METHOD_SET),
+		.function = cpu_to_le16(WMI_FN_BATTERY),
+	};
+	int rounded, code = -EINVAL;
+	size_t i;
+	int ret;
+
+	if (pct < 0 || pct > 100)
+		return -EINVAL;
+
+	/* Round 0..100 to the nearest supported threshold (40%..100% in 10% steps) */
+	rounded = clamp(DIV_ROUND_CLOSEST(pct, 10) * 10, 40, 100);
+	for (i = 0; i < ARRAY_SIZE(bitland_charge_limit_map); i++) {
+		if (bitland_charge_limit_map[i].percent == rounded) {
+			code = bitland_charge_limit_map[i].wmi_val;
+			break;
+		}
+	}
+	if (code < 0)
+		return -EINVAL;
+
+	guard(mutex)(&data->battery_lock);
+
+	put_unaligned_le16(WMI_BAT_CHARGE_LIMIT, &input.payload[0]);
+
+	/* Reset to 100% (0x00) first so Q_EC.LONL latches when switching thresholds */
+	put_unaligned_le32(0, &input.payload[2]);
+	ret = bitland_mifs_wmi_call(data, &input, NULL);
+	if (ret || code == 0)
+		return ret;
+
+	msleep(80);
+	put_unaligned_le32(code, &input.payload[2]);
+	return bitland_mifs_wmi_call(data, &input, NULL);
+}
+
+static int bitland_psy_ext_get_prop(struct power_supply *psy,
+				    const struct power_supply_ext *ext,
+				    void *drv_data,
+				    enum power_supply_property psp,
+				    union power_supply_propval *val)
+{
+	struct bitland_mifs_wmi_data *data = drv_data;
+
+	if (psp != POWER_SUPPLY_PROP_CHARGE_CONTROL_END_THRESHOLD)
+		return -EINVAL;
+
+	return bitland_charge_limit_get(data, &val->intval);
+}
+
+static int bitland_psy_ext_set_prop(struct power_supply *psy,
+				    const struct power_supply_ext *ext,
+				    void *drv_data,
+				    enum power_supply_property psp,
+				    const union power_supply_propval *val)
+{
+	struct bitland_mifs_wmi_data *data = drv_data;
+
+	if (psp != POWER_SUPPLY_PROP_CHARGE_CONTROL_END_THRESHOLD)
+		return -EINVAL;
+
+	return bitland_charge_limit_set(data, val->intval);
+}
+
+static int bitland_psy_prop_is_writeable(struct power_supply *psy,
+					 const struct power_supply_ext *ext,
+					 void *drv_data,
+					 enum power_supply_property psp)
+{
+	return psp == POWER_SUPPLY_PROP_CHARGE_CONTROL_END_THRESHOLD;
+}
+
+static const enum power_supply_property bitland_psy_ext_props[] = {
+	POWER_SUPPLY_PROP_CHARGE_CONTROL_END_THRESHOLD,
+};
+
+static const struct power_supply_ext bitland_battery_ext = {
+	.name			= DRV_NAME,
+	.properties		= bitland_psy_ext_props,
+	.num_properties		= ARRAY_SIZE(bitland_psy_ext_props),
+	.get_property		= bitland_psy_ext_get_prop,
+	.set_property		= bitland_psy_ext_set_prop,
+	.property_is_writeable	= bitland_psy_prop_is_writeable,
+};
+
+static int bitland_battery_add(struct power_supply *battery,
+			       struct acpi_battery_hook *hook)
+{
+	struct bitland_mifs_wmi_data *data =
+		container_of(hook, struct bitland_mifs_wmi_data, battery_hook);
+
+	return power_supply_register_extension(battery, &bitland_battery_ext,
+					       &data->wdev->dev, data);
+}
+
+static int bitland_battery_remove(struct power_supply *battery,
+				  struct acpi_battery_hook *hook)
+{
+	power_supply_unregister_extension(battery, &bitland_battery_ext);
+	return 0;
+}
+
 static umode_t laptop_attr_is_visible(struct kobject *kobj,
 				      const struct attribute *attr, int idx)
 {
@@ -1020,6 +1182,10 @@ static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
 	if (ret)
 		return ret;
 
+	ret = devm_mutex_init(&wdev->dev, &drv_data->battery_lock);
+	if (ret)
+		return ret;
+
 	dev_set_drvdata(&wdev->dev, drv_data);
 
 	drv_data->quirks = &default_quirks;
@@ -1091,6 +1257,16 @@ static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
 			return ret;
 	}
 
+	if (drv_data->quirks->supported_features & BITLAND_FEATURE_CHARGE_LIMIT) {
+		drv_data->battery_hook.name = "Bitland MIFS Battery Hook";
+		drv_data->battery_hook.add_battery = bitland_battery_add;
+		drv_data->battery_hook.remove_battery = bitland_battery_remove;
+		ret = devm_acpi_battery_hook_register(&wdev->dev,
+						      &drv_data->battery_hook);
+		if (ret)
+			return ret;
+	}
+
 	drv_data->notifier.notifier_call = bitland_notifier_callback;
 	return devm_blocking_notifier_chain_register(&wdev->dev,
 						     &bitland_notifier_list,

-- 
2.98.0

