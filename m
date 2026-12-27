From: Zachary Stubbs <zachary.sf.stubbs@gmail.com>
Date: Sun, 27 Dec 2026 06:23:33 -0600
Subject: [PATCH 3/3] i2c: algo: bit: Report an SCL timeout of the address
 phase as such
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-i2c-scl-timeout-v1-3-b5f7b2cefbbe@gmail.com>
References: <20261227-b4-i2c-scl-timeout-v1-0-b5f7b2cefbbe@gmail.com>
In-Reply-To: <20261227-b4-i2c-scl-timeout-v1-0-b5f7b2cefbbe@gmail.com>
To: Andi Shyti <andi.shyti@kernel.org>, 
 Wolfram Sang <wsa+renesas@sang-engineering.com>
Cc: linux-i2c@vger.kernel.org, Jean Delvare <jdelvare@suse.com>, 
 Stanley Chong <ale.sarick@gmail.com>, 
 Zachary Stubbs <zachary.sf.stubbs@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798374210; l=3275;
 i=zachary.sf.stubbs@gmail.com; s=20261227; h=from:subject:message-id;
 bh=nIIbOcjzv/pVv6S+2kBQMn2OEbiru4NWzwEBVlr7FxE=;
 b=FAH04yjsyL7NKar+LPbeRn5phKYghSQBfjojUfSt1hWKsS9aEcP2vZPt78RgFmj1p2FynHtuG
 yyzM3EPG8MyBZDiG26DiMUBF0VYOo4N1I+v8J5lN2Ia0vVG9gUEHxhp
X-Developer-Key: i=zachary.sf.stubbs@gmail.com; a=ed25519;
 pk=/xSfLmlnzgmjeZV88qPsX57heg8MrsCJas40kBLKkpU=
X-Endpoint-Received: by B4 Relay for zachary.sf.stubbs@gmail.com/20261227 with auth_id=2009
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If SCL stays low while an address is sent, bit_doAddress() returns
-ENXIO, as if no device had answered. The comment above it and
Documentation/i2c/fault-codes.rst ask for -ETIMEDOUT. For messages with
I2C_M_IGNORE_NAK the timeout gets lost entirely, although
Documentation/i2c/i2c-protocol.rst says that they "may still fail to SCL
lo->hi timeout".

Pass the error on.

drm_do_probe_ddc_edid() gives up on -ENXIO but retries other errors, so
it now tries a DDC bus with a stuck SCL five times. That is about twice
as long as before the previous patch, because each try takes three
timeouts instead of eight.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Zachary Stubbs <zachary.sf.stubbs@gmail.com>
---
 drivers/i2c/algos/i2c-algo-bit.c | 12 +++++++++---
 1 file changed, 9 insertions(+), 3 deletions(-)

diff --git a/drivers/i2c/algos/i2c-algo-bit.c b/drivers/i2c/algos/i2c-algo-bit.c
index a282099bbd..c14a93cbcb 100644
--- a/drivers/i2c/algos/i2c-algo-bit.c
+++ b/drivers/i2c/algos/i2c-algo-bit.c
@@ -502,6 +502,8 @@ static int bit_doAddress(struct i2c_adapter *i2c_adap, struct i2c_msg *msg)
 		bit_dbg(2, &i2c_adap->dev, "addr0: %d\n", addr);
 		/* try extended address code...*/
 		ret = try_address(i2c_adap, addr, retries);
+		if (ret < 0)
+			return ret;
 		if ((ret != 1) && !nak_ok)  {
 			dev_err(&i2c_adap->dev,
 				"died at extended address code\n");
@@ -509,6 +511,8 @@ static int bit_doAddress(struct i2c_adapter *i2c_adap, struct i2c_msg *msg)
 		}
 		/* the remaining 8 bit address */
 		ret = i2c_outb(i2c_adap, msg->addr & 0xff);
+		if (ret < 0)
+			return ret;
 		if ((ret != 1) && !nak_ok) {
 			/* the chip did not ack / xmission error occurred */
 			dev_err(&i2c_adap->dev, "died at 2nd address code\n");
@@ -523,6 +527,8 @@ static int bit_doAddress(struct i2c_adapter *i2c_adap, struct i2c_msg *msg)
 			/* okay, now switch into reading mode */
 			addr |= 0x01;
 			ret = try_address(i2c_adap, addr, retries);
+			if (ret < 0)
+				return ret;
 			if ((ret != 1) && !nak_ok) {
 				dev_err(&i2c_adap->dev,
 					"died at repeated address code\n");
@@ -534,6 +540,8 @@ static int bit_doAddress(struct i2c_adapter *i2c_adap, struct i2c_msg *msg)
 		if (flags & I2C_M_REV_DIR_ADDR)
 			addr ^= 1;
 		ret = try_address(i2c_adap, addr, retries);
+		if (ret < 0)
+			return ret;
 		if ((ret != 1) && !nak_ok)
 			return -ENXIO;
 	}
@@ -547,7 +555,6 @@ static int bit_xfer(struct i2c_adapter *i2c_adap,
 	struct i2c_msg *pmsg;
 	struct i2c_algo_bit_data *adap = i2c_adap->algo_data;
 	int i, ret;
-	unsigned short nak_ok;
 
 	if (adap->pre_xfer) {
 		ret = adap->pre_xfer(i2c_adap);
@@ -559,7 +566,6 @@ static int bit_xfer(struct i2c_adapter *i2c_adap,
 	i2c_start(adap);
 	for (i = 0; i < num; i++) {
 		pmsg = &msgs[i];
-		nak_ok = pmsg->flags & I2C_M_IGNORE_NAK;
 		if (!(pmsg->flags & I2C_M_NOSTART)) {
 			if (i) {
 				if (msgs[i - 1].flags & I2C_M_STOP) {
@@ -576,7 +582,7 @@ static int bit_xfer(struct i2c_adapter *i2c_adap,
 				}
 			}
 			ret = bit_doAddress(i2c_adap, pmsg);
-			if ((ret != 0) && !nak_ok) {
+			if (ret < 0) {
 				bit_dbg(1, &i2c_adap->dev,
 					"NAK from device addr 0x%02x msg #%d\n",
 					msgs[i].addr, i);

-- 
2.55.0

