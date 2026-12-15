From: Miqi Zhang <tsubakui39@gmail.com>
Date: Tue, 15 Dec 2026 10:37:50 +0800
Subject: [PATCH v3 1/4] platform/x86: bitland-mifs-wmi: Skip platform
 profile on echoed GET
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-huaqin-hqwi-tm2127-v3-1-f24c0525c877@gmail.com>
References: <20261215-huaqin-hqwi-tm2127-v3-0-f24c0525c877@gmail.com>
In-Reply-To: <20261215-huaqin-hqwi-tm2127-v3-0-f24c0525c877@gmail.com>
To: Mingyou Chen <qby140326@gmail.com>, 
 Ilya Gladyshev <ilya.gladyshev@linux.dev>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Guenter Roeck <linux@roeck-us.net>, Armin Wolf <W_Armin@gmx.de>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-hwmon@vger.kernel.org, linux-doc@vger.kernel.org, 
 Miqi Zhang <tsubakui39@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797302377; l=6283;
 i=tsubakui39@gmail.com; s=20261212; h=from:subject:message-id;
 bh=RWcSqAoVEUGCqtli96kPl4WG/7GEpDkd9AiL18I+BgU=;
 b=InFIEjKlkrPqKkiAC2z5qnTt3RDu1Dx7Wz3pBwpsoR8Uh7CvHyGshi62XkXGIYMvU3tVOFsN4
 I6eRRhOaLk1CAcIgncJYX9GmmnVbs8eqPfrxkTw0FsVe5T1qa6RE+HU
X-Developer-Key: i=tsubakui39@gmail.com; a=ed25519;
 pk=7zM5m4NvzHr0rwn6qxLwkStlbQSHVjPH3QS34kFPSQ4=
X-Endpoint-Received: by B4 Relay for tsubakui39@gmail.com/20261212 with auth_id=1857
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On some laptops exposing the Bitland MIFS control GUID, such as the
TIMI A29R (TM2127), GET for WMI_FN_SYSTEM_PER_MODE (0x0800) is not
implemented and WMAA returns the 32-byte request buffer untouched.
Because bitland-mifs-wmi registers a platform_profile handler anyway,
reading the profile returns -EIO and conflicts with another
platform_profile provider on the same machine.

Factor out bitland_mifs_wmi_invoke() and check at probe time whether
GET 0x0800 is echoed back verbatim. If so, skip registering the
platform_profile device and AC notifier, and guard the profile
notifier callbacks when pp_dev is NULL. Also return NOTIFY_DONE from
bitland_notifier_callback() for events it does not handle.

Reviewed-by: Mingyou Chen <qby140326@gmail.com>
Signed-off-by: Miqi Zhang <tsubakui39@gmail.com>
---
 drivers/platform/x86/bitland-mifs-wmi.c | 105 +++++++++++++++++++++++---------
 1 file changed, 75 insertions(+), 30 deletions(-)

diff --git a/drivers/platform/x86/bitland-mifs-wmi.c b/drivers/platform/x86/bitland-mifs-wmi.c
index e0f7911faad..31c0b11ab42 100644
--- a/drivers/platform/x86/bitland-mifs-wmi.c
+++ b/drivers/platform/x86/bitland-mifs-wmi.c
@@ -10,6 +10,7 @@
 #include <linux/acpi.h>
 #include <linux/array_size.h>
 #include <linux/bits.h>
+#include <linux/cleanup.h>
 #include <linux/container_of.h>
 #include <linux/dev_printk.h>
 #include <linux/dmi.h>
@@ -24,10 +25,12 @@
 #include <linux/kernel.h>
 #include <linux/leds.h>
 #include <linux/module.h>
+#include <linux/mutex.h>
 #include <linux/notifier.h>
 #include <linux/platform_profile.h>
 #include <linux/pm.h>
 #include <linux/power_supply.h>
+#include <linux/slab.h>
 #include <linux/stddef.h>
 #include <linux/string.h>
 #include <linux/sysfs.h>
@@ -305,21 +308,28 @@ struct bitland_mifs_wmi_data {
 	bool profile_saved;
 };
 
