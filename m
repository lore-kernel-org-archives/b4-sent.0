From: Nomophobia <contact@nomoworx.com>
Date: Tue, 29 Dec 2026 14:59:53 +0200
Subject: [PATCH v2 1/2] HID: logitech-headset: add the G325 LIGHTSPEED
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-logitech-g325-v2-1-789a06b9137f@nomoworx.com>
References: <20261229-logitech-g325-v2-0-789a06b9137f@nomoworx.com>
In-Reply-To: <20261229-logitech-g325-v2-0-789a06b9137f@nomoworx.com>
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: =?utf-8?q?Filipe_La=C3=ADns?= <lains@riseup.net>, 
 =?utf-8?q?M=C3=A9ven_Car?= <meven@kde.org>, Michael Neys <michael@neys.be>, 
 linux-input@vger.kernel.org, Nomophobia <contact@nomoworx.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549192; l=3773;
 i=contact@nomoworx.com; s=20261226; h=from:subject:message-id;
 bh=LSiGeAmUG4xgc5bD1mIVkMX+RqfrfSHAjgQKRR6uKg0=;
 b=jFdG6peDRBngupRUiTNcsknCxypiqj2eYu23TjvIExXM+hGXRGhlURvxopWyRNKndGAH1XtlI
 Fu3srCLYKomDZZz1SP/n4XE/y1tWbmCet8uy77JyqFh9Gqzr6z115ME
X-Developer-Key: i=contact@nomoworx.com; a=ed25519;
 pk=hQvTQc7WNSrJe3vY0txgvhr+orcqicepfVlWPN4L5S4=
X-Endpoint-Received: by B4 Relay for contact@nomoworx.com/20261226 with auth_id=1999
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add battery reporting support for the Logitech G325 LIGHTSPEED wireless
headset receiver (046d:0b21).

The G325 uses the same report 0x50 protocol at headset address 0x23 as
the PRO X3 LIGHTSPEED, with the battery feature at index 7. Captured
frames on physical hardware:

  request:     50 23 08 00 03 1a 00 03 00 07 0a
  discharging: 50 23 0b 00 03 10 00 06 00 07 0a 36 32 00
  charging:    50 23 0b 00 03 10 00 06 00 07 0a 36 32 02
  full:        50 23 0b 00 03 10 00 06 00 07 0a 64 64 03
  power off:   50 23 05 00 03 00 00 00
  power on:    50 23 05 00 03 00 00 01

Byte 11 (0x36 = 54%) reports the fine-grained 1% battery level and sits
at the same offset as on PRO X 2 and PRO X3, while byte 12 (0x32 = 50%)
is a stepped value.

Tested on physical Logitech G325 LIGHTSPEED hardware (046d:0b21) with
UPower and KDE Plasma.

Assisted-by: Antigravity:Gemini
Signed-off-by: Nomophobia <contact@nomoworx.com>
---
 drivers/hid/Kconfig                |  1 +
 drivers/hid/hid-ids.h              |  1 +
 drivers/hid/hid-logitech-headset.c | 15 +++++++++++++++
 3 files changed, 17 insertions(+)

diff --git a/drivers/hid/Kconfig b/drivers/hid/Kconfig
index eb69f2546..31855c825 100644
--- a/drivers/hid/Kconfig
+++ b/drivers/hid/Kconfig
@@ -701,6 +701,7 @@ config HID_LOGITECH_HEADSET
 	option.
 
 	Supported devices:
+	- G325 LIGHTSPEED
 	- PRO X 2 LIGHTSPEED
 	- PRO X3 LIGHTSPEED
 
diff --git a/drivers/hid/hid-ids.h b/drivers/hid/hid-ids.h
index f629cb585..9929ebbbb 100644
--- a/drivers/hid/hid-ids.h
+++ b/drivers/hid/hid-ids.h
@@ -955,6 +955,7 @@
 #define USB_DEVICE_ID_LOGITECH_Z_10_SPK	0x0a07
 #define USB_DEVICE_ID_LOGITECH_AUDIOHUB 0x0a0e
 #define USB_DEVICE_ID_LOGITECH_PRO_X_2_LIGHTSPEED	0x0af7
+#define USB_DEVICE_ID_LOGITECH_G325_LIGHTSPEED		0x0b21
 #define USB_DEVICE_ID_LOGITECH_PRO_X3_LIGHTSPEED	0x0b45
 #define USB_DEVICE_ID_LOGITECH_T651	0xb00c
 #define USB_DEVICE_ID_LOGITECH_DINOVO_EDGE_KBD	0xb309
diff --git a/drivers/hid/hid-logitech-headset.c b/drivers/hid/hid-logitech-headset.c
index 6cc1cc820..6a52108b2 100644
--- a/drivers/hid/hid-logitech-headset.c
+++ b/drivers/hid/hid-logitech-headset.c
@@ -67,6 +67,11 @@ static const u8 logi_headset_pro_x3_request[] = {
 	0x50, 0x23, 0x08, 0x00, 0x03, 0x1a, 0x00, 0x03, 0x00, 0x05, 0x0a
 };
 
+/* Report 0x50, headset at address 0x23, battery feature at index 7. */
+static const u8 logi_headset_g325_request[] = {
+	0x50, 0x23, 0x08, 0x00, 0x03, 0x1a, 0x00, 0x03, 0x00, 0x07, 0x0a
+};
+
 /*
  * driver_data is an index into this table, not a pointer, because new_id in
  * sysfs can bind a device with any driver_data value. It starts at 1, so a
@@ -75,6 +80,7 @@ static const u8 logi_headset_pro_x3_request[] = {
 enum logi_headset_model_id {
 	LOGI_HEADSET_PRO_X_2 = 1,
 	LOGI_HEADSET_PRO_X3,
+	LOGI_HEADSET_G325,
 };
 
 static const struct logi_headset_model logi_headset_models[] = {
@@ -90,6 +96,12 @@ static const struct logi_headset_model logi_headset_models[] = {
 		.offset = 1,
 		.battery_tag = 0x05,
 	},
+	[LOGI_HEADSET_G325] = {
+		.request = logi_headset_g325_request,
+		.request_len = sizeof(logi_headset_g325_request),
+		.offset = 1,
+		.battery_tag = 0x07,
+	},
 };
 
 struct logi_headset {
@@ -353,6 +365,9 @@ static const struct hid_device_id logi_headset_devices[] = {
 	{ HID_USB_DEVICE(USB_VENDOR_ID_LOGITECH,
 			 USB_DEVICE_ID_LOGITECH_PRO_X_2_LIGHTSPEED),
 	  .driver_data = LOGI_HEADSET_PRO_X_2 },
+	{ HID_USB_DEVICE(USB_VENDOR_ID_LOGITECH,
+			 USB_DEVICE_ID_LOGITECH_G325_LIGHTSPEED),
+	  .driver_data = LOGI_HEADSET_G325 },
 	{ HID_USB_DEVICE(USB_VENDOR_ID_LOGITECH,
 			 USB_DEVICE_ID_LOGITECH_PRO_X3_LIGHTSPEED),
 	  .driver_data = LOGI_HEADSET_PRO_X3 },

-- 
2.98.0

