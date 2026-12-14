From: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
Date: Mon, 14 Dec 2026 22:55:05 +0100
Subject: [PATCH v2 2/2] HID: asus: Add the keyboard backlight of the
 Zenbook A14
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-hid-asus-a14-v2-2-515a167c5295@yahoo.com>
References: <20261214-b4-hid-asus-a14-v2-0-515a167c5295@yahoo.com>
In-Reply-To: <20261214-b4-hid-asus-a14-v2-0-515a167c5295@yahoo.com>
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-input@vger.kernel.org, Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797285303; l=8748;
 i=serdeliuk@yahoo.com; s=20240326; h=from:subject:message-id;
 bh=irb+HsYE4XQCUFFLBTOU1Y+1fGRowyYcUHS0AM1HrBg=;
 b=2paER/T/QNXIdEiDw3vlm5dX6onWHZZbf3Qq/MAuxpsXFK/Pqg5Oy0xGBJnT13reWZUiQIC++
 7vTDZbGbVJFCURXa2pOAGm1BcT98fSrREOqzn23Iob/tRtQ70dLqpLo
X-Developer-Key: i=serdeliuk@yahoo.com; a=ed25519;
 pk=aWyveUE11qfDOOlRIFayXukrNn39BvZ9k9uq94dAsgY=
X-Endpoint-Received: by B4 Relay for serdeliuk@yahoo.com/20240326 with auth_id=147
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hid-asus leaves the keyboard backlight to asus-wmi, which exists only on
x86. The Zenbook A14 is an arm64 laptop without WMI, so register an LED
for it in hid-asus.

The laptop has a single key for the backlight, Fn+F4, and the EC only
reports that it was pressed. Change the level in the driver and tell
userspace about it, like asus-wmi does.

GNOME only switches the light off and on with a toggle key, so the levels
in between would not be reachable with this key.

Send the enable command again after a suspend, like at probe.

Signed-off-by: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
---
 drivers/hid/hid-asus.c | 128 ++++++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 126 insertions(+), 2 deletions(-)

diff --git a/drivers/hid/hid-asus.c b/drivers/hid/hid-asus.c
index 6ee0f75cd531d70fb95c5554537779f3ed860ce3..15d9d624c286214254983987414674732c609177 100644
--- a/drivers/hid/hid-asus.c
+++ b/drivers/hid/hid-asus.c
@@ -104,6 +104,7 @@ MODULE_DESCRIPTION("Asus HID Keyboard and TouchPad");
 #define QUIRK_HID_FN_LOCK		BIT(14)
 #define QUIRK_FILTER_CAMERA_COMPANION	BIT(15)
 #define QUIRK_ZENBOOK_DUO_KEYBOARD	BIT(16)
+#define QUIRK_HID_KBD_LED		BIT(17)
 
 #define I2C_KEYBOARD_QUIRKS			(QUIRK_FIX_NOTEBOOK_REPORT | \
 						 QUIRK_NO_INIT_REPORTS | \
@@ -117,6 +118,7 @@ MODULE_DESCRIPTION("Asus HID Keyboard and TouchPad");
 enum asus_work_action_type {
 	FN_LOCK_SYNC,
 	BRIGHTNESS_SET,
+	KBD_LED_CYCLE,
 	WMI_FAN,
 	PLATFORM_PROFILE_CYCLE,
 };
@@ -154,6 +156,11 @@ struct asus_xgm_led {
 	struct hid_device *hdev;
 };
 
+struct asus_kbd_led {
+	struct led_classdev cdev;
+	struct hid_device *hdev;
+};
+
 struct asus_touchpad_info {
 	int max_x;
 	int max_y;
@@ -181,6 +188,7 @@ struct asus_drvdata {
 	struct asus_hid_listener listener;
 	bool fn_lock;
 	struct asus_xgm_led *xgm_led;
+	struct asus_kbd_led *kbd_led;
 };
 
 static int asus_report_battery(struct asus_drvdata *, u8 *, int);
@@ -463,6 +471,23 @@ static int asus_platform_profile_cycle(struct asus_drvdata *drvdata)
 	return 0;
 }
 
