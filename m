From: Jesse Guo <jesseguocn@qq.com>
Date: Sun, 27 Dec 2026 23:57:42 +0800
Subject: [PATCH 1/3] Input: xpad - replace the bool quirk flag with a
 bitmask in struct usb_xpad
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-xpad-kp20-v1-1-25261902da5a@outlook.com>
References: <20261227-xpad-kp20-v1-0-25261902da5a@outlook.com>
In-Reply-To: <20261227-xpad-kp20-v1-0-25261902da5a@outlook.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Jesse Guo <JesseGuoTech@outlook.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2362; i=jesseguocn@qq.com;
 h=from:subject:message-id; bh=2PsDDRrchZHOeH07Bl9UcFwqfVX6dzvIsAC89rB59yg=;
 b=owEBbQKS/ZANAwAKAdI5FmzbxivyAcsmYgBrMTV4uj4X91/yLH3cmqdU6MTh25lFLbgW8LFvt
 8b9rPqoeUuJAjMEAAEKAB0WIQQC4Tk8UXS6Y0KWYg3SORZs28Yr8gUCazE1eAAKCRDSORZs28Yr
 8tNoD/9c2j7z45dbiyoL5T73rJ+L5SEC28iLJzAQmePMBXls5nEYDQVNnTyCTaUcKOY6bv+pjd9
 RK74aSl9/HPtOUsyNqx8HGJJz6Qyo2wPEw/EYtEysT9OA7LD4FRxyCS9Y3VyJA3TOgfPoEieHpj
 BZJA3zfRUxqYS25/oSlgTzyappNjESLPyM4GK/uWUsmGASpSa0KlsSy2eud4csp1Dk2TdDa5RSx
 HBv46ehMzSrNjHKWLHjPVdPBH8HCejPQuISDhZcrLYp+NM2NdxGI7cZeLzJRCu9YJ4ya38kp6jO
 GlavR0oxGbYXlDJXFg3jvUZWnSbkBns52T2jxDgZxXKkMyTRcVeELcS9DkgcdAB7en5KaVDtkDN
 aQMHLYndb6VoQy4Hx2+Iqx9GAqksb6z7YncbcwT9euMvEIqfx6Hk12SSeleiULFigu5nsLjdd2m
 hMuvdbs0dj4j9L/3y8aEXk87ePT6SMD4GsreQJ0sLIusS16aIhwTFF8pKU9YhgRIW8+CRJ+AAR0
 +sM2rRXZcN8wL79zIdkS9Ldn7k1Pd58XivOigizzbklq1mLt6WShtd5XM3jC8jOf3ScRp+nFU5w
 2Nk7OaJDissW/eWGc8JQbQnHwV2zRXUAyPLZTk2bHI7aWQqXfA6FgJ+sxpCM7QHljr6mdSTpDGK
 EaHWLBfRlvtVQ5w==
X-Developer-Key: i=jesseguocn@qq.com; a=openpgp;
 fpr=99FD0EC891CAE80A011478EB24068CA03442C4B1
X-Endpoint-Received: by B4 Relay for jesseguocn@qq.com/default with auth_id=2015
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Jesse Guo <JesseGuoTech@outlook.com>

xpad_probe() currently copies FLAG_DELAY_INIT from xpad_device[]
into a dedicated boolean in struct usb_xpad. Adding more
device-specific quirk flags would require additional booleans.

Store the flags bitmask directly in struct usb_xpad and test
FLAG_DELAY_INIT against xpad->flags where needed. Keep
delayed_init_done as a boolean since it tracks runtime state.

No functional change intended.

Signed-off-by: Jesse Guo <JesseGuoTech@outlook.com>
---
 drivers/input/joystick/xpad.c | 9 ++++-----
 1 file changed, 4 insertions(+), 5 deletions(-)

diff --git a/drivers/input/joystick/xpad.c b/drivers/input/joystick/xpad.c
index 4c17486d07dc..2281f4ef0ad3 100644
--- a/drivers/input/joystick/xpad.c
+++ b/drivers/input/joystick/xpad.c
@@ -796,7 +796,7 @@ struct usb_xpad {
 	const char *name;		/* name of the device */
 	struct work_struct work;	/* init/remove device from callback */
 	time64_t mode_btn_down_ts;
-	bool delay_init;		/* init packets should be delayed */
+	u8 flags;			/* bitmap flags for device-specific quirks */
 	bool delayed_init_done;
 };
 
@@ -1090,7 +1090,7 @@ static void xpadone_process_packet(struct usb_xpad *xpad, u16 cmd, unsigned char
 	} else if (data[0] == GIP_CMD_ANNOUNCE) {
 		int error;
 
-		if (xpad->delay_init && !xpad->delayed_init_done) {
+		if ((xpad->flags & FLAG_DELAY_INIT) && !xpad->delayed_init_done) {
 			xpad->delayed_init_done = true;
 			error = xpad_start_input(xpad);
 			if (error)
@@ -1281,7 +1281,7 @@ static bool xpad_prepare_next_init_packet(struct usb_xpad *xpad)
 	 * controller connects. In these cases, we need to wait until we get
 	 * an announce packet from them to send the init packet sequence.
 	 */
-	if (xpad->delay_init && !xpad->delayed_init_done)
+	if ((xpad->flags & FLAG_DELAY_INIT) && !xpad->delayed_init_done)
 		return false;
 
 	/* Perform initialization sequence for Xbox One pads that require it */
@@ -2101,8 +2101,7 @@ static int xpad_probe(struct usb_interface *intf, const struct usb_device_id *id
 	xpad->mapping = xpad_device[i].mapping;
 	xpad->xtype = xpad_device[i].xtype;
 	xpad->name = xpad_device[i].name;
-	if (xpad_device[i].flags & FLAG_DELAY_INIT)
-		xpad->delay_init = true;
+	xpad->flags = xpad_device[i].flags;
 
 	xpad->packet_type = PKT_XB;
 	INIT_WORK(&xpad->work, xpad_presence_work);

-- 
2.98.0

