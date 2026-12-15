From: Miqi Zhang <tsubakui39@gmail.com>
Date: Tue, 15 Dec 2026 10:37:51 +0800
Subject: [PATCH v3 2/4] platform/x86: bitland-mifs-wmi: Skip echoed hwmon
 queries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-huaqin-hqwi-tm2127-v3-2-f24c0525c877@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797302377; l=3727;
 i=tsubakui39@gmail.com; s=20261212; h=from:subject:message-id;
 bh=3gCEFXePQ9w0pc1MdR1kChHdQ7mI4KSn6LX1hNWhdQA=;
 b=EE1c1Gple0nZjAeY4Ebs51W6kYaHE91PSOZE6txeEJE78zQX3gfe4w35PNWvoUTiez7JwIiyL
 2BTsPbCejLSDPO/05V6OB583FLa+IoT5IFqxJDyI2L8JEn1rpdf7ZRc
X-Developer-Key: i=tsubakui39@gmail.com; a=ed25519;
 pk=7zM5m4NvzHr0rwn6qxLwkStlbQSHVjPH3QS34kFPSQ4=
X-Endpoint-Received: by B4 Relay for tsubakui39@gmail.com/20261212 with auth_id=1857
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some firmware exposing the Bitland MIFS control GUID (such as the TIMI
A29R / TM2127) echoes GET requests for WMI_FN_FAN_SPEEDS (0x0d00) and
WMI_FN_CPU_THERMOMETER (0x1600) back unchanged, leaving all hwmon
attributes returning -EIO.

Check both functions during probe with bitland_mifs_query_echoed(),
expose only supported sensor types in laptop_hwmon_is_visible(), and
skip registering the hwmon device when neither is supported. Guard
hwmon_notify_event() when fan sensors are absent.

Reviewed-by: Mingyou Chen <qby140326@gmail.com>
Signed-off-by: Miqi Zhang <tsubakui39@gmail.com>
---
 drivers/platform/x86/bitland-mifs-wmi.c | 46 +++++++++++++++++++++++++++------
 1 file changed, 38 insertions(+), 8 deletions(-)

diff --git a/drivers/platform/x86/bitland-mifs-wmi.c b/drivers/platform/x86/bitland-mifs-wmi.c
index 31c0b11ab42..f032aeb775b 100644
--- a/drivers/platform/x86/bitland-mifs-wmi.c
+++ b/drivers/platform/x86/bitland-mifs-wmi.c
@@ -306,6 +306,8 @@ struct bitland_mifs_wmi_data {
 	const struct bitland_mifs_quirks *quirks;
 	enum platform_profile_option saved_profile;
 	bool profile_saved;
+	bool has_fans;
+	bool has_temp;
 };
 
 static int bitland_mifs_wmi_invoke(struct bitland_mifs_wmi_data *data,
@@ -633,6 +635,21 @@ static const char *const fan_labels[] = {
 	"SYS", /* 2 */
 };
 
+static umode_t laptop_hwmon_is_visible(const void *drvdata, enum hwmon_sensor_types type,
+				       u32 attr, int channel)
+{
+	const struct bitland_mifs_wmi_data *data = drvdata;
+
+	switch (type) {
+	case hwmon_temp:
+		return data->has_temp ? 0444 : 0;
+	case hwmon_fan:
+		return data->has_fans ? 0444 : 0;
+	default:
+		return 0;
+	}
+}
+
 static int laptop_hwmon_read(struct device *dev, enum hwmon_sensor_types type,
 			     u32 attr, int channel, long *val)
 {
@@ -696,7 +713,7 @@ static const struct hwmon_channel_info *laptop_hwmon_info[] = {
 };
 
 static const struct hwmon_ops laptop_hwmon_ops = {
-	.visible = 0444,
+	.is_visible = laptop_hwmon_is_visible,
 	.read = laptop_hwmon_read,
 	.read_string = laptop_hwmon_read_string,
 };
@@ -706,6 +723,20 @@ static const struct hwmon_chip_info laptop_chip_info = {
 	.info = laptop_hwmon_info,
 };
 
+static int bitland_mifs_register_hwmon(struct bitland_mifs_wmi_data *data)
+{
+	struct device *dev = &data->wdev->dev;
+
+	data->has_fans = !bitland_mifs_query_echoed(data, WMI_FN_FAN_SPEEDS);
+	data->has_temp = !bitland_mifs_query_echoed(data, WMI_FN_CPU_THERMOMETER);
+	if (!data->has_fans && !data->has_temp)
+		return 0;
+
+	data->hwmon_dev = devm_hwmon_device_register_with_info(dev, "bitland_mifs", data,
+							       &laptop_chip_info, NULL);
+	return PTR_ERR_OR_ZERO(data->hwmon_dev);
+}
+
 static int laptop_kbd_led_set(struct led_classdev *led_cdev,
 			      enum led_brightness value)
 {
@@ -968,6 +999,9 @@ static int bitland_notifier_callback(struct notifier_block *nb,
 		platform_profile_cycle();
 		return NOTIFY_OK;
 	case BITLAND_NOTIFY_HWMON:
+		if (!data_ctx->has_fans)
+			return NOTIFY_DONE;
+
 		fan_info = data;
 
 		hwmon_notify_event(data_ctx->hwmon_dev, hwmon_fan,
@@ -1060,13 +1094,9 @@ static int bitland_mifs_wmi_probe(struct wmi_device *wdev, const void *context)
 		return ret;
 
 	/* Register hwmon */
-	drv_data->hwmon_dev = devm_hwmon_device_register_with_info(&wdev->dev,
-								   "bitland_mifs",
-								   drv_data,
-								   &laptop_chip_info,
-								   NULL);
-	if (IS_ERR(drv_data->hwmon_dev))
-		return PTR_ERR(drv_data->hwmon_dev);
+	ret = bitland_mifs_register_hwmon(drv_data);
+	if (ret)
+		return ret;
 
 	/* Register keyboard LED */
 	drv_data->kbd_led.max_brightness = 3;

-- 
2.56.1