+static int asus_kbd_led_cycle(struct asus_drvdata *drvdata)
+{
+	struct asus_work_action *action;
+
+	action = kzalloc_obj(struct asus_work_action, GFP_ATOMIC);
+	if (!action)
+		return -ENOMEM;
+
+	action->type = KBD_LED_CYCLE;
+	INIT_LIST_HEAD(&action->node);
+
+	guard(spinlock_irqsave)(&drvdata->worker->lock);
+	asus_worker_schedule(drvdata->worker, action);
+
+	return 0;
+}
+
 static int asus_kbd_wmi_fan_send(struct asus_drvdata *drvdata, u8 *report_data,
 				 size_t report_size)
 {
@@ -524,6 +549,10 @@ static int asus_event(struct hid_device *hdev, struct hid_field *field,
 		case KEY_KBDILLUMDOWN:
 			return !asus_hid_event(ASUS_EV_BRTDOWN);
 		case KEY_KBDILLUMTOGGLE:
+			if (drvdata->kbd_led) {
+				ret = asus_kbd_led_cycle(drvdata);
+				return ret ? ret : 1;
+			}
 			return !asus_hid_event(ASUS_EV_BRTTOGGLE);
 		case KEY_FN_ESC:
 			if (drvdata->quirks & QUIRK_HID_FN_LOCK) {
@@ -766,7 +795,7 @@ static void asus_kbd_set_fn_lock(struct hid_device *hdev, bool enabled)
 		hid_err(hdev, "Asus failed to set fn lock: %d\n", ret);
 }
 
-static void asus_kbd_set_brightness(struct hid_device *hdev, u8 brightness)
+static int asus_kbd_set_brightness(struct hid_device *hdev, u8 brightness)
 {
 	const u8 buf[FEATURE_KBD_REPORT_SIZE] = {
 		FEATURE_KBD_REPORT_ID, 0xba, 0xc5, 0xc4, brightness
@@ -776,6 +805,46 @@ static void asus_kbd_set_brightness(struct hid_device *hdev, u8 brightness)
 	ret = asus_kbd_set_report(hdev, buf, sizeof(buf));
 	if (ret < 0)
 		hid_err(hdev, "Asus failed to set keyboard backlight: %d\n", ret);
+
+	return ret < 0 ? ret : 0;
+}
+
+/* Sent before the first brightness command and after a suspend */
+static int asus_kbd_led_enable(struct hid_device *hdev)
+{
+	const u8 buf[FEATURE_KBD_REPORT_SIZE] = {
+		FEATURE_KBD_REPORT_ID, 0xd0, 0x8f, 0x01
+	};
+	int ret;
+
+	ret = asus_kbd_set_report(hdev, buf, sizeof(buf));
+	if (ret < 0)
+		hid_err(hdev, "Asus failed to enable keyboard backlight: %d\n", ret);
+
+	return ret < 0 ? ret : 0;
+}
+
+static int asus_kbd_led_set(struct led_classdev *cdev, enum led_brightness value)
+{
+	struct asus_kbd_led *led = container_of(cdev, struct asus_kbd_led, cdev);
+
+	return asus_kbd_set_brightness(led->hdev, value);
+}
+
+/*
+ * There is a single key for the backlight. It goes one step up and from the
+ * highest level back to off.
+ */
+static void asus_kbd_led_next(struct asus_kbd_led *led)
+{
+	struct led_classdev *cdev = &led->cdev;
+	unsigned int level;
+
+	guard(mutex)(&cdev->led_access);
+
+	level = (cdev->brightness + 1) % (cdev->max_brightness + 1);
+	if (!led_set_brightness_sync(cdev, level))
+		led_classdev_notify_brightness_hw_changed(cdev, level);
 }
 
 static void asus_kbd_wmi_fan(struct hid_device *hdev, struct hid_raw_event_data *data)
@@ -839,6 +908,7 @@ static void asus_work(struct work_struct *work)
 {
 	struct asus_worker *worker = container_of(work, struct asus_worker, work);
 	struct asus_work_action *action = NULL;
+	struct asus_drvdata *drvdata;
 	unsigned long flags;
 	int ret;
 
@@ -863,6 +933,10 @@ static void asus_work(struct work_struct *work)
 	case BRIGHTNESS_SET:
 		asus_kbd_set_brightness(worker->hdev, action->data.brightness);
 		break;
+	case KBD_LED_CYCLE:
+		drvdata = hid_get_drvdata(worker->hdev);
+		asus_kbd_led_next(drvdata->kbd_led);
+		break;
 	case FN_LOCK_SYNC:
 		asus_kbd_set_fn_lock(worker->hdev, action->data.fn_lock);
 		break;
@@ -1563,6 +1637,40 @@ static int asus_xgm_init(struct hid_device *hdev, struct asus_drvdata *drvdata)
 	return ret;
 }
 
+static int asus_kbd_led_init(struct hid_device *hdev, struct asus_drvdata *drvdata)
+{
+	struct asus_kbd_led *led;
+	int ret;
+
+	led = devm_kzalloc_obj(&hdev->dev, *led);
+	if (!led)
+		return -ENOMEM;
+
+	led->hdev = hdev;
+	led->cdev.name = "asus::kbd_backlight";
+	led->cdev.brightness = ASUS_EV_MAX_BRIGHTNESS;
+	led->cdev.max_brightness = ASUS_EV_MAX_BRIGHTNESS;
+	led->cdev.brightness_set_blocking = asus_kbd_led_set;
+	led->cdev.flags = LED_CORE_SUSPENDRESUME | LED_BRIGHT_HW_CHANGED;
+
+	ret = asus_kbd_led_enable(hdev);
+	if (ret)
+		return ret;
+
+	/* The level cannot be read back, start with a known one */
+	ret = asus_kbd_led_set(&led->cdev, led->cdev.brightness);
+	if (ret)
+		return ret;
+
+	ret = led_classdev_register(&hdev->dev, &led->cdev);
+	if (ret)
+		return ret;
+
+	drvdata->kbd_led = led;
+
+	return 0;
+}
+
 static int __maybe_unused asus_resume(struct hid_device *hdev)
 {
 	struct asus_drvdata *drvdata = hid_get_drvdata(hdev);
@@ -1585,6 +1693,10 @@ static int __maybe_unused asus_reset_resume(struct hid_device *hdev)
 	if (!drvdata->tp)
 		asus_initialize_reports(hdev);
 
+	/* The LED core restores the level after this */
+	if (drvdata->kbd_led)
+		asus_kbd_led_enable(hdev);
+
 	if (drvdata->tp)
 		return asus_start_multitouch(hdev);
 
@@ -1721,6 +1833,13 @@ static int asus_probe(struct hid_device *hdev, const struct hid_device_id *id)
 		}
 	}
 
+	if ((drvdata->quirks & QUIRK_HID_KBD_LED) &&
+	    asus_has_report_id(hdev, FEATURE_KBD_REPORT_ID)) {
+		ret = asus_kbd_led_init(hdev, drvdata);
+		if (ret)
+			hid_warn(hdev, "Failed to initialize keyboard backlight: %d\n", ret);
+	}
+
 	/* Laptops keyboard backlight is always at 0x5a */
 	if (is_vendor && (drvdata->quirks & QUIRK_USE_KBD_BACKLIGHT) &&
 	    (asus_has_report_id(hdev, FEATURE_KBD_REPORT_ID)) &&
@@ -1762,6 +1881,8 @@ static int asus_probe(struct hid_device *hdev, const struct hid_device_id *id)
 		devm_led_classdev_unregister(&hdev->dev, &drvdata->xgm_led->cdev);
 
 	asus_worker_stop(drvdata->worker);
+	if (drvdata->kbd_led)
+		led_classdev_unregister(&drvdata->kbd_led->cdev);
 	hid_hw_stop(hdev);
 	return ret;
 }
@@ -1777,6 +1898,8 @@ static void asus_remove(struct hid_device *hdev)
 		devm_led_classdev_unregister(&hdev->dev, &drvdata->xgm_led->cdev);
 
 	asus_worker_stop(drvdata->worker);
+	if (drvdata->kbd_led)
+		led_classdev_unregister(&drvdata->kbd_led->cdev);
 	hid_hw_stop(hdev);
 }
 
@@ -1915,7 +2038,8 @@ static const struct hid_device_id asus_devices[] = {
 	  I2C_KEYBOARD_QUIRKS | QUIRK_FILTER_CAMERA_COMPANION },
 	{ HID_I2C_DEVICE(USB_VENDOR_ID_ASUSTEK,
 		USB_DEVICE_ID_ASUSTEK_I2C_ZENBOOK_A14_KEYBOARD),
-	  I2C_KEYBOARD_QUIRKS | QUIRK_FILTER_CAMERA_COMPANION },
+	  I2C_KEYBOARD_QUIRKS | QUIRK_FILTER_CAMERA_COMPANION |
+	  QUIRK_HID_KBD_LED },
 	{ HID_I2C_DEVICE(USB_VENDOR_ID_ASUSTEK,
 		USB_DEVICE_ID_ASUSTEK_I2C_TOUCHPAD), I2C_TOUCHPAD_QUIRKS },
 	{ HID_USB_DEVICE(USB_VENDOR_ID_ASUSTEK,

-- 
2.51.0

