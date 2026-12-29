From: =?utf-8?q?Umut_=C3=87a=C4=9Fan_DEM=C4=B0RER?= <umutcagand@protonmail.com>
Date: Tue, 29 Dec 2026 22:31:42 +0300
Subject: [PATCH] HID: msi: Add battery level of the FORGE GK600 TKL
 WIRELESS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261229-hid-msi-gk600-battery-v1-1-1216f231c368@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMQQrCMBAAvxL23IU01Ur6Felhk67tKo2SjaKU/
 l2ixxmG2UA5CysMZoPML1G5JxhM2xiIC6WZUSYYDDjr+tY5j4tMuKrgfOutxUClcP7gMXZ88J5
 OHbXQGHhkvsj79z2Pf9ZnuHIsdVaLQMoYMqW4VLWSFs6w71/Ck+mgkgAAAA==
X-Change-ID: 20261229-hid-msi-gk600-battery-5c3e499a73a1
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Umut_=C3=87a=C4=9Fan_DEM=C4=B0RER?= <umutcagand@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798572703; l=13282;
 i=umutcagand@protonmail.com; s=lkml; h=from:subject:message-id;
 bh=WirUIn0cRc+JQKifCT5AwLUbjPjDHp3Y5n2+k2V1K2c=;
 b=R1vpg94vQTgi6DFm0GGeI/3+7bFisbDOuSrddhyHSfOEPvErCZV2hzfMC8tlGuwjsTlZda6yk
 hKaUAhqB/f4CNk3+LxfrgK4KC2CyUp4yHzHNhoufkw9O3bSkFXy/mND
X-Developer-Key: i=umutcagand@protonmail.com; a=ed25519;
 pk=0UKI+lKVbovo4Wc1+LUkvF7w0O3KnnDuLGOdwM9gLbI=
X-Endpoint-Received: by B4 Relay for umutcagand@protonmail.com/lkml with auth_id=2047
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The 2.4 GHz receiver (0db0:8a8f) of the MSI FORGE GK600 TKL WIRELESS
keyboard only tells the battery level when asked: the output report
"20 01 00 .. <checksum>" on the interface with usage page 0xff60 is
answered by an input report with the same first three bytes, followed by
the level in percent, or 0 while the keyboard is offline. It does not
tell whether the keyboard is charging, so the battery is always reported
as discharging, the default of hid-input.

Map that byte to a battery usage, so that hid-input creates the power
supply, and send the request once a minute. Keep the last level for half
an hour while the keyboard is offline, as it goes to sleep after a few
minutes, then report the battery as not present.

Keep hid-input from querying the level with GET_REPORT, and report the
battery as not present until the first reply. Otherwise UPower, which
reads the level as soon as the battery appears, ignored the battery.

Programs that have the hidraw node of this interface open also see the
replies to the driver's requests.

Two of the receiver's interfaces have the endpoint addresses by which
the driver recognizes the Claw, so keep the Claw code away from them.

The request was documented by the BatteryHub and HaloBattery projects.

The code and this changelog were written by an AI coding assistant,
Claude Opus 5.6. The submitter asked it for battery reporting in the
kernel that builds on what similar drivers do, and to address findings
of AI reviews.

Link: https://github.com/HeyOkay/HaloBattery/pull/790
Signed-off-by: Umut Çağan DEMİRER <umutcagand@protonmail.com>
---
Tested with a FORGE GK600 TKL WIRELESS (keyboard firmware 1.22, receiver
bcdDevice 1.38) on 7.5-rc0, with earlier revisions of hid-msi built as
an external module: the level shows up in UPower and KDE and is updated,
the keyboard works, also after replugging the receiver and after s2idle,
and polling works with USB autosuspend enabled.

Tested this revision in a VM with KASAN, lockdep and debug objects. With
the real receiver passed through: nothing is reported before the first
reply, then the level. With one emulated by dummy_hcd and f_hid: first
read before any reply, level updates, other and out of range replies,
going offline and coming back, device suspend (pm_test), autosuspend,
replugging and unbind/bind. The offline and suspend cases ran with
shorter poll and expiry times. hid-msi.o also builds with
CONFIG_HID_BATTERY_STRENGTH disabled.

Not tested on MSI Claw devices, which I do not have.
---
 drivers/hid/Kconfig     |   6 +-
 drivers/hid/hid-ids.h   |   1 +
 drivers/hid/hid-input.c |   2 +
 drivers/hid/hid-msi.c   | 181 +++++++++++++++++++++++++++++++++++++++++++++++-
 4 files changed, 186 insertions(+), 4 deletions(-)

diff --git a/drivers/hid/Kconfig b/drivers/hid/Kconfig
index 7c4c47afb..777983f5e 100644
--- a/drivers/hid/Kconfig
+++ b/drivers/hid/Kconfig
@@ -499,13 +499,15 @@ config HID_GT683R
 	  - MSI GT683R
 
 config HID_MSI
