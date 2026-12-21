From: Artur Serhieiev <as211303@gmail.com>
Date: Mon, 21 Dec 2026 23:19:27 +0000
Subject: [PATCH] HID: input: Update stale Elan battery quirk comment
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-elan-battery-comment-v1-1-5e73e227cc53@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMUQqDMBCE4avIPnfBhFLEq0gf4masKxpLkhZFv
 HvT9vGDmf+ghKhI1FYHRbw16RoKzKUiGV14gNUXk63tzVhreNCNMbvAvcsZcWdZlwUhs1y9NIO
 rPeCp3J8RZftLd/e/06ufIPnbo/P8ALEeS918AAAA
X-Change-ID: 20261221-fix-elan-battery-comment-c4dc8fa0deed
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, Hans de Goede <hansg@kernel.org>, 
 Artur Serhieiev <as211303@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797895166; l=1707;
 i=as211303@gmail.com; s=20261221; h=from:subject:message-id;
 bh=i4skLetFCzwmaF7IxEfenZXcgJNqNMFMg1NcxQlt7dg=;
 b=swHsQkeEznrjo0LBeenhpoJKzKLiSrDYWI62SH7AdV202RtX1hZBAgwS3Pg3NrZ5MNuNpgatL
 BkVgYPblF1RAYLygBlag8tiZ8DiCp9X3l4lnmWNvVN1TRlY6trcfi1a
X-Developer-Key: i=as211303@gmail.com; a=ed25519;
 pk=oseO+TYUSXnekPutnatxoBBHJQJtL3v6MiPDrEoNTVc=
X-Endpoint-Received: by B4 Relay for as211303@gmail.com/20261221 with auth_id=1955
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 227312b4a65c ("HID: input: Add HID_BATTERY_QUIRK_DYNAMIC for
Elan touchscreens") switched the generic Elan I2C and USB entries in
hid_battery_quirks[] from HID_BATTERY_QUIRK_IGNORE to
HID_BATTERY_QUIRK_DYNAMIC, but left the comment directly above them
saying they set HID_BATTERY_QUIRK_IGNORE.

Update the comment to state that Elan touchscreens use
HID_BATTERY_QUIRK_DYNAMIC and only mark the stylus battery present
once a valid battery report or charge status is received.

Signed-off-by: Artur Serhieiev <as211303@gmail.com>
---
 drivers/hid/hid-input.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/drivers/hid/hid-input.c b/drivers/hid/hid-input.c
index 20d4cd8a6..9e34760e2 100644
--- a/drivers/hid/hid-input.c
+++ b/drivers/hid/hid-input.c
@@ -403,8 +403,9 @@ static const struct hid_device_id hid_battery_quirks[] = {
 	{ HID_I2C_DEVICE(USB_VENDOR_ID_ELAN, I2C_DEVICE_ID_SURFACE_PRO_12IN),
 	  HID_BATTERY_QUIRK_IGNORE },
 	/*
-	 * Elan HID touchscreens seem to all report a non present battery,
-	 * set HID_BATTERY_QUIRK_IGNORE for all Elan I2C and USB HID devices.
+	 * Elan HID touchscreens expose a stylus battery even when no stylus
+	 * is in range; use HID_BATTERY_QUIRK_DYNAMIC so it is only reported
+	 * as present once a valid battery report or charge status is received.
 	 */
 	{ HID_I2C_DEVICE(USB_VENDOR_ID_ELAN, HID_ANY_ID), HID_BATTERY_QUIRK_DYNAMIC },
 	{ HID_USB_DEVICE(USB_VENDOR_ID_ELAN, HID_ANY_ID), HID_BATTERY_QUIRK_DYNAMIC },

---
base-commit: 05d8c8475bbbe25471dce23ae7198321c11dc6fc
change-id: 20261221-fix-elan-battery-comment-c4dc8fa0deed

Best regards,
--  
Artur Serhieiev <as211303@gmail.com>

