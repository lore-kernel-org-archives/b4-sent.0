From: Nomophobia <contact@nomoworx.com>
Date: Tue, 29 Dec 2026 15:12:38 +0200
Subject: [PATCH] HID: logitech-hidpp: add Logitech G515 LIGHTSPEED TKL over
 USB
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-logitech-g515-v1-1-cc6206adef2d@nomoworx.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqAIBBA0avErBNUMqqrRAvT0SaiQiuC6O5ZL
 d/i/wsiBsIITXZBwIMiLXOCyDMwg549MrLJILkshZQ1mxZPG5qBeSUUM5VDzguuhLaQmjWgo/P
 7td3vuPcjmu2dwH0/qk3R1XEAAAA=
X-Change-ID: 20261229-logitech-g515-c8fe004051ad
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: =?utf-8?q?Filipe_La=C3=ADns?= <lains@riseup.net>, 
 Bastien Nocera <hadess@hadess.net>, linux-input@vger.kernel.org, 
 Nomophobia <contact@nomoworx.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549958; l=1444;
 i=contact@nomoworx.com; s=20261226; h=from:subject:message-id;
 bh=VAAnYJ9iwW3Rd+EuY+JxHxkZeTx5tPkKG1TE2OEFTIk=;
 b=5QutGtRgwKDU3Ky5w9TSaHKygZ54xThhVfedAPt4RniZApKh7WopfbMmML9yCuQsn37t5tOv5
 hp3p7ZfCpPrDx0bDeBoIaHWqJTDHEBpf5d1XMk/2BuiCD6QPu+mpJIF
X-Developer-Key: i=contact@nomoworx.com; a=ed25519;
 pk=hQvTQc7WNSrJe3vY0txgvhr+orcqicepfVlWPN4L5S4=
X-Endpoint-Received: by B4 Relay for contact@nomoworx.com/20261226 with auth_id=1999
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the USB product ID (046d:c355) for the Logitech G515 LIGHTSPEED TKL
keyboard so hid-logitech-hidpp binds to its HID++ 4.2 interface when
connected over USB.

Tested on physical hardware via new_id and USB replug: all three USB
interfaces bind cleanly (keyboard input, consumer keys, and HID++ 4.2
battery reporting with serial, capacity, and charging status via UPower
and KDE Plasma).

Signed-off-by: Nomophobia <contact@nomoworx.com>
---
 drivers/hid/hid-logitech-hidpp.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/hid/hid-logitech-hidpp.c b/drivers/hid/hid-logitech-hidpp.c
index 573ba7055..b32f1c45f 100644
--- a/drivers/hid/hid-logitech-hidpp.c
+++ b/drivers/hid/hid-logitech-hidpp.c
@@ -4955,6 +4955,8 @@ static const struct hid_device_id hidpp_devices[] = {
 	  HID_USB_DEVICE(USB_VENDOR_ID_LOGITECH, 0xC091) },
 	{ /* Logitech G915 TKL Keyboard over USB */
 	  HID_USB_DEVICE(USB_VENDOR_ID_LOGITECH, 0xC343) },
+	{ /* Logitech G515 LIGHTSPEED TKL Keyboard over USB */
+	  HID_USB_DEVICE(USB_VENDOR_ID_LOGITECH, 0xC355) },
 	{ /* Logitech G920 Wheel over USB */
 	  HID_USB_DEVICE(USB_VENDOR_ID_LOGITECH, USB_DEVICE_ID_LOGITECH_G920_WHEEL),
 		.driver_data = HIDPP_QUIRK_CLASS_G920 | HIDPP_QUIRK_FORCE_OUTPUT_REPORTS},

---
base-commit: 2bab49aaaa1c97aa7bb5a8ba8cbf80d2019981f1
change-id: 20261229-logitech-g515-c8fe004051ad

Best regards,
--  
Nomophobia <contact@nomoworx.com>

