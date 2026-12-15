From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 15 Dec 2026 13:10:30 +0800
Subject: [PATCH] Input: silead - read the whole touch report
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-silead-touch-report-v1-1-dda48792bd47@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMXLIGsC/22MQQrCMBBFr1Jm7YCp1VCvIi6SdDQjkpSZVITSu
 5vo1uX7vP9WUBImhXO3gtCLlXOqYHYdhOjSnZCnytDv+5PpzQGVn+QmLHkJEYXmLAWHoxmcHY2
 3o4X6nIVu/P5WL9cf6+IfFEpLNcM7JfTiUoht+hdtCmzbB7YDtruiAAAA
X-Change-ID: 20261213-silead-touch-report-4514a791b797
To: Hans de Goede <hansg@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: platform-driver-x86@vger.kernel.org, linux-input@vger.kernel.org, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797311429; l=2364;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=TNTw1lKzogC9ycINYXpGgIqw5ZJHMr+pLHPTuxuBJXo=;
 b=nYBezKoUv2pE0M10nBhizGsHeqGXMHm78Y94ap3I9fyR6N+Azdtt9vbhBUZrMovloEFXd3M3T
 Lj9mksnLYJcCqSZtxYAbWoPrdi7uunCspN6Eccx3YV0XCjymtWMsZ6i
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A touch with eight or more fingers makes the driver report touches 8
to 10 from stack bytes that the I2C read never filled. With
CONFIG_INIT_STACK_ALL_ZERO they appear at one corner of the screen
instead of the real fingers.

i2c_smbus_read_i2c_block_data() reads at most I2C_SMBUS_BLOCK_MAX (32)
bytes of the 44-byte report, and the driver ignores the returned
count. Touch 8 starts at byte 32.

Read the whole report with i2c_transfer(). The bus transfer is the
same but 12 bytes longer. The vendor gslx680 driver also reads all 44
bytes at once. The probe already requires I2C_FUNC_I2C.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under MemorySanitizer. Not tested on
hardware.

Fixes: 3197704cae5e ("Input: add driver for Silead touchscreens")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/input/touchscreen/silead.c | 21 ++++++++++++++++++---
 1 file changed, 18 insertions(+), 3 deletions(-)

diff --git a/drivers/input/touchscreen/silead.c b/drivers/input/touchscreen/silead.c
index bf3e42be49e7..ea9da3fc3ed3 100644
--- a/drivers/input/touchscreen/silead.c
+++ b/drivers/input/touchscreen/silead.c
@@ -245,12 +245,27 @@ static void silead_ts_read_data(struct i2c_client *client)
 	struct input_dev *input = data->input;
 	struct device *dev = &client->dev;
 	u8 *bufp, buf[SILEAD_TS_DATA_LEN];
+	u8 reg = SILEAD_REG_DATA;
+	struct i2c_msg msgs[] = {
+		{
+			.addr = client->addr,
+			.len = 1,
+			.buf = &reg,
+		},
+		{
+			.addr = client->addr,
+			.flags = I2C_M_RD,
+			.len = SILEAD_TS_DATA_LEN,
+			.buf = buf,
+		},
+	};
 	int touch_nr, softbutton, error, i;
 	bool softbutton_pressed = false;
 
-	error = i2c_smbus_read_i2c_block_data(client, SILEAD_REG_DATA,
-					      SILEAD_TS_DATA_LEN, buf);
-	if (error < 0) {
+	/* An SMBus block read stops at 32 of the 44 bytes */
+	error = i2c_transfer(client->adapter, msgs, ARRAY_SIZE(msgs));
+	if (error != ARRAY_SIZE(msgs)) {
+		error = error < 0 ? error : -EIO;
 		dev_err(dev, "Data read error %d\n", error);
 		return;
 	}

---
base-commit: 4d9765c05ced135d791044b37822c17e99acfc69
change-id: 20261213-silead-touch-report-4514a791b797

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