-	tristate "MSI Claw Gamepad Support"
+	tristate "MSI Claw gamepad and wireless keyboard support"
 	depends on USB_HID
 	select NEW_LEDS
 	select LEDS_CLASS
 	select LEDS_CLASS_MULTICOLOR
 	help
-	Support for the MSI Claw RGB and controller configuration
+	Support for the MSI Claw RGB and controller configuration, and for the
+	battery level of the MSI FORGE GK600 TKL WIRELESS keyboard. The latter
+	needs HID_BATTERY_STRENGTH.
 
 	Say Y here to include configuration interface support for the MSI Claw Line
 	of Handheld Console Controllers. Say M here to compile this driver as a
diff --git a/drivers/hid/hid-ids.h b/drivers/hid/hid-ids.h
index 2131f8922..f72be309e 100644
--- a/drivers/hid/hid-ids.h
+++ b/drivers/hid/hid-ids.h
@@ -1124,6 +1124,7 @@
 #define USB_DEVICE_ID_MSI_CLAW_DINPUT	0x1902
 #define USB_DEVICE_ID_MSI_CLAW_DESKTOP	0x1903
 #define USB_DEVICE_ID_MSI_CLAW_BIOS	0x1904
+#define USB_DEVICE_ID_MSI_GK600_RECEIVER	0x8a8f
 
 #define USB_VENDOR_ID_NATIONAL_SEMICONDUCTOR 0x0400
 #define USB_DEVICE_ID_N_S_HARMONY	0xc359
