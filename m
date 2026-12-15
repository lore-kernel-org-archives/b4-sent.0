From: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
Date: Tue, 15 Dec 2026 15:20:43 +0100
Subject: [PATCH v3] HID: asus: Add support for the Zenbook A14 keyboard
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-hid-asus-a14-v3-1-ed33a645a3c8@yahoo.com>
X-B4-Tracking: v=1; b=H4sIALpMIWsC/3XNwQ7CIBAE0F9p9uwalpbaevI/TA8IKHuwNKDEp
 uHfxd49vklmZoPkIrsE52aD6DInDnNFe2jAeD0/HLKtBilkT5I6vHXo2aJO74S6emgFjYNVloi
 gtpbo7vzZF69Ttef0CnHdD7L8pf+3skSBipSm/mSUHNVl1T6EowlPmEopXw94/TWuAAAA
X-Change-ID: 20261214-b4-hid-asus-a14-830198d5d111
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-input@vger.kernel.org, Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797344442; l=4511;
 i=serdeliuk@yahoo.com; s=20240326; h=from:subject:message-id;
 bh=0Ew2ZNisr+QC30HiTGZ8NjLmAK3O1tC3YrJm3fTpstk=;
 b=8o+aXkW3/PuYwx6dUuECIuMuzGJ20BTqvYjQ+gW4xwHnq+YuTCAgJ4nZrq4vj0bKqpsEH6KzF
 HYAS3vwSpmdCgvNU4l3CiWmfCdzJsgt1K/OAFFE0DLmEg04BhpxTQwN
X-Developer-Key: i=serdeliuk@yahoo.com; a=ed25519;
 pk=aWyveUE11qfDOOlRIFayXukrNn39BvZ9k9uq94dAsgY=
X-Endpoint-Received: by B4 Relay for serdeliuk@yahoo.com/20240326 with auth_id=147
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Zenbook A14 (UX3407QA) is a Snapdragon X1 laptop. Its keyboard is
an I2C HID device with the ID 0B05:0220 and sends the Fn keys with the
Asus vendor report 0x5a, like the Zenbook A16.

Add it in the same way as Konrad Dybcio did for the A16 in commit
206107536018 ("HID: asus: support the Zenbook A16 (UX3607OA) keyboard").
It needs the same filter for the camera key, every second press of it
would dim the screen without the filter.

Fn+F sends the code 0x9d which was not mapped yet, report it as
KEY_PERFORMANCE. Leave it unmapped for the Zenbook Duo, where the driver
changes the platform profile with this key.

Signed-off-by: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
---
This adds the keyboard of the Asus Zenbook A14 (UX3407QA) to hid-asus,
with the Fn keys.

In v1 this was a separate driver, hid-asus-ec. Jiri asked to have it as
part of hid-asus, so this patch does that. Sorry that it took so long.

The keyboard part follows the Zenbook A16 support from Konrad Dybcio.

Tested on my UX3407QA (Snapdragon X1) with GNOME.

Fn lock does not work yet, the EC does not switch the F keys on this
laptop. Fn+Esc is only reported as a key.

Note that the airplane mode LED patch for the ExpertBook P5440FA uses
the same ID 0B05:0220 for a different device:
https://lore.kernel.org/r/20261212051522.83096-1-abu378072@gmail.com
Both patches add an entry for this ID, so the second one to be applied
will need a small rebase.

Changes in v3:
- Drop the keyboard backlight patch. As Konrad suggested, the backlight
  is set through the EC on this laptop. I will send that separately
- Link to v2: https://lore.kernel.org/r/20261214-b4-hid-asus-a14-v2-0-515a167c5295@yahoo.com

Changes in v2:
- Move the support into hid-asus, no new driver and no new Kconfig
  option
- Report the new backlight level to userspace, v1 was sending fake key
  presses for this
- Enable the backlight again after a suspend
- Link to v1: https://lore.kernel.org/r/20251221-add-support-for-the-asus-hid-ec-v1-1-35d7d70fbbfc@yahoo.com
---
 drivers/hid/hid-asus.c | 9 +++++++++
 drivers/hid/hid-ids.h  | 1 +
 2 files changed, 10 insertions(+)

