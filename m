From: =?utf-8?q?Cl=C3=A9ment_Smagghe?= <cle.smagghe@gmail.com>
Date: Fri, 25 Dec 2026 14:18:01 +0100
Subject: [PATCH] HID: nintendo: read user stick calibration the way the
 console does
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261225-nintendo-stick-cal-v1-1-e16588fb1b48@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCMBBFf6XM2oE2xWL9FXGRx8SOykQyUQql/
 26iy3O552yglJkUzt0GmT6snKTCcOjAL1ZuhBwqg+nNNBhzRGEpJCGhFvYP9PaJcz+G6WTHmWK
 AKr4yRV5/0cv1z/p2d/KlldrDWSV02Ypf2hRTRqG1wL5/ARswOqiRAAAA
X-Change-ID: 20261225-nintendo-stick-cal-903d68a39efd
To: "Daniel J. Ogorchock" <djogorchock@gmail.com>, 
 Vicki Pfau <vi@endrift.com>
Cc: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Cl=C3=A9ment_Smagghe?= <cle.smagghe@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798204695; l=7081;
 i=cle.smagghe@gmail.com; s=kernel; h=from:subject:message-id;
 bh=9xOvCragRg7wmUAbiZQGTSHhLxFapI/dUbTRpLTm1KE=;
 b=54if0iUWPaPv/1E6ebE+Wfe8u67SXPXXGydN9shPuZPd9anTdyVydh6eoTMTvwOtf0r0vQXRx
 XUFKJqGMGH0Dzy8Yhg4rBqPvpy8SKvdQ/ARteaxSB40+FYySmlIc81L
X-Developer-Key: i=cle.smagghe@gmail.com; a=ed25519;
 pk=+6DB+ouu2gM8f1rGlbaTQP3+zsesl8Uzwid2BzvAmq4=
X-Endpoint-Received: by B4 Relay for cle.smagghe@gmail.com/kernel with auth_id=1995
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some third-party controllers pose as a Nintendo Switch Pro Controller
(057e:2009), but have no real SPI flash: they only emulate it for the
reads that the console does.

The driver reads the user calibration of a stick in two steps, the 2 byte
magic and then the 9 bytes of data that follow it. A ShanWan pad
(0079:181c when not in Switch mode) handles these reads as follows:

  0x8010, 2 bytes (left magic):  no answer
  0x801b, 2 bytes (right magic): magic is present
  0x801d, 9 bytes (right data):  unrelated data

  nintendo 0003:057E:2009.0002: failed reading SPI flash; ret=-110
  nintendo 0003:057E:2009.0002: using factory cal for left stick
  nintendo 0003:057E:2009.0002: using user cal for right stick

So the probe waits 2 seconds for the left stick, and the right stick gets
a center of 15/1555 instead of 2048/2048. That passes the plausibility
check, but the right stick reports 32767/-11620 at rest and can't go
fully left or down: X stops at -3276 and Y at 13095.

The console reads the user calibration of both sticks at once, 24 bytes
from 0x8010 [1]. This pad answers that with a valid calibration for each
stick, so do the same. Controllers with a real flash return the same data
as before, in 1 to 3 requests instead of 4.

Tested on 7.3.10 with the ShanWan pad over USB: both sticks have their
full range, and the probe no longer times out. I don't have a genuine
controller. With one emulated through uhid, for each combination of user
and factory calibration, the stick positions are the same with and
without this patch.

Claude Code was used to find the cause, and to write this patch and the
emulated controller.

Link: https://github.com/Brikwerk/nxbt/blob/master/docs/Example%20Pairing%20Session.md [1]
Fixes: 83d640c4f8f8 ("HID: nintendo: add support for reading user calibration")
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Clément Smagghe <cle.smagghe@gmail.com>
---
HID: nintendo: read user stick calibration the way the console does
---
 drivers/hid/hid-nintendo.c | 73 +++++++++++++++++++++++++++++++---------------
 1 file changed, 50 insertions(+), 23 deletions(-)

diff --git a/drivers/hid/hid-nintendo.c b/drivers/hid/hid-nintendo.c
index 532ea1e19..9b83ddf44 100644
--- a/drivers/hid/hid-nintendo.c
+++ b/drivers/hid/hid-nintendo.c
@@ -126,6 +126,10 @@
 #define JC_CAL_USR_RIGHT_DATA_ADDR	 0x801D
 #define JC_CAL_STICK_DATA_SIZE \
 	(JC_CAL_USR_LEFT_DATA_END - JC_CAL_USR_LEFT_DATA_ADDR + 1)
+/* The console reads the user calibration of both sticks at once, with this size */
+#define JC_CAL_USR_STICKS_SIZE		 24
+#define JC_CAL_USR_RIGHT_OFFSET \
+	(JC_CAL_USR_RIGHT_MAGIC_ADDR - JC_CAL_USR_LEFT_MAGIC_ADDR)
 
 /* SPI storage addresses of factory calibration data */
 #define JC_CAL_FCT_DATA_LEFT_ADDR	 0x603d
@@ -1101,7 +1105,9 @@ static int joycon_check_for_cal_magic(struct joycon_ctlr *ctlr, u32 flash_addr)
 	return reply[0] != JC_CAL_USR_MAGIC_0 || reply[1] != JC_CAL_USR_MAGIC_1;
 }
 