diff --git a/drivers/hid/hid-input.c b/drivers/hid/hid-input.c
index 20d4cd8a6..95e7e6aec 100644
--- a/drivers/hid/hid-input.c
+++ b/drivers/hid/hid-input.c
@@ -392,6 +392,8 @@ static const struct hid_device_id hid_battery_quirks[] = {
 	{ HID_BLUETOOTH_DEVICE(USB_VENDOR_ID_LOGITECH,
 		USB_DEVICE_ID_LOGITECH_DINOVO_EDGE_KBD),
 	  HID_BATTERY_QUIRK_IGNORE },
+	{ HID_USB_DEVICE(USB_VENDOR_ID_MSI_2, USB_DEVICE_ID_MSI_GK600_RECEIVER),
+	  HID_BATTERY_QUIRK_AVOID_QUERY | HID_BATTERY_QUIRK_DYNAMIC },
 	{ HID_USB_DEVICE(USB_VENDOR_ID_UGEE, USB_DEVICE_ID_UGEE_XPPEN_TABLET_DECO_L),
 	  HID_BATTERY_QUIRK_AVOID_QUERY },
 	{ HID_USB_DEVICE(USB_VENDOR_ID_UGEE, USB_DEVICE_ID_UGEE_XPPEN_TABLET_DECO_PRO_MW),
diff --git a/drivers/hid/hid-msi.c b/drivers/hid/hid-msi.c
index 23d731f70..a6f6ce4a5 100644
--- a/drivers/hid/hid-msi.c
+++ b/drivers/hid/hid-msi.c
@@ -1,6 +1,6 @@
 // SPDX-License-Identifier: GPL-2.0-or-later
 /*
- *  HID driver for MSI Claw Handheld PC gamepads.
+ *  HID driver for MSI Claw Handheld PC gamepads and MSI keyboards.
  *
  *  Provides configuration support for the MSI Claw series of handheld PC
  *  gamepads. Multiple iterations of the device firmware has led to some
@@ -21,12 +21,14 @@
 #include <linux/delay.h>
 #include <linux/device.h>
 #include <linux/hid.h>
+#include <linux/jiffies.h>
 #include <linux/kobject.h>
 #include <linux/led-class-multicolor.h>
 #include <linux/leds.h>
 #include <linux/module.h>
 #include <linux/mutex.h>
 #include <linux/pm.h>
+#include <linux/power_supply.h>
 #include <linux/spinlock.h>
 #include <linux/sysfs.h>
 #include <linux/types.h>
@@ -374,6 +376,12 @@ struct claw_drvdata {
 	u16 rgb_addr;
 };
 
+/* The endpoint addresses of the receiver overlap with those of the Claw. */
+static bool is_gk600(struct hid_device *hdev)
+{
+	return hdev->product == USB_DEVICE_ID_MSI_GK600_RECEIVER;
+}
+
 static int get_endpoint_address(struct hid_device *hdev)
 {
 	struct usb_host_endpoint *ep;
@@ -550,11 +558,160 @@ static int claw_raw_event(struct claw_drvdata *drvdata, struct hid_report *repor
 	return ret;
 }
 
+/* MSI FORGE GK600 TKL WIRELESS: battery level through the 2.4 GHz receiver */
+
+#define GK600_VENDOR_USAGE		0xff600061
+#define GK600_BATTERY_INTERVAL		(60 * HZ)
+#define GK600_BATTERY_EXPIRY		(30 * 60 * HZ)
+
+/* Report ID 0, command, padding and checksum. The reply is 20 01 00 <percent>. */
+static const u8 gk600_battery_request[] = { 0x00, 0x20, 0x01, 0x00, [32] = 0x21 };
+
+struct gk600_drvdata {
+	struct hid_device *hdev;
+	struct delayed_work battery_work;
+	unsigned long last_level; /* jiffies */
+	u8 *request;
+};
+
+static struct hid_battery *gk600_get_battery(struct hid_device *hdev)
+{
+#ifdef CONFIG_HID_BATTERY_STRENGTH
+	return hid_get_battery(hdev);
+#else
+	return NULL;
+#endif
+}
+
+static void gk600_battery_work_fn(struct work_struct *work)
+{
+	struct gk600_drvdata *drvdata = container_of(work, struct gk600_drvdata,
+						     battery_work.work);
+	struct hid_device *hdev = drvdata->hdev;
+	int ret;
+
+	/* The receiver may be runtime suspended. */
+	ret = hid_hw_power(hdev, PM_HINT_FULLON);
+	if (!ret) {
+		ret = hid_hw_output_report(hdev, drvdata->request,
+					   sizeof(gk600_battery_request));
+		hid_hw_power(hdev, PM_HINT_NORMAL);
+	}
+	if (ret < 0)
+		hid_dbg(hdev, "Failed to request the battery level: %d\n", ret);
+
+	queue_delayed_work(system_freezable_power_efficient_wq, &drvdata->battery_work,
+			   GK600_BATTERY_INTERVAL);
+}
+
+/*
+ * The vendor interface has no input device, so hid-input creates the battery but
+ * never processes its reports. Update the battery here.
+ */
+static int gk600_raw_event(struct hid_device *hdev, u8 *data, int size)
+{
+	struct gk600_drvdata *drvdata = hid_get_drvdata(hdev);
+	struct hid_battery *bat = gk600_get_battery(hdev);
+
+	if (!bat || size < 4 || memcmp(data, &gk600_battery_request[1], 3) ||
+	    data[3] > 100)
+		return 0;
+
+	/* The keyboard is offline. It may just be asleep, so keep the level for a while. */
+	if (!data[3]) {
+		if (bat->present &&
+		    time_after(jiffies, drvdata->last_level + GK600_BATTERY_EXPIRY)) {
+			bat->present = false;
+			power_supply_changed(bat->ps);
+		}
+		return 0;
+	}
+
+	drvdata->last_level = jiffies;
+	bat->present = true;
+	bat->capacity = data[3];
+	bat->status = HID_BATTERY_REPORTED;
+	power_supply_changed(bat->ps);
+
+	return 0;
+}
+
+static int gk600_probe(struct hid_device *hdev)
+{
+	unsigned int connect_mask = HID_CONNECT_DEFAULT;
+	struct gk600_drvdata *drvdata;
+	int ret;
+
+	drvdata = devm_kzalloc_obj(&hdev->dev, *drvdata);
+	if (!drvdata)
+		return -ENOMEM;
+
+	drvdata->request = devm_kmemdup(&hdev->dev, gk600_battery_request,
+					sizeof(gk600_battery_request), GFP_KERNEL);
+	if (!drvdata->request)
+		return -ENOMEM;
+
+	drvdata->hdev = hdev;
+	INIT_DELAYED_WORK(&drvdata->battery_work, gk600_battery_work_fn);
+	hid_set_drvdata(hdev, drvdata);
+
+	ret = hid_parse(hdev);
+	if (ret)
+		return ret;
+
+	/* Let hid-input look at the vendor collection, see msi_input_mapping() */
+	if (hdev->collection[0].usage == GK600_VENDOR_USAGE)
+		connect_mask |= HID_CONNECT_HIDINPUT_FORCE;
+
+	hdev->quirks |= HID_QUIRK_INPUT_PER_APP;
+	ret = hid_hw_start(hdev, connect_mask);
+	if (ret || !gk600_get_battery(hdev))
+		return ret;
+
+	ret = hid_hw_open(hdev);
+	if (ret) {
+		hid_hw_stop(hdev);
+		return ret;
+	}
+
+	queue_delayed_work(system_freezable_power_efficient_wq, &drvdata->battery_work, HZ);
+	return 0;
+}
+
+static void gk600_remove(struct hid_device *hdev)
+{
+	struct gk600_drvdata *drvdata = hid_get_drvdata(hdev);
+
+	if (gk600_get_battery(hdev)) {
+		cancel_delayed_work_sync(&drvdata->battery_work);
+		hid_hw_close(hdev);
+	}
+	hid_hw_stop(hdev);
+}
+
+static int msi_input_mapping(struct hid_device *hdev, struct hid_input *hi,
+			     struct hid_field *field, struct hid_usage *usage,
+			     unsigned long **bit, int *max)
+{
+	if (!is_gk600(hdev) || field->application != GK600_VENDOR_USAGE)
+		return 0;
+
+	/* hid-input creates the battery from this usage. */
+	if (field->report_type != HID_INPUT_REPORT || usage->usage_index != 3)
+		return -1;
+
+	usage->hid = HID_BAT_ABSOLUTESTATEOFCHARGE;
+	return 0;
+}
+
 static int msi_raw_event(struct hid_device *hdev, struct hid_report *report,
 			 u8 *data, int size)
 {
 	struct claw_drvdata *drvdata = hid_get_drvdata(hdev);
 
+	if (is_gk600(hdev))
+		return gk600_raw_event(hdev, data, size);
+
 	if (!drvdata || (drvdata->ep != CLAW_XINPUT_CFG_INTF_IN &&
 			 drvdata->ep != CLAW_DINPUT_CFG_INTF_IN))
 		return 0;
@@ -1893,6 +2050,13 @@ static int msi_probe(struct hid_device *hdev, const struct hid_device_id *id)
 		goto err_probe;
 	}
 
+	if (is_gk600(hdev)) {
+		ret = gk600_probe(hdev);
+		if (ret)
+			goto err_probe;
+		return 0;
+	}
+
 	ret = hid_parse(hdev);
 	if (ret)
 		goto err_probe;
@@ -1963,6 +2127,11 @@ static void msi_remove(struct hid_device *hdev)
 	int ret;
 	u8 ep;
 
+	if (is_gk600(hdev)) {
+		gk600_remove(hdev);
+		return;
+	}
+
 	/* Safe assumption. SET_INTERFACE ioctl can't be used while driver is bound */
 	ret = get_endpoint_address(hdev);
 	if (ret <= 0)
@@ -1993,6 +2162,9 @@ static int msi_resume(struct hid_device *hdev)
 	int ret;
 	u8 ep;
 
+	if (is_gk600(hdev))
+		return 0;
+
 	/* Safe assumption. SET_INTERFACE ioctl can't be used while driver is bound */
 	ret = get_endpoint_address(hdev);
 	if (ret <= 0)
@@ -2024,6 +2196,9 @@ static int msi_suspend(struct hid_device *hdev, pm_message_t msg)
 	int ret;
 	u8 ep;
 
+	if (is_gk600(hdev))
+		return 0;
+
 	/* Safe assumption. SET_INTERFACE ioctl can't be used while driver is bound */
 	ret = get_endpoint_address(hdev);
 	if (ret <= 0)
@@ -2041,6 +2216,7 @@ static const struct hid_device_id msi_devices[] = {
 	{ HID_USB_DEVICE(USB_VENDOR_ID_MSI_2, USB_DEVICE_ID_MSI_CLAW_DINPUT) },
 	{ HID_USB_DEVICE(USB_VENDOR_ID_MSI_2, USB_DEVICE_ID_MSI_CLAW_DESKTOP) },
 	{ HID_USB_DEVICE(USB_VENDOR_ID_MSI_2, USB_DEVICE_ID_MSI_CLAW_BIOS) },
+	{ HID_USB_DEVICE(USB_VENDOR_ID_MSI_2, USB_DEVICE_ID_MSI_GK600_RECEIVER) },
 	{ }
 };
 MODULE_DEVICE_TABLE(hid, msi_devices);
@@ -2048,6 +2224,7 @@ MODULE_DEVICE_TABLE(hid, msi_devices);
 static struct hid_driver msi_driver = {
 	.name		= "hid-msi",
 	.id_table	= msi_devices,
+	.input_mapping	= msi_input_mapping,
 	.raw_event	= msi_raw_event,
 	.probe		= msi_probe,
 	.remove		= msi_remove,
@@ -2060,4 +2237,4 @@ MODULE_LICENSE("GPL");
 MODULE_AUTHOR("Denis Benato <denis.benato@linux.dev>");
 MODULE_AUTHOR("Zhouwang Huang <honjow311@gmail.com>");
 MODULE_AUTHOR("Derek J. Clark <derekjohn.clark@gmail.com>");
-MODULE_DESCRIPTION("HID driver for MSI Claw Handheld PC gamepads");
+MODULE_DESCRIPTION("HID driver for MSI Claw Handheld PC gamepads and MSI keyboards");

---
base-commit: ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7
change-id: 20261229-hid-msi-gk600-battery-5c3e499a73a1

Best regards,
--  
Umut Çağan DEMİRER <umutcagand@protonmail.com>

