From: Qianyou Wu <qianywu@gmail.com>
Date: Mon, 28 Dec 2026 20:09:07 +0800
Subject: [PATCH v3 3/3] platform/x86: bitland-mifs-wmi: Support mic-mute
 LED
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-b4-bitland-mifs-tm2424-v3-3-84f407de38f5@gmail.com>
References: <20261228-b4-bitland-mifs-tm2424-v3-0-84f407de38f5@gmail.com>
In-Reply-To: <20261228-b4-bitland-mifs-tm2424-v3-0-84f407de38f5@gmail.com>
To: Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 platform-driver-x86@vger.kernel.org
Cc: Mingyou Chen <qby140326@gmail.com>, Chris <chris@miget.com>, 
 Qianyou Wu <qianywu@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798459745; l=8247;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=U7UdGGNXgednYcueQhHryzNoiBdQOMErkxb7CgywxDM=;
 b=CUoZr6XY3Hsf2D3lwMzw9VOeta9a9HXX0ezDq2NQaojO6Avj8WqcBFqWWE8mb7YLhZHYqJd/D
 DtrlZEykK+RB8UVK2hgkPAoJquJQtv3ve1UBMtePaOilsi0O2uqYIn/
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Xiaomi Book Pro 14 2026 (TM2424) firmware controls the microphone mute
indicator LED through WMI function 0x0A00, sub-command 0x05. Setting
the LED via WMAA executes a 150 ms sleep followed by a synthetic WMI
event (0x21 / KEY_MICMUTE).

Register the standard "platform::micmute" LED with default_trigger set
to "audio-micmute" when BITLAND_FEATURE_MICMUTE_LED is enabled on
tm2424_quirks, and suppress the synthetic 0x21 echo emitted immediately
after LED updates so the trigger cannot oscillate with userspace mute
toggles. Use a 64-bit monotonic ktime deadline gated on
BITLAND_FEATURE_MICMUTE_LED, armed under data->lock and cleared on WMI
error, avoiding 32-bit jiffies wraparound or mutex-wait skew.

Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---
 drivers/platform/x86/bitland-mifs-wmi.c | 121 ++++++++++++++++++++++++++++++--
 1 file changed, 116 insertions(+), 5 deletions(-)

diff --git a/drivers/platform/x86/bitland-mifs-wmi.c b/drivers/platform/x86/bitland-mifs-wmi.c
index 49316b054..c7aa71346 100644
--- a/drivers/platform/x86/bitland-mifs-wmi.c
+++ b/drivers/platform/x86/bitland-mifs-wmi.c
@@ -9,6 +9,7 @@
 
 #include <linux/acpi.h>
 #include <linux/array_size.h>
+#include <linux/atomic.h>
 #include <linux/bits.h>
 #include <linux/container_of.h>
 #include <linux/delay.h>
@@ -23,7 +24,9 @@
 #include <linux/input.h>
 #include <linux/input/sparse-keymap.h>
 #include <linux/kernel.h>
+#include <linux/ktime.h>
 #include <linux/leds.h>
+#include <linux/lockdep.h>
 #include <linux/math.h>
 #include <linux/minmax.h>
 #include <linux/module.h>
@@ -72,6 +75,10 @@ enum bitland_mifs_function {
 	WMI_FN_CPU_POWER		= 0x1700,
 };
 
+enum bitland_mifs_kbd_subcmd {
+	WMI_KBD_MIC_MUTE_LED	= 0x05,
+};
+
 enum bitland_mifs_battery_subcmd {
 	WMI_BAT_CHARGE_LIMIT	= 0x02,
 };