diff --git a/drivers/hid/hid-asus.c b/drivers/hid/hid-asus.c
index e41874df540038b3c3daed04c9c605c1be9dc74e..6ee0f75cd531d70fb95c5554537779f3ed860ce3 100644
--- a/drivers/hid/hid-asus.c
+++ b/drivers/hid/hid-asus.c
@@ -1385,6 +1385,12 @@ static int asus_input_mapping(struct hid_device *hdev,
 		case 0xba: asus_map_key_clear(KEY_PROG2);	break; /* Fn+C ASUS Splendid */
 		case 0x5c: asus_map_key_clear(KEY_PROG3);	break; /* Fn+Space Power4Gear */
 		case 0x99: asus_map_key_clear(KEY_PROG4);	break; /* Fn+F5 "fan" symbol */
+		case 0x9d: /* Fn+F "fan" symbol */
+			/* asus_event() handles it on the Zenbook Duo */
+			if (drvdata->quirks & QUIRK_ZENBOOK_DUO_KEYBOARD)
+				return -1;
+			asus_map_key_clear(KEY_PERFORMANCE);
+			break;
 		case 0xae: asus_map_key_clear(KEY_PROG4);	break; /* Fn+F5 "fan" symbol */
 		case 0x92: asus_map_key_clear(KEY_CALC);	break; /* Fn+Ret "Calc" symbol */
 		case 0xb2: asus_map_key_clear(KEY_PROG2);	break; /* Fn+Left previous aura */
@@ -1907,6 +1913,9 @@ static const struct hid_device_id asus_devices[] = {
 	{ HID_I2C_DEVICE(USB_VENDOR_ID_ASUSTEK,
 		USB_DEVICE_ID_ASUSTEK_I2C_ZENBOOK_KEYBOARD),
 	  I2C_KEYBOARD_QUIRKS | QUIRK_FILTER_CAMERA_COMPANION },
+	{ HID_I2C_DEVICE(USB_VENDOR_ID_ASUSTEK,
+		USB_DEVICE_ID_ASUSTEK_I2C_ZENBOOK_A14_KEYBOARD),
+	  I2C_KEYBOARD_QUIRKS | QUIRK_FILTER_CAMERA_COMPANION },
 	{ HID_I2C_DEVICE(USB_VENDOR_ID_ASUSTEK,
 		USB_DEVICE_ID_ASUSTEK_I2C_TOUCHPAD), I2C_TOUCHPAD_QUIRKS },
 	{ HID_USB_DEVICE(USB_VENDOR_ID_ASUSTEK,
diff --git a/drivers/hid/hid-ids.h b/drivers/hid/hid-ids.h
index 9134e3ef73e58df54c0b66a338ac1ca1d579bde5..cc508599a770e693ca0e5ab2eee3db107f4775c7 100644
--- a/drivers/hid/hid-ids.h
+++ b/drivers/hid/hid-ids.h
@@ -226,6 +226,7 @@
 #define USB_DEVICE_ID_ASUSTEK_T304_KEYBOARD	0x184a
 #define USB_DEVICE_ID_ASUSTEK_I2C_KEYBOARD	0x8585
 #define USB_DEVICE_ID_ASUSTEK_I2C_ZENBOOK_KEYBOARD	0x4b42
+#define USB_DEVICE_ID_ASUSTEK_I2C_ZENBOOK_A14_KEYBOARD	0x0220
 #define USB_DEVICE_ID_ASUSTEK_I2C_TOUCHPAD	0x0101
 #define USB_DEVICE_ID_ASUSTEK_ROG_KEYBOARD1 0x1854
 #define USB_DEVICE_ID_ASUSTEK_ROG_KEYBOARD2 0x1837

---
base-commit: 8904c4efc91bbc1d80f86a095b3daa17079440d9
change-id: 20261214-b4-hid-asus-a14-830198d5d111

Best regards,
-- 
Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>

