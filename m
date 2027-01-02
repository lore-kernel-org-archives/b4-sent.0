From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 01:21:23 -0500
Subject: [PATCH] Input: iqs7222 - use __free(kfree) for temporary buffers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-input-iqs7222-free-v1-1-ae71eaf973c2@mailum.com>
X-B4-Tracking: v=1; b=H4sIAGKXOGsC/x3MQQ5AMBBA0as0szZJO4JwFbGgpsymqkUk4u4ay
 7f4/4HEUThBpx6IfEmSzWeYQoFdR78wypwNpKnRRhOKD+eBsqeGiNBFZnTt1GpXl2U1WchhiOz
 k/qf98L4f2kPD62QAAAA=
X-Change-ID: 20270102-input-iqs7222-free-f9b90f6335bc
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798870983; l=1972;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=1NHT8ib1HA+jLEo/Bvau/gtUT2CJQ1BhMG4u5ROF5dE=;
 b=6/qBdVyKAw52kQhqVhMewT0Fr6CsupOQZSOU1AXfEBXwUIQFf9NSuBEMC5BfGWoYVuF4jN23j
 4OpV6nmPbEeDw6SGKTF0zsTwa/Zp4aBN59p6DLxrez2ZCoT8aqHGymD
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Tag msg_buf and val_buf with __free(kfree) so they clean themselves up
when leaving scope instead of calling kfree() manually.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 drivers/input/misc/iqs7222.c | 11 +++--------
 1 file changed, 3 insertions(+), 8 deletions(-)

diff --git a/drivers/input/misc/iqs7222.c b/drivers/input/misc/iqs7222.c
index 0671542ef8ded536725597ca0253e0643b19e8d6..277e59075769f30591f56121824ef77d4fe67771 100644
--- a/drivers/input/misc/iqs7222.c
+++ b/drivers/input/misc/iqs7222.c
@@ -6,6 +6,7 @@
  */
 
 #include <linux/bits.h>
+#include <linux/cleanup.h>
 #include <linux/delay.h>
 #include <linux/device.h>
 #include <linux/err.h>
@@ -1703,9 +1704,7 @@ static int iqs7222_write_burst(struct iqs7222_private *iqs7222,
 	int msg_len = reg_len + val_len;
 	int ret, i;
 	struct i2c_client *client = iqs7222->client;
-	u8 *msg_buf;
-
-	msg_buf = kzalloc(msg_len, GFP_KERNEL);
+	u8 *msg_buf __free(kfree) = kzalloc(msg_len, GFP_KERNEL);
 	if (!msg_buf)
 		return -ENOMEM;
 
@@ -1743,8 +1742,6 @@ static int iqs7222_write_burst(struct iqs7222_private *iqs7222,
 		break;
 	}
 
-	kfree(msg_buf);
-
 	usleep_range(50, 100);
 
 	if (ret < 0)
@@ -1877,7 +1874,7 @@ static int iqs7222_dev_init(struct iqs7222_private *iqs7222, int dir)
 		int num_row = dev_desc->reg_grps[i].num_row;
 		int num_col = dev_desc->reg_grps[i].num_col;
 		u16 reg = dev_desc->reg_grps[i].base;
-		__le16 *val_buf;
+		__le16 *val_buf __free(kfree) = NULL;
 		u16 val_len = dev_desc->reg_grps[i].val_len ? : num_col * sizeof(*val_buf);
 		u16 *val;
 
@@ -1919,8 +1916,6 @@ static int iqs7222_dev_init(struct iqs7222_private *iqs7222, int dir)
 			val += iqs7222_max_cols[i];
 		}
 
-		kfree(val_buf);
-
 		if (error)
 			return error;
 	}

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-input-iqs7222-free-f9b90f6335bc

Abra cadabra,
-- 
Joseph Morse <still_@mailum.com>