-static int joycon_read_stick_calibration(struct joycon_ctlr *ctlr, u16 cal_addr,
+/* raw_cal is the user calibration, or NULL to read the factory calibration */
+static int joycon_read_stick_calibration(struct joycon_ctlr *ctlr, u8 *raw_cal,
+					 u16 fct_addr,
 					 struct joycon_stick_cal *cal_x,
 					 struct joycon_stick_cal *cal_y,
 					 bool left_stick)
@@ -1110,13 +1116,15 @@ static int joycon_read_stick_calibration(struct joycon_ctlr *ctlr, u16 cal_addr,
 	s32 x_min_below;
 	s32 y_max_above;
 	s32 y_min_below;
-	u8 *raw_cal;
-	int ret;
+	int ret = 0;
 
-	ret = joycon_request_spi_flash_read(ctlr, cal_addr,
-					    JC_CAL_STICK_DATA_SIZE, &raw_cal);
-	if (ret)
-		return ret;
+	if (!raw_cal) {
+		ret = joycon_request_spi_flash_read(ctlr, fct_addr,
+						    JC_CAL_STICK_DATA_SIZE,
+						    &raw_cal);
+		if (ret)
+			return ret;
+	}
 
 	/* stick calibration parsing: note the order differs based on stick */
 	if (left_stick) {
@@ -1177,30 +1185,48 @@ static void joycon_use_default_calibration(struct hid_device *hdev,
 	cal_x->min = cal_y->min = DFLT_STICK_CAL_MIN;
 }
 
+/* Returns the calibration that follows the magic, or NULL if there is no magic */
+static u8 *joycon_find_user_calibration(u8 *data)
+{
+	if (data[0] != JC_CAL_USR_MAGIC_0 || data[1] != JC_CAL_USR_MAGIC_1)
+		return NULL;
+
+	return data + JC_CAL_USR_MAGIC_SIZE;
+}
+
 static int joycon_request_calibration(struct joycon_ctlr *ctlr)
 {
-	u16 left_stick_addr = JC_CAL_FCT_DATA_LEFT_ADDR;
-	u16 right_stick_addr = JC_CAL_FCT_DATA_RIGHT_ADDR;
+	u8 usr_cal[JC_CAL_USR_STICKS_SIZE];
+	u8 *left_usr_cal = NULL;
+	u8 *right_usr_cal = NULL;
+	u8 *reply;
 	int ret;
 
 	hid_dbg(ctlr->hdev, "requesting cal data\n");
 
-	/* check if user stick calibrations are present */
-	if (!joycon_check_for_cal_magic(ctlr, JC_CAL_USR_LEFT_MAGIC_ADDR)) {
-		left_stick_addr = JC_CAL_USR_LEFT_DATA_ADDR;
-		hid_info(ctlr->hdev, "using user cal for left stick\n");
-	} else {
-		hid_info(ctlr->hdev, "using factory cal for left stick\n");
-	}
-	if (!joycon_check_for_cal_magic(ctlr, JC_CAL_USR_RIGHT_MAGIC_ADDR)) {
-		right_stick_addr = JC_CAL_USR_RIGHT_DATA_ADDR;
-		hid_info(ctlr->hdev, "using user cal for right stick\n");
-	} else {
-		hid_info(ctlr->hdev, "using factory cal for right stick\n");
+	/*
+	 * Check if user stick calibrations are present. Read them the way the
+	 * console does, both at once: some third-party controllers don't have
+	 * a real flash, and answer other reads with unrelated data or not at
+	 * all.
+	 */
+	ret = joycon_request_spi_flash_read(ctlr, JC_CAL_USR_LEFT_MAGIC_ADDR,
+					    JC_CAL_USR_STICKS_SIZE, &reply);
+	if (!ret) {
+		/* the next request overwrites the reply */
+		memcpy(usr_cal, reply, sizeof(usr_cal));
+		left_usr_cal = joycon_find_user_calibration(usr_cal);
+		right_usr_cal = joycon_find_user_calibration(usr_cal +
+							     JC_CAL_USR_RIGHT_OFFSET);
 	}
+	hid_info(ctlr->hdev, "using %s cal for left stick\n",
+		 left_usr_cal ? "user" : "factory");
+	hid_info(ctlr->hdev, "using %s cal for right stick\n",
+		 right_usr_cal ? "user" : "factory");
 
 	/* read the left stick calibration data */
-	ret = joycon_read_stick_calibration(ctlr, left_stick_addr,
+	ret = joycon_read_stick_calibration(ctlr, left_usr_cal,
+					    JC_CAL_FCT_DATA_LEFT_ADDR,
 					    &ctlr->left_stick_cal_x,
 					    &ctlr->left_stick_cal_y,
 					    true);
@@ -1212,7 +1238,8 @@ static int joycon_request_calibration(struct joycon_ctlr *ctlr)
 					       "left", ret);
 
 	/* read the right stick calibration data */
-	ret = joycon_read_stick_calibration(ctlr, right_stick_addr,
+	ret = joycon_read_stick_calibration(ctlr, right_usr_cal,
+					    JC_CAL_FCT_DATA_RIGHT_ADDR,
 					    &ctlr->right_stick_cal_x,
 					    &ctlr->right_stick_cal_y,
 					    false);

---
base-commit: 2bab49aaaa1c97aa7bb5a8ba8cbf80d2019981f1
change-id: 20261225-nintendo-stick-cal-903d68a39efd

Best regards,
--  
Clément Smagghe <cle.smagghe@gmail.com>

