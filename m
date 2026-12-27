From: Jesse Guo <jesseguocn@qq.com>
Date: Sun, 27 Dec 2026 23:57:43 +0800
Subject: [PATCH 2/3] Input: xpad - factor out the xpad_send_command()
 helper
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-xpad-kp20-v1-2-25261902da5a@outlook.com>
References: <20261227-xpad-kp20-v1-0-25261902da5a@outlook.com>
In-Reply-To: <20261227-xpad-kp20-v1-0-25261902da5a@outlook.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Jesse Guo <JesseGuoTech@outlook.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3320; i=jesseguocn@qq.com;
 h=from:subject:message-id; bh=SYC8nr9UjspdwlZyfgjD9GVl6JeIfGPIRN7/nGdzY+A=;
 b=owEBbQKS/ZANAwAKAdI5FmzbxivyAcsmYgBrMTV4+EqLOCa+a6GD7AGHVz9zyzYztplpq7HR6
 9wVj+N/kAaJAjMEAAEKAB0WIQQC4Tk8UXS6Y0KWYg3SORZs28Yr8gUCazE1eAAKCRDSORZs28Yr
 8iXoEACKN0HLDhea90urmvwjSmTiX78IfQVY/8bIJulMvwf89mSknNs5gMR6GbbM5uOGAU4RUdH
 aU5U3wo8aJv6Oa7/R5BAEGrWTBX3Oy07pR85B0hq9tlL1vyq7mf5YTQ5z2SRdGrkhB9o2I/RKOA
 EKvdh8qBZHVAAqpr8Grf/rNj1YToWt13U5JGVDLIJsxPArAHfdcM9ZrUlFQ+aSvingKmVIEduNB
 MKOvYWEB2SErj3z+KlN8GmOO93cfOciQsGFl6ciWmAUIejFuv8XkKI5jjNFX29TqMqS3f+shpJt
 NFmyBHEOUuXCYZlri6IrPMuO+0GBIeJEB9i632XzBVyomo2NwVGm5g0G33I7jYvKGVOddloDbKo
 Z+BTIrruSNH8y7FTcjnJAnC7rM+raSZtxhw40wa04tsG/eVRCJMopct/9KxG8kdSv6MxFehGaO8
 HrF4m+MYtgkdtXoJ6zgvlbWOS/kxNXDdw18E8djIU2WEk79aFNxUtmkMd4yZw7vm1BUKWLWRKx6
 8NSFVt4EOSoFXwVUi6ouMIDfn2nYLmSyc6UQeWIRm5rA4q9O2rYj3Rd7PD54wGif4ovdtJTO+uH
 3bv9j5v7pHrLcvIf4hsUgYUAB1bAgqQUnxewQZ8+hW9b5RWbDCwZ8qdtR85IYXjPIJZIEbhhqDC
 Ziju+JiT5HMNfWg==
X-Developer-Key: i=jesseguocn@qq.com; a=openpgp;
 fpr=99FD0EC891CAE80A011478EB24068CA03442C4B1
X-Endpoint-Received: by B4 Relay for jesseguocn@qq.com/default with auth_id=2015
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Jesse Guo <JesseGuoTech@outlook.com>

xpad_inquiry_pad_presence() and xpad360w_poweroff_controller() both
populate the command slot byte-by-byte under xpad->odata_lock and
reset last_out_packet to prioritize the command.

Factor this common logic into xpad_send_command() so device-specific
initialization quirks can also queue packets through XPAD_OUT_CMD_IDX.

Define the command packets as static const arrays with implicit
zero initialization of the trailing bytes. All accesses to the
shared output packet remain protected by the same lock.

No functional change intended.

Signed-off-by: Jesse Guo <JesseGuoTech@outlook.com>
---
 drivers/input/joystick/xpad.c | 56 ++++++++++++++-----------------------------
 1 file changed, 18 insertions(+), 38 deletions(-)

diff --git a/drivers/input/joystick/xpad.c b/drivers/input/joystick/xpad.c
index 2281f4ef0ad3..753b4fba7e2f 100644
--- a/drivers/input/joystick/xpad.c
+++ b/drivers/input/joystick/xpad.c
@@ -1466,33 +1466,33 @@ static void xpad_deinit_output(struct usb_xpad *xpad)
 	}
 }
 
-static int xpad_inquiry_pad_presence(struct usb_xpad *xpad)
+static int xpad_send_command(struct usb_xpad *xpad, const u8 *data, size_t len)
 {
 	struct xpad_output_packet *packet =
-			&xpad->out_packets[XPAD_OUT_CMD_IDX];
+		&xpad->out_packets[XPAD_OUT_CMD_IDX];
+
+	if (!len || len > sizeof(packet->data))
+		return -EINVAL;
 
 	guard(spinlock_irqsave)(&xpad->odata_lock);
 
-	packet->data[0] = 0x08;
-	packet->data[1] = 0x00;
-	packet->data[2] = 0x0F;
-	packet->data[3] = 0xC0;
-	packet->data[4] = 0x00;
-	packet->data[5] = 0x00;
-	packet->data[6] = 0x00;
-	packet->data[7] = 0x00;
-	packet->data[8] = 0x00;
-	packet->data[9] = 0x00;
-	packet->data[10] = 0x00;
-	packet->data[11] = 0x00;
-	packet->len = 12;
+	memcpy(packet->data, data, len);
+	packet->len = len;
 	packet->pending = true;
 
-	/* Reset the sequence so we send out presence first */
+	/* Reset the sequence so we send the command first */
 	xpad->last_out_packet = -1;
+
 	return xpad_try_sending_next_out_packet(xpad);
 }
 
+static int xpad_inquiry_pad_presence(struct usb_xpad *xpad)
+{
+	static const u8 inquiry[12] = { 0x08, 0x00, 0x0f, 0xc0 };
+
+	return xpad_send_command(xpad, inquiry, sizeof(inquiry));
+}
+
 static int xpad_start_xbox_one(struct usb_xpad *xpad)
 {
 	int error;
@@ -1837,29 +1837,9 @@ static void xpad_stop_input(struct usb_xpad *xpad)
 
 static void xpad360w_poweroff_controller(struct usb_xpad *xpad)
 {
-	struct xpad_output_packet *packet =
-			&xpad->out_packets[XPAD_OUT_CMD_IDX];
-
-	guard(spinlock_irqsave)(&xpad->odata_lock);
+	static const u8 poweroff[12] = { 0x00, 0x00, 0x08, 0xc0 };
 
-	packet->data[0] = 0x00;
-	packet->data[1] = 0x00;
-	packet->data[2] = 0x08;
-	packet->data[3] = 0xC0;
-	packet->data[4] = 0x00;
-	packet->data[5] = 0x00;
-	packet->data[6] = 0x00;
-	packet->data[7] = 0x00;
-	packet->data[8] = 0x00;
-	packet->data[9] = 0x00;
-	packet->data[10] = 0x00;
-	packet->data[11] = 0x00;
-	packet->len = 12;
-	packet->pending = true;
-
-	/* Reset the sequence so we send out poweroff now */
-	xpad->last_out_packet = -1;
-	xpad_try_sending_next_out_packet(xpad);
+	xpad_send_command(xpad, poweroff, sizeof(poweroff));
 }
 
 static int xpad360w_start_input(struct usb_xpad *xpad)

-- 
2.98.0

