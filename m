From: =?utf-8?q?Kutluk_Ka=C4=9Fan_T=C3=BCrkay?= <qaghan@proton.me>
Date: Sat, 19 Dec 2026 13:26:37 +0300
Subject: [PATCH] HID: ite: Add support for Acer Predator PHN16-73 keyboard
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261219-phn16-73-hid-ite-v1-1-0937b89e834a@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQqFIBBA0V+JWTeQGobvVx4tysacFhZaEUT/n
 tXyLO49IVFkSvArToi0c+I5ZIiyAOu7MBLykA2yklpIYXDxQWhsFHoekFdCR7VWvTWuMQpytkR
 yfLzLf/s5bf1Edn0+cF032XwGZXQAAAA=
X-Change-ID: 20261219-phn16-73-hid-ite-fe463bc9f793
To: Benjamin Tissoires <bentiss@kernel.org>, Jiri Kosina <jikos@kernel.org>
Cc: linux-kernel@vger.kernel.org, Hans de Goede <hansg@kernel.org>, 
 linux-input@vger.kernel.org, 
 =?utf-8?q?Kutluk_Ka=C4=9Fan_T=C3=BCrkay?= <qaghan@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4872; i=qaghan@proton.me;
 h=from:subject:message-id; bh=3F5qknLtaBRZwTGw5HluZFNG/jnMZWdbDMFmGc5LhOo=;
 b=owGbwMvMwCWm+1L2RKR8znbG02pJDNlq0f/LJ1r/yHjBmyV5LufAN6foPWV826Q/ThTIunybY
 dbTDWJ3OkpZGMS4GGTFFFmscz6f6kma9a2bZZ8HzBxWJpAhDFycAjCREzqMDL0rcg8XcG1LsC/I
 eBxYe2TqxttRerYbu5i/h9Z3t9s43GBkOL7nwf4Hp3tnhJrcUtd/e3y2ErvOjTWlntrJz25cZIr
 YxA8A
X-Developer-Key: i=qaghan@proton.me; a=openpgp;
 fpr=3B6CF3CA8C629AF68B04BE482DE91DC8591F6CB7
X-Endpoint-Received: by B4 Relay for qaghan@proton.me/default with auth_id=1900
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the Acer Predator PHN16-73 I2C-HID keyboard controller (1025:174b)
to hid-ite so its airplane mode key works via the existing rfkill quirk,
and cycle the platform profile when the performance mode button is pressed.

Signed-off-by: Kutluk Kağan Türkay <qaghan@proton.me>
---
 drivers/hid/hid-ids.h |  3 +++
 drivers/hid/hid-ite.c | 63 ++++++++++++++++++++++++++++++++++++++++++++++-----
 2 files changed, 60 insertions(+), 6 deletions(-)

diff --git a/drivers/hid/hid-ids.h b/drivers/hid/hid-ids.h
index 9134e3ef7..cef99eb79 100644
--- a/drivers/hid/hid-ids.h
+++ b/drivers/hid/hid-ids.h
@@ -39,6 +39,9 @@
 #define USB_DEVICE_ID_ACECAD_FLAIR	0x0004
 #define USB_DEVICE_ID_ACECAD_302	0x0008
 
+#define I2C_VENDOR_ID_ACER		0x1025
+#define I2C_DEVICE_ID_ACER_174B		0x174b
+
 #define USB_VENDOR_ID_ACRUX		0x1a34
 
 #define USB_VENDOR_ID_ACTIONSTAR	0x2101
diff --git a/drivers/hid/hid-ite.c b/drivers/hid/hid-ite.c
index 63908f24b..d76a66369 100644
--- a/drivers/hid/hid-ite.c
+++ b/drivers/hid/hid-ite.c
@@ -8,16 +8,24 @@
 #include <linux/input.h>
 #include <linux/hid.h>
 #include <linux/module.h>
+#include <linux/platform_profile.h>
+#include <linux/workqueue.h>
 
 #include "hid-ids.h"
 
 #define QUIRK_TOUCHPAD_ON_OFF_REPORT		BIT(0)
