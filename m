From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 01:37:51 -0500
Subject: [PATCH v2] Input: iqs7222 - use __free(kfree) for temporary
 buffers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-input-iqs7222-free-v2-1-df49a116a2a2@mailum.com>
X-B4-Tracking: v=1; b=H4sIAD6bOGsC/32NQQ6CMBBFr0Jm7Zh2iDa48h6GRalTmUQKttBoC
 He3cgCX7yX//RUSR+EEl2qFyFmSjKEAHSpwvQ0PRrkXBlJklFaEEqZlRnklQ0ToIzP6pmuUP9f
 1qXNQhlNkL+89emsL95LmMX72j6x/9m8ua9Ro2Wi2vjG1o+tg5bkMRzcO0G7b9gXRp+GqtQAAA
 A==
X-Change-ID: 20270102-input-iqs7222-free-f9b90f6335bc
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798871892; l=2850;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=bCbUUAlIgyX68LrepgAKaOfoSnirS/EsH529AG0qvSc=;
 b=DADHEW3sbR9TlWvt63ff2hhHPCyEWERTnA2IaDq5bccYQmkArEQe7UzSdnM8NM5LuZ7aY1LpO
 AE1gIACY9TGB7vmUYuP86e8/peSqZKG6XQW/iaoZTPF8EcbHwPMo3QG
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Tag msg_buf and val_buf with __free(kfree) so they clean themselves up
when leaving scope instead of calling kfree() manually.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
Changes in v2:
- Define and initialize val_buf directly at the kzalloc_objs() call
  instead of initializing it to NULL at the top of the loop.
- Return error directly from the inner loop instead of breaking out.
- Link to v1: https://lore.kernel.org/r/20270102-input-iqs7222-free-v1-1-ae71eaf973c2@mailum.com
---
 drivers/input/misc/iqs7222.c | 21 +++++++--------------
 1 file changed, 7 insertions(+), 14 deletions(-)

diff --git a/drivers/input/misc/iqs7222.c b/drivers/input/misc/iqs7222.c
index 0671542ef8ded536725597ca0253e0643b19e8d6..473d7050fdfc44cae0b07aba54e64697110ebb4d 100644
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
@@ -1877,8 +1874,7 @@ static int iqs7222_dev_init(struct iqs7222_private *iqs7222, int dir)
 		int num_row = dev_desc->reg_grps[i].num_row;
 		int num_col = dev_desc->reg_grps[i].num_col;
 		u16 reg = dev_desc->reg_grps[i].base;
-		__le16 *val_buf;
-		u16 val_len = dev_desc->reg_grps[i].val_len ? : num_col * sizeof(*val_buf);
+		u16 val_len;
 		u16 *val;
 
 		if (!num_col)
@@ -1888,10 +1884,12 @@ static int iqs7222_dev_init(struct iqs7222_private *iqs7222, int dir)
 		if (!val)
 			continue;
 
-		val_buf = kzalloc_objs(__le16, num_col);
+		__le16 *val_buf __free(kfree) = kzalloc_objs(__le16, num_col);
 		if (!val_buf)
 			return -ENOMEM;
 
+		val_len = dev_desc->reg_grps[i].val_len ? : num_col * sizeof(*val_buf);
+
 		for (j = 0; j < num_row; j++) {
 			switch (dir) {
 			case READ:
@@ -1913,16 +1911,11 @@ static int iqs7222_dev_init(struct iqs7222_private *iqs7222, int dir)
 			}
 
 			if (error)
-				break;
+				return error;
 
 			reg += IQS7222_REG_OFFSET;
 			val += iqs7222_max_cols[i];
 		}
-
-		kfree(val_buf);
-
-		if (error)
-			return error;
 	}
 
 	if (comms_offset) {

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-input-iqs7222-free-f9b90f6335bc

Abra cadabra,
-- 
Joseph Morse <still_@mailum.com>

