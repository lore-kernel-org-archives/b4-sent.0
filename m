From: Zachary Stubbs <zachary.sf.stubbs@gmail.com>
Date: Sun, 27 Dec 2026 06:23:31 -0600
Subject: [PATCH 1/3] i2c: algo: bit: Stop if SCL stays low at a repeated
 START
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-i2c-scl-timeout-v1-1-b5f7b2cefbbe@gmail.com>
References: <20261227-b4-i2c-scl-timeout-v1-0-b5f7b2cefbbe@gmail.com>
In-Reply-To: <20261227-b4-i2c-scl-timeout-v1-0-b5f7b2cefbbe@gmail.com>
To: Andi Shyti <andi.shyti@kernel.org>, 
 Wolfram Sang <wsa+renesas@sang-engineering.com>
Cc: linux-i2c@vger.kernel.org, Jean Delvare <jdelvare@suse.com>, 
 Stanley Chong <ale.sarick@gmail.com>, 
 Zachary Stubbs <zachary.sf.stubbs@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798374210; l=3046;
 i=zachary.sf.stubbs@gmail.com; s=20261227; h=from:subject:message-id;
 bh=nM+1KZgcTJaWJg88/ydTqNhPcBxOgVeaulbe0uHekhU=;
 b=WbwPzPxSfzk1LBYtkigzfH4g5UVlfy6Gbwk7OY9i0yKd91BQ33ZAm+i38sZ00ScVvdWkj42Y4
 Y6ckS6+ae9bD5OMKuOtlGKgxuFqWYD6U7EsrIg7pUchZKx2dbbc0jOf
X-Developer-Key: i=zachary.sf.stubbs@gmail.com; a=ed25519;
 pk=/xSfLmlnzgmjeZV88qPsX57heg8MrsCJas40kBLKkpU=
X-Endpoint-Received: by B4 Relay for zachary.sf.stubbs@gmail.com/20261227 with auth_id=2009
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

sclhi() returns -ETIMEDOUT if a target still holds SCL low after
adap->timeout. i2c_repstart() ignores that and pulls SDA low as if SCL
were high, so no repeated START appears on the bus.

This silently corrupts data if a target stretches the clock after it
acknowledged the register address of a read. The target never sees the
turn from writing to reading. Once it releases SCL, it takes the next
address byte for data, acknowledges it and stores it. Nobody drives SDA
afterwards, so every byte reads as 0xff. The target stores these, too,
and bit_xfer() reports success.

For example, reading 4 bytes at 0x26 from an EEPROM-like target:

  before: success, ff ff ff ff, and a1 ff ff ff ff written to 0x26..0x2a
  after:  -ETIMEDOUT, nothing written

With the default timeout of i2c-gpio, 100 ms, this took a stretch of
144 ms. The bq27546-G1 fuel gauge may stretch that long (datasheet
SLUSC53B, 8.3.5.7.3). With a timeout of 2 ms, close to the 2.2 ms that
DRM drivers set for DDC, a stretch of 10 ms was enough.

Karel Kulhavy sent the same check in 2005 [1]. The review found it
unnecessary [2]: he had a stuck SCL, which already shows up in the bytes
before a repeated START. But a target may well begin to stretch after
those, as above.

Link: https://lore.kernel.org/lm-sensors/20050611110823.GA21311@kestrel/ [1]
Link: https://lore.kernel.org/lm-sensors/20050611172058.785a88b1.khali@linux-fr.org/ [2]
Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Zachary Stubbs <zachary.sf.stubbs@gmail.com>
---
 drivers/i2c/algos/i2c-algo-bit.c | 18 ++++++++++++++----
 1 file changed, 14 insertions(+), 4 deletions(-)

diff --git a/drivers/i2c/algos/i2c-algo-bit.c b/drivers/i2c/algos/i2c-algo-bit.c
index 7ca565cbff..2b5706f109 100644
--- a/drivers/i2c/algos/i2c-algo-bit.c
+++ b/drivers/i2c/algos/i2c-algo-bit.c
@@ -121,14 +121,20 @@ static void i2c_start(struct i2c_algo_bit_data *adap)
 	scllo(adap);
 }
 
-static void i2c_repstart(struct i2c_algo_bit_data *adap)
+static int i2c_repstart(struct i2c_algo_bit_data *adap)
 {
+	int ret;
+
 	/* assert: scl is low */
 	sdahi(adap);
-	sclhi(adap);
+	ret = sclhi(adap);
+	if (ret < 0)
+		return ret;
 	setsda(adap, 0);
 	udelay(adap->udelay);
 	scllo(adap);
+
+	return 0;
 }
 
 
@@ -496,7 +502,9 @@ static int bit_doAddress(struct i2c_adapter *i2c_adap, struct i2c_msg *msg)
 		if (flags & I2C_M_RD) {
 			bit_dbg(3, &i2c_adap->dev,
 				"emitting repeated start condition\n");
-			i2c_repstart(adap);
+			ret = i2c_repstart(adap);
+			if (ret < 0)
+				return ret;
 			/* okay, now switch into reading mode */
 			addr |= 0x01;
 			ret = try_address(i2c_adap, addr, retries);
@@ -547,7 +555,9 @@ static int bit_xfer(struct i2c_adapter *i2c_adap,
 				} else {
 					bit_dbg(3, &i2c_adap->dev,
 						"emitting repeated start condition\n");
-					i2c_repstart(adap);
+					ret = i2c_repstart(adap);
+					if (ret < 0)
+						goto bailout;
 				}
 			}
 			ret = bit_doAddress(i2c_adap, pmsg);

-- 
2.55.0