+static int bitland_mifs_wmi_invoke(struct bitland_mifs_wmi_data *data,
+				   const struct bitland_mifs_input *input,
+				   struct wmi_buffer *out)
+{
+	struct wmi_buffer in_buf = { .length = sizeof(*input), .data = (void *)input };
+
+	guard(mutex)(&data->lock);
+	return wmidev_invoke_method(data->wdev, 0, 1, &in_buf, out,
+				    sizeof(union bitland_mifs_output_buf));
+}
+
 static int bitland_mifs_wmi_call(struct bitland_mifs_wmi_data *data,
 				 const struct bitland_mifs_input *input,
 				 struct bitland_mifs_output_head_rc *output)
 {
-	struct wmi_buffer in_buf = { .length = sizeof(*input), .data = (void *)input };
-	struct wmi_buffer out_buf = { 0 };
+	struct wmi_buffer out_buf;
 	const u8 *payload_data;
 	__le16 return_code;
 	__le16 function;
 	int ret;
 
-	guard(mutex)(&data->lock);
-
-	ret = wmidev_invoke_method(data->wdev, 0, 1, &in_buf, &out_buf,
-				   sizeof(union bitland_mifs_output_buf));
+	ret = bitland_mifs_wmi_invoke(data, input, &out_buf);
 	if (ret)
 		return ret;
 
@@ -361,6 +371,27 @@ static int bitland_mifs_wmi_call(struct bitland_mifs_wmi_data *data,
 	return 0;
 }
 
+/* Some firmware leaves the request buffer unchanged for unsupported queries. */
+static bool bitland_mifs_query_echoed(struct bitland_mifs_wmi_data *data,
+				      enum bitland_mifs_function function)
+{
+	struct bitland_mifs_input input = {
+		.operation = cpu_to_le16(WMI_METHOD_GET),
+		.function = cpu_to_le16(function),
+	};
+	struct wmi_buffer out;
+
+	if (bitland_mifs_wmi_invoke(data, &input, &out))
+		return false;
+
+	void *reply __free(kfree) = out.data;
+
+	if (out.length != sizeof(input))
+		return false;
+
+	return !memcmp(reply, &input, sizeof(input));
+}
+
 static int laptop_profile_get(struct device *dev,
 			      enum platform_profile_option *profile)
 {
@@ -923,23 +954,51 @@ static int bitland_notifier_callback(struct notifier_block *nb,
 		brightness = data;
 		led_classdev_notify_brightness_hw_changed(&data_ctx->kbd_led,
 							  *brightness);
-		break;
+		return NOTIFY_OK;
 	case BITLAND_NOTIFY_PLATFORM_PROFILE:
+		if (!data_ctx->pp_dev)
+			return NOTIFY_DONE;
+
 		platform_profile_notify(data_ctx->pp_dev);
-		break;
+		return NOTIFY_OK;
 	case BITLAND_NOTIFY_PLATFORM_PROFILE_CYCLE:
-		if (data_ctx->pp_dev)
-			platform_profile_cycle();
-		break;
+		if (!data_ctx->pp_dev)
+			return NOTIFY_DONE;
+
+		platform_profile_cycle();
+		return NOTIFY_OK;
 	case BITLAND_NOTIFY_HWMON:
 		fan_info = data;
 
 		hwmon_notify_event(data_ctx->hwmon_dev, hwmon_fan,
 				   hwmon_fan_input, fan_info->channel);
-		break;
+		return NOTIFY_OK;
+	default:
+		return NOTIFY_DONE;
 	}
+}
+
+static int bitland_mifs_register_profile(struct bitland_mifs_wmi_data *data)
+{
+	struct device *dev = &data->wdev->dev;
+	int ret;
+
+	if (bitland_mifs_query_echoed(data, WMI_FN_SYSTEM_PER_MODE))
+		return 0;
+
+	data->pp_dev = devm_platform_profile_register(dev, DRV_NAME, data, &laptop_profile_ops);
+	if (IS_ERR(data->pp_dev))
+		return PTR_ERR(data->pp_dev);
+
+	if (!bitland_has_battery_entries(data->quirks))
+		return 0;
 
-	return NOTIFY_OK;
+	data->ac_notifier.notifier_call = bitland_ac_notify;
+	ret = register_acpi_notifier(&data->ac_notifier);
+	if (ret)
+		return ret;
+
+	return devm_add_action_or_reset(dev, bitland_ac_notifier_unregister, &data->ac_notifier);
 }
 
 static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
@@ -996,23 +1055,9 @@ static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
 	}
 
 	/* Register platform profile */
-	drv_data->pp_dev = devm_platform_profile_register(&wdev->dev, DRV_NAME, drv_data,
-							  &laptop_profile_ops);
-	if (IS_ERR(drv_data->pp_dev))
-		return PTR_ERR(drv_data->pp_dev);
-
-	if (bitland_has_battery_entries(drv_data->quirks)) {
-		drv_data->ac_notifier.notifier_call = bitland_ac_notify;
-		ret = register_acpi_notifier(&drv_data->ac_notifier);
-		if (ret)
-			return ret;
-
-		ret = devm_add_action_or_reset(&wdev->dev,
-					       bitland_ac_notifier_unregister,
-					       &drv_data->ac_notifier);
-		if (ret)
-			return ret;
-	}
+	ret = bitland_mifs_register_profile(drv_data);
+	if (ret)
+		return ret;
 
 	/* Register hwmon */
 	drv_data->hwmon_dev = devm_hwmon_device_register_with_info(&wdev->dev,

-- 
2.56.1

