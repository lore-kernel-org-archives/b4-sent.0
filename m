From: Veltos-Core <veltoscore@proton.me>
Date: Sat, 19 Dec 2026 23:15:46 +0800
Subject: [PATCH v5 1/3] HID: hyperx: prepare driver for additional HyperX
 audio devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-hid-hyperx-stinger-v5-1-efea142cfcd5@proton.me>
References: <20261219-hid-hyperx-stinger-v5-0-efea142cfcd5@proton.me>
In-Reply-To: <20261219-hid-hyperx-stinger-v5-0-efea142cfcd5@proton.me>
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Benjamin Blume <benjaminblume@posteo.de>
Cc: linux-input@vger.kernel.org, Veltos-Core <veltoscore@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797693346; l=3423;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=POrkF7SNiFZ7KnTEVhAac+cUqKVw3dO6kOBobzfETPQ=;
 b=n+QTwuaLXG6xmC5m51DP4zEf8KS1aMHWIQE8SYEuAYGSZut42Sk618YMkRgFOYU5THbVGlXpo
 yRJ0zoYQNZFAMsbA7arIWQvVhPuotDOSh0PB0Ozf7Q0DrVL1fvvdRgD
X-Developer-Key: i=veltoscore@proton.me; a=ed25519;
 pk=eVwJgZqZkdElt45bqpJ//w9AtRhTrkiLwaeIzeV08QM=
X-Endpoint-Received: by B4 Relay for veltoscore@proton.me/20261208 with auth_id=1796
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Factor out KEY_MICMUTE state-change emission into hyperx_emit_micmute()
and store the hid_device pointer and device type in struct hyperx_drvdata
via driver_data so additional HyperX audio devices can share the driver.

No functional change for the existing HyperX QuadCast 2 microphone.

Signed-off-by: Veltos-Core <veltoscore@proton.me>
---
 drivers/hid/hid-hyperx.c | 57 +++++++++++++++++++++++++++++-------------------
 1 file changed, 34 insertions(+), 23 deletions(-)

diff --git a/drivers/hid/hid-hyperx.c b/drivers/hid/hid-hyperx.c
index 8a79c3d2a..f16d542df 100644
--- a/drivers/hid/hid-hyperx.c
+++ b/drivers/hid/hid-hyperx.c
@@ -21,12 +21,40 @@
 #define HYPERX_QC2_EVENT_MUTE	0x06
 #define HYPERX_QC2_MUTE_LEN	3
 
+enum hyperx_device_type {
+	HYPERX_QUADCAST_2,
+};
+
 struct hyperx_drvdata {
+	struct hid_device *hdev;
+	enum hyperx_device_type type;
 	struct input_dev *input;
 	bool muted;
-	bool have_state;
+	bool have_mute_state;
 };
 
+static void hyperx_emit_micmute(struct hyperx_drvdata *drvdata, bool muted)
+{
+	if (!(drvdata->hdev->claimed & HID_CLAIMED_INPUT) || !drvdata->input)
+		return;
+
+	if (drvdata->have_mute_state && muted == drvdata->muted)
+		return;
+
+	drvdata->muted = muted;
+	drvdata->have_mute_state = true;
+
+	/*
+	 * The device reports the resulting absolute state, while KEY_MICMUTE is
+	 * a momentary key that userspace acts on as a toggle. Emit one
+	 * keypress per state change.
+	 */
+	input_report_key(drvdata->input, KEY_MICMUTE, 1);
+	input_sync(drvdata->input);
+	input_report_key(drvdata->input, KEY_MICMUTE, 0);
+	input_sync(drvdata->input);
+}
+
 static int hyperx_input_configured(struct hid_device *hdev,
 				   struct hid_input *hi)
 {
@@ -49,32 +77,12 @@ static int hyperx_raw_event(struct hid_device *hdev, struct hid_report *report,
 			    u8 *data, int size)
 {
 	struct hyperx_drvdata *drvdata = hid_get_drvdata(hdev);
-	bool muted;
-
-	if (!(hdev->claimed & HID_CLAIMED_INPUT) || !drvdata->input)
-		return 0;
 
 	if (size < HYPERX_QC2_MUTE_LEN || data[0] != HYPERX_QC2_REPORT_ID ||
 	    data[1] != HYPERX_QC2_EVENT_MUTE)
 		return 0;
 
-	muted = data[2];
-	if (drvdata->have_state && muted == drvdata->muted)
-		return 0;
-
-	drvdata->muted = muted;
-	drvdata->have_state = true;
-
-	/*
-	 * The device reports the resulting absolute state, while KEY_MICMUTE is
-	 * a momentary key that userspace acts on as a toggle.  Emit one
-	 * keypress per state change.
-	 */
-	input_report_key(drvdata->input, KEY_MICMUTE, 1);
-	input_sync(drvdata->input);
-	input_report_key(drvdata->input, KEY_MICMUTE, 0);
-	input_sync(drvdata->input);
-
+	hyperx_emit_micmute(drvdata, !!data[2]);
 	return 0;
 }
 
@@ -87,6 +95,8 @@ static int hyperx_probe(struct hid_device *hdev, const struct hid_device_id *id)
 	if (!drvdata)
 		return -ENOMEM;
 
+	drvdata->hdev = hdev;
+	drvdata->type = id->driver_data;
 	hid_set_drvdata(hdev, drvdata);
 
 	ret = hid_parse(hdev);
@@ -98,7 +108,8 @@ static int hyperx_probe(struct hid_device *hdev, const struct hid_device_id *id)
 
 static const struct hid_device_id hyperx_devices[] = {
 	{ HID_USB_DEVICE(USB_VENDOR_ID_HP,
-			 USB_PRODUCT_ID_HP_HYPERX_QUADCAST_2) },
+			 USB_PRODUCT_ID_HP_HYPERX_QUADCAST_2),
+	  .driver_data = HYPERX_QUADCAST_2 },
 	{ }
 };
 MODULE_DEVICE_TABLE(hid, hyperx_devices);

-- 
2.56.1

