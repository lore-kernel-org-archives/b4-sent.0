From: Michael Neys <michael@neys.be>
Date: Wed, 23 Dec 2026 20:36:30 +0100
Subject: [PATCH] HID: logitech-headset: add the PRO X3 LIGHTSPEED
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-pro-x3-v1-1-91a34d86822c@neys.be>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNj3YKifN0KY920FHNDs9Qks0RLk1QloOKCotS0zAqwQdGxEH5xaVJ
 WanIJSLdSbS0AjAk4i2oAAAA=
X-Change-ID: 20261223-pro-x3-fd716eb6a94e
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 =?utf-8?q?Filipe_La=C3=ADns?= <lains@riseup.net>
Cc: =?utf-8?q?M=C3=A9ven_Car?= <meven@kde.org>, linux-input@vger.kernel.org, 
 Michael Neys <michael@neys.be>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798054591; l=6977;
 i=michael@neys.be; s=20261223; h=from:subject:message-id;
 bh=wytK1umSDHFoh9m0gT+NLAfVEEexXEVJSgD4JdrqYnA=;
 b=zQh+17jF2JziEqcSjYr3NLmvd9JQ+ynorZDH+DlmbOCxmaykU6k5OQ/4JUeSPKoT2xKiOmmts
 fpiO/4XIRcWAKbwxu6wJt09pgKFlqjym1GvWsKK2ZB2Ubk9gBRyeH6+
X-Developer-Key: i=michael@neys.be; a=ed25519;
 pk=KiGBRgCDl43pn82WkyYjXI9pXJOfxW1eSyj6dlv4lAc=
X-Endpoint-Received: by B4 Relay for michael@neys.be/20261223 with auth_id=1982
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PRO X3 LIGHTSPEED receiver speaks the same vendor protocol as the
PRO X 2, but on report 0x50 instead of 0x51. Report 0x50 carries the
address of the headset in the second byte, so every field after it
moves along by one byte. The battery feature also sits at index 5
instead of 4 on this headset.

Describe each model with its battery request, the size of the extra
header and the battery feature index, and pass it in driver_data. The
PRO X 2 keeps the request and offsets it had.

On the PRO X3 the headset answers at address 0x23:

  request:   50 23 08 00 03 1a 00 03 00 05 0a
  reply:     50 23 0b 00 03 10 00 06 00 05 0a 64 64 00
  power off: 50 23 05 00 03 00 00 00
  power on:  50 23 05 00 03 00 00 01

The power frames follow the same one byte shift, so the existing
power handling works unchanged.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Michael Neys <michael@neys.be>
---
 drivers/hid/hid-ids.h              |  1 +
 drivers/hid/hid-logitech-headset.c | 62 +++++++++++++++++++++++++++++++-------
 2 files changed, 52 insertions(+), 11 deletions(-)

diff --git a/drivers/hid/hid-ids.h b/drivers/hid/hid-ids.h
index 9134e3ef7..f629cb585 100644
--- a/drivers/hid/hid-ids.h
+++ b/drivers/hid/hid-ids.h
@@ -955,6 +955,7 @@
 #define USB_DEVICE_ID_LOGITECH_Z_10_SPK	0x0a07
 #define USB_DEVICE_ID_LOGITECH_AUDIOHUB 0x0a0e
 #define USB_DEVICE_ID_LOGITECH_PRO_X_2_LIGHTSPEED	0x0af7
+#define USB_DEVICE_ID_LOGITECH_PRO_X3_LIGHTSPEED	0x0b45
 #define USB_DEVICE_ID_LOGITECH_T651	0xb00c
 #define USB_DEVICE_ID_LOGITECH_DINOVO_EDGE_KBD	0xb309
 #define USB_DEVICE_ID_LOGITECH_CASA_TOUCHPAD	0xbb00
diff --git a/drivers/hid/hid-logitech-headset.c b/drivers/hid/hid-logitech-headset.c
index 07261688a..8092d5d87 100644
--- a/drivers/hid/hid-logitech-headset.c
+++ b/drivers/hid/hid-logitech-headset.c
@@ -19,8 +19,11 @@
  * The receiver carries a consumer collection for the media keys and two vendor
  * collections. The battery answers on usage page 0xffa0, which exchanges fixed
  * size frames on report 0x51. One request is enough, there is no handshake.
+ *
+ * Newer receivers use report 0x50 instead, which carries the address of the
+ * headset in the second byte. Everything after it moves along by one byte, so
+ * the offsets below are for report 0x51 and a model adds its own header size.
  */
-#define LOGI_HEADSET_REPORT_ID		0x51
 #define LOGI_HEADSET_FRAME_SIZE		64
 
 /* Every frame names its kind in the second byte. */
@@ -28,9 +31,11 @@
 #define LOGI_HEADSET_KIND_POWER		0x05
 #define LOGI_HEADSET_KIND_BATTERY	0x0b
 
-/* Offsets into a battery frame, which carries a tag of its own. */
+/*
+ * Offsets into a battery frame, which carries a tag of its own: the index of
+ * the battery feature on the headset.
+ */
 #define LOGI_HEADSET_BATTERY_TAG	8
-#define LOGI_HEADSET_BATTERY_TAG_VALUE	0x04
 #define LOGI_HEADSET_BATTERY_LEVEL	10
 #define LOGI_HEADSET_BATTERY_STATE	12
 #define LOGI_HEADSET_STATE_CHARGING	0x02