+#define QUIRK_ACER_PROFILE_CYCLE		BIT(1)
+
+struct ite_drvdata {
+	unsigned long quirks;
+	struct work_struct profile_cycle_work;
+};
 
 static const __u8 *ite_report_fixup(struct hid_device *hdev, __u8 *rdesc, unsigned int *rsize)
 {
 
-	const struct hid_device_id *id = hid_get_drvdata(hdev);
-	unsigned long quirks = id->driver_data;
+	struct ite_drvdata *drvdata = hid_get_drvdata(hdev);
+	unsigned long quirks = drvdata->quirks;
 
 	if (quirks & QUIRK_TOUCHPAD_ON_OFF_REPORT) {
 		/* For Acer Aspire Switch 10 SW5-012 keyboard-dock */
@@ -46,8 +54,8 @@ static int ite_input_mapping(struct hid_device *hdev,
 		int *max)
 {
 
-	const struct hid_device_id *id = hid_get_drvdata(hdev);
-	unsigned long quirks = id->driver_data;
+	struct ite_drvdata *drvdata = hid_get_drvdata(hdev);
+	unsigned long quirks = drvdata->quirks;
 
 	if ((quirks & QUIRK_TOUCHPAD_ON_OFF_REPORT) &&
 	    (usage->hid & HID_USAGE_PAGE) == 0x00880000) {
@@ -67,6 +75,24 @@ static int ite_input_mapping(struct hid_device *hdev,
 	return 0;
 }
 
+static void ite_profile_cycle_work(struct work_struct *work)
+{
+	if (IS_REACHABLE(CONFIG_ACPI_PLATFORM_PROFILE))
+		platform_profile_cycle();
+}
+
+static int ite_raw_event(struct hid_device *hdev, struct hid_report *report,
+			 u8 *data, int size)
+{
+	struct ite_drvdata *drvdata = hid_get_drvdata(hdev);
+
+	if ((drvdata->quirks & QUIRK_ACER_PROFILE_CYCLE) &&
+	    report->id == 0x04 && size >= 2 && data[1] == 0x85)
+		schedule_work(&drvdata->profile_cycle_work);
+
+	return 0;
+}
+
 static int ite_event(struct hid_device *hdev, struct hid_field *field,
 		     struct hid_usage *usage, __s32 value)
 {
@@ -95,15 +121,36 @@ static int ite_event(struct hid_device *hdev, struct hid_field *field,
 
 static int ite_probe(struct hid_device *hdev, const struct hid_device_id *id)
 {
+	struct ite_drvdata *drvdata;
 	int ret;
 
-	hid_set_drvdata(hdev, (void *)id);
+	drvdata = devm_kzalloc_obj(&hdev->dev, *drvdata);
+	if (!drvdata)
+		return -ENOMEM;
+
+	drvdata->quirks = id->driver_data;
+	INIT_WORK(&drvdata->profile_cycle_work, ite_profile_cycle_work);
+	hid_set_drvdata(hdev, drvdata);
 
 	ret = hid_open_report(hdev);
 	if (ret)
 		return ret;
 
-	return hid_hw_start(hdev, HID_CONNECT_DEFAULT);
+	ret = hid_hw_start(hdev, HID_CONNECT_DEFAULT);
+	if (ret) {
+		cancel_work_sync(&drvdata->profile_cycle_work);
+		return ret;
+	}
+
+	return 0;
+}
+
+static void ite_remove(struct hid_device *hdev)
+{
+	struct ite_drvdata *drvdata = hid_get_drvdata(hdev);
+
+	hid_hw_stop(hdev);
+	cancel_work_sync(&drvdata->profile_cycle_work);
 }
 
 static const struct hid_device_id ite_devices[] = {
@@ -129,6 +176,8 @@ static const struct hid_device_id ite_devices[] = {
 		     USB_VENDOR_ID_SYNAPTICS,
 		     USB_DEVICE_ID_SYNAPTICS_ACER_SWITCH5_017),
 	  .driver_data = QUIRK_TOUCHPAD_ON_OFF_REPORT },
+	{ HID_I2C_DEVICE(I2C_VENDOR_ID_ACER, I2C_DEVICE_ID_ACER_174B),
+	  .driver_data = QUIRK_ACER_PROFILE_CYCLE },
 	{ }
 };
 MODULE_DEVICE_TABLE(hid, ite_devices);
@@ -137,8 +186,10 @@ static struct hid_driver ite_driver = {
 	.name = "itetech",
 	.id_table = ite_devices,
 	.probe = ite_probe,
+	.remove = ite_remove,
 	.report_fixup = ite_report_fixup,
 	.input_mapping = ite_input_mapping,
+	.raw_event = ite_raw_event,
 	.event = ite_event,
 };
 module_hid_driver(ite_driver);

---
base-commit: 05d8c8475bbbe25471dce23ae7198321c11dc6fc
change-id: 20261219-phn16-73-hid-ite-fe463bc9f793

Best regards,
--  
Kutluk Kağan Türkay <qaghan@proton.me>