@@ -109,6 +116,7 @@ struct bitland_profile_entry {
 #define BITLAND_FEATURE_HWMON		BIT(3)
 #define BITLAND_FEATURE_KBD_LED		BIT(4)
 #define BITLAND_FEATURE_CHARGE_LIMIT	BIT(5)
+#define BITLAND_FEATURE_MICMUTE_LED	BIT(6)
 
 #define BITLAND_DEFAULT_FEATURES (BITLAND_FEATURE_GPU_MODE | \
 				  BITLAND_FEATURE_RGB_MODE | \
@@ -193,7 +201,8 @@ static const struct bitland_profile_entry tm2424_profile_entries[] = {
 static const struct bitland_mifs_quirks tm2424_quirks = {
 	.profile_entries = tm2424_profile_entries,
 	.num_profile_entries = ARRAY_SIZE(tm2424_profile_entries),
-	.supported_features = BITLAND_FEATURE_CHARGE_LIMIT,
+	.supported_features = BITLAND_FEATURE_CHARGE_LIMIT |
+			      BITLAND_FEATURE_MICMUTE_LED,
 	.skip_ac_type_check = true,
 };
 
@@ -318,12 +327,16 @@ struct bitland_fan_notify_data {
 	u16 speed;
 };
 
+/* Suppresses synthetic WMI 0x21 echo emitted after WMAA sets mic-mute LED */
+static atomic64_t bitland_micmute_ignore_until = ATOMIC64_INIT(0);
+
 struct bitland_mifs_wmi_data {
 	struct wmi_device *wdev;
 	struct mutex lock;		/* Protects WMI calls */
 	struct mutex profile_lock;	/* Serializes profile changes */
 	struct mutex battery_lock;	/* Serializes charge threshold updates */
 	struct led_classdev kbd_led;
+	struct led_classdev micmute_led;
 	struct acpi_battery_hook battery_hook;
 	struct notifier_block notifier;
 	struct notifier_block ac_notifier;
@@ -335,9 +348,9 @@ struct bitland_mifs_wmi_data {
 	bool profile_saved;
 };
 
-static int bitland_mifs_wmi_call(struct bitland_mifs_wmi_data *data,
-				 const struct bitland_mifs_input *input,
-				 struct bitland_mifs_output_head_rc *output)
+static int bitland_mifs_wmi_call_locked(struct bitland_mifs_wmi_data *data,
+					const struct bitland_mifs_input *input,
+					struct bitland_mifs_output_head_rc *output)
 {
 	struct wmi_buffer in_buf = { .length = sizeof(*input), .data = (void *)input };
 	struct wmi_buffer out_buf = { 0 };
@@ -346,7 +359,7 @@ static int bitland_mifs_wmi_call(struct bitland_mifs_wmi_data *data,
 	__le16 function;
 	int ret;
 
-	guard(mutex)(&data->lock);
+	lockdep_assert_held(&data->lock);
 
 	ret = wmidev_invoke_method(data->wdev, 0, 1, &in_buf, &out_buf,
 				   sizeof(union bitland_mifs_output_buf));
@@ -391,6 +404,15 @@ static int bitland_mifs_wmi_call(struct bitland_mifs_wmi_data *data,
 	return 0;
 }
 
+static int bitland_mifs_wmi_call(struct bitland_mifs_wmi_data *data,
+				 const struct bitland_mifs_input *input,
+				 struct bitland_mifs_output_head_rc *output)
+{
+	guard(mutex)(&data->lock);
+
+	return bitland_mifs_wmi_call_locked(data, input, output);
+}
+
 static int laptop_profile_get(struct device *dev,
 			      enum platform_profile_option *profile)
 {
@@ -1026,6 +1048,70 @@ static int bitland_battery_remove(struct power_supply *battery,
 	return 0;
 }
 
+static int laptop_micmute_led_get_raw(struct bitland_mifs_wmi_data *data, bool *on)
+{
+	struct bitland_mifs_input input = {
+		.operation = cpu_to_le16(WMI_METHOD_GET),
+		.function = cpu_to_le16(WMI_FN_KBD_TYPE),
+	};
+	struct bitland_mifs_output_head_rc res;
+	int ret;
+
+	put_unaligned_le16(WMI_KBD_MIC_MUTE_LED, &input.payload[0]);
+	ret = bitland_mifs_wmi_call(data, &input, &res);
+	if (ret)
+		return ret;
+
+	*on = !!get_unaligned_le32(&res.data[2]);
+	return 0;
+}
+
+static enum led_brightness laptop_micmute_led_get(struct led_classdev *led_cdev)
+{
+	struct bitland_mifs_wmi_data *data =
+		container_of(led_cdev, struct bitland_mifs_wmi_data, micmute_led);
+	bool on = false;
+	int ret;
+
+	ret = laptop_micmute_led_get_raw(data, &on);
+	if (ret)
+		return ret;
+
+	return on ? LED_ON : LED_OFF;
+}
+
+static int laptop_micmute_led_set(struct led_classdev *led_cdev,
+				  enum led_brightness value)
+{
+	struct bitland_mifs_wmi_data *data =
+		container_of(led_cdev, struct bitland_mifs_wmi_data, micmute_led);
+	struct bitland_mifs_input input = {
+		.operation = cpu_to_le16(WMI_METHOD_SET),
+		.function = cpu_to_le16(WMI_FN_KBD_TYPE),
+	};
+	bool target = !!value;
+	bool cur;
+	int ret;
+
+	if (!laptop_micmute_led_get_raw(data, &cur) && cur == target)
+		return 0;
+
+	put_unaligned_le16(WMI_KBD_MIC_MUTE_LED, &input.payload[0]);
+	put_unaligned_le32(target ? 1 : 0, &input.payload[2]);
+
+	guard(mutex)(&data->lock);
+
+	/* Suppress synthetic QV20(1, 0x21) generated after WMAA Sleep(150ms) */
+	atomic64_set(&bitland_micmute_ignore_until,
+		     ktime_get_ns() + 500 * NSEC_PER_MSEC);
+
+	ret = bitland_mifs_wmi_call_locked(data, &input, NULL);
+	if (ret)
+		atomic64_set(&bitland_micmute_ignore_until, 0);
+
+	return ret;
+}
+
 static umode_t laptop_attr_is_visible(struct kobject *kobj,
 				      const struct attribute *attr, int idx)
 {
@@ -1257,6 +1343,22 @@ static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
 			return ret;
 	}
 
+	if (drv_data->quirks->supported_features & BITLAND_FEATURE_MICMUTE_LED) {
+		bool cur_micmute = false;
+
+		drv_data->micmute_led.name = "platform::micmute";
+		drv_data->micmute_led.max_brightness = LED_ON;
+		drv_data->micmute_led.default_trigger = "audio-micmute";
+		drv_data->micmute_led.brightness_set_blocking = laptop_micmute_led_set;
+		drv_data->micmute_led.brightness_get = laptop_micmute_led_get;
+		drv_data->micmute_led.flags = LED_CORE_SUSPENDRESUME;
+		if (!laptop_micmute_led_get_raw(drv_data, &cur_micmute))
+			drv_data->micmute_led.brightness = cur_micmute ? LED_ON : LED_OFF;
+		ret = devm_led_classdev_register(&wdev->dev, &drv_data->micmute_led);
+		if (ret)
+			return ret;
+	}
+
 	if (drv_data->quirks->supported_features & BITLAND_FEATURE_CHARGE_LIMIT) {
 		drv_data->battery_hook.name = "Bitland MIFS Battery Hook";
 		drv_data->battery_hook.add_battery = bitland_battery_add;
@@ -1329,6 +1431,15 @@ static void bitland_mifs_wmi_notify(struct wmi_device *wdev,
 					     &brightness);
 		return;
 
+	case WMI_EVENT_MIC_MUTE:
+		if (data->quirks->supported_features & BITLAND_FEATURE_MICMUTE_LED) {
+			u64 until = atomic64_read(&bitland_micmute_ignore_until);
+
+			if (until && ktime_get_ns() < until)
+				return;
+		}
+		break;
+
 	case WMI_EVENT_PERFORMANCE_PLAN:
 	case WMI_EVENT_PERFORMANCE_PLAN_ALT:
 		blocking_notifier_call_chain(&bitland_notifier_list,

-- 
2.98.0