@@ -46,12 +51,39 @@
 /* Wait between a power-on event and the request, so the radio link settles. */
 #define LOGI_HEADSET_WAKE_DELAY		HZ
 
-static const u8 logi_headset_battery_request[] = {
-	LOGI_HEADSET_REPORT_ID, 0x08, 0x00, 0x03, 0x1a, 0x00, 0x03, 0x00, 0x04, 0x0a
+struct logi_headset_model {
+	const u8 *request;	/* the battery request; its first byte is the report ID */
+	size_t request_len;
+	u8 offset;		/* header bytes in front of the report 0x51 layout */
+	u8 battery_tag;
+};
+
+static const u8 logi_headset_pro_x_2_request[] = {
+	0x51, 0x08, 0x00, 0x03, 0x1a, 0x00, 0x03, 0x00, 0x04, 0x0a
+};
+
+static const struct logi_headset_model logi_headset_pro_x_2 = {
+	.request = logi_headset_pro_x_2_request,
+	.request_len = sizeof(logi_headset_pro_x_2_request),
+	.offset = 0,
+	.battery_tag = 0x04,
+};
+
+/* Report 0x50, headset at address 0x23, battery feature at index 5. */
+static const u8 logi_headset_pro_x3_request[] = {
+	0x50, 0x23, 0x08, 0x00, 0x03, 0x1a, 0x00, 0x03, 0x00, 0x05, 0x0a
+};
+
+static const struct logi_headset_model logi_headset_pro_x3 = {
+	.request = logi_headset_pro_x3_request,
+	.request_len = sizeof(logi_headset_pro_x3_request),
+	.offset = 1,
+	.battery_tag = 0x05,
 };
 
 struct logi_headset {
 	struct hid_device *hdev;
+	const struct logi_headset_model *model;
 	struct power_supply *battery;
 	struct power_supply_desc desc;
 	struct delayed_work poll;
@@ -140,8 +172,7 @@ static int logi_headset_ask(struct logi_headset *headset)
 	if (!frame)
 		return -ENOMEM;
 
-	memcpy(frame, logi_headset_battery_request,
-	       sizeof(logi_headset_battery_request));
+	memcpy(frame, headset->model->request, headset->model->request_len);
 
 	/* Same fallback as hidraw, for a device without an interrupt out endpoint. */
 	ret = hid_hw_output_report(headset->hdev, frame, LOGI_HEADSET_FRAME_SIZE);
@@ -176,17 +207,21 @@ static int logi_headset_raw_event(struct hid_device *hdev,
 				  struct hid_report *report, u8 *data, int size)
 {
 	struct logi_headset *headset = hid_get_drvdata(hdev);
+	const struct logi_headset_model *model = headset->model;
 	unsigned long flags;
 	bool changed = false;
 
-	if (size <= LOGI_HEADSET_BATTERY_STATE ||
-	    data[0] != LOGI_HEADSET_REPORT_ID)
+	if (size <= LOGI_HEADSET_BATTERY_STATE + model->offset ||
+	    data[0] != model->request[0])
 		return 0;
 
+	/* From here on, the offsets are the same for every model. */
+	data += model->offset;
+
 	spin_lock_irqsave(&headset->lock, flags);
 	switch (data[1]) {
 	case LOGI_HEADSET_KIND_BATTERY:
-		if (data[LOGI_HEADSET_BATTERY_TAG] == LOGI_HEADSET_BATTERY_TAG_VALUE &&
+		if (data[LOGI_HEADSET_BATTERY_TAG] == model->battery_tag &&
 		    data[LOGI_HEADSET_BATTERY_LEVEL] <= 100) {
 			headset->capacity = data[LOGI_HEADSET_BATTERY_LEVEL];
 			headset->charging = data[LOGI_HEADSET_BATTERY_STATE] ==
@@ -238,6 +273,7 @@ static int logi_headset_probe(struct hid_device *hdev,
 		return -ENOMEM;
 
 	headset->hdev = hdev;
+	headset->model = (const struct logi_headset_model *)id->driver_data;
 	spin_lock_init(&headset->lock);
 	INIT_DELAYED_WORK(&headset->poll, logi_headset_poll);
 	hid_set_drvdata(hdev, headset);
@@ -300,7 +336,11 @@ static void logi_headset_remove(struct hid_device *hdev)
 
 static const struct hid_device_id logi_headset_devices[] = {
 	{ HID_USB_DEVICE(USB_VENDOR_ID_LOGITECH,
-			 USB_DEVICE_ID_LOGITECH_PRO_X_2_LIGHTSPEED) },
+			 USB_DEVICE_ID_LOGITECH_PRO_X_2_LIGHTSPEED),
+	  .driver_data = (kernel_ulong_t)&logi_headset_pro_x_2 },
+	{ HID_USB_DEVICE(USB_VENDOR_ID_LOGITECH,
+			 USB_DEVICE_ID_LOGITECH_PRO_X3_LIGHTSPEED),
+	  .driver_data = (kernel_ulong_t)&logi_headset_pro_x3 },
 	{ }
 };
 MODULE_DEVICE_TABLE(hid, logi_headset_devices);

---
base-commit: 2bab49aaaa1c97aa7bb5a8ba8cbf80d2019981f1
change-id: 20261223-pro-x3-fd716eb6a94e

Best regards,
--  
Michael Neys <michael@neys.be>

