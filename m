From: Zachary Stubbs <zachary.sf.stubbs@gmail.com>
Date: Sun, 27 Dec 2026 06:23:32 -0600
Subject: [PATCH 2/3] i2c: algo: bit: Don't retry an address while a target
 holds the bus
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-i2c-scl-timeout-v1-2-b5f7b2cefbbe@gmail.com>
References: <20261227-b4-i2c-scl-timeout-v1-0-b5f7b2cefbbe@gmail.com>
In-Reply-To: <20261227-b4-i2c-scl-timeout-v1-0-b5f7b2cefbbe@gmail.com>
To: Andi Shyti <andi.shyti@kernel.org>, 
 Wolfram Sang <wsa+renesas@sang-engineering.com>
Cc: linux-i2c@vger.kernel.org, Jean Delvare <jdelvare@suse.com>, 
 Stanley Chong <ale.sarick@gmail.com>, Karel Kulhavy <clock@twibright.com>, 
 Zachary Stubbs <zachary.sf.stubbs@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798374210; l=2674;
 i=zachary.sf.stubbs@gmail.com; s=20261227; h=from:subject:message-id;
 bh=2IIqnHtL8zaSPT6JARsaSj9hfhtm9dywBN6Z0V6CsUc=;
 b=6oGwblkNio5myrdtWXRJ3/bWsk1E9g1mtPXDIq3/KjQ4xx76FkdvUbx40SF31rrQGIPaJrCNn
 AOMwVaARQ9gAHUs1FOEFzhxWfldYIkoq8EP0+93S+OteX3Umq4Dev79
X-Developer-Key: i=zachary.sf.stubbs@gmail.com; a=ed25519;
 pk=/xSfLmlnzgmjeZV88qPsX57heg8MrsCJas40kBLKkpU=
X-Endpoint-Received: by B4 Relay for zachary.sf.stubbs@gmail.com/20261227 with auth_id=2009
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a target does not acknowledge its address, try_address() sends STOP,
START and the address again. It does the same after an SCL timeout. But
a target that still holds SCL or SDA then sees neither the STOP nor the
START, and takes the second copy of the address for something else.

This happens if a target stretched the clock before its ACK. When SCL
finally rises during the STOP, the target is still sending that ACK. It
takes the second copy of the address for the register address or, after
a read address, sends its first data byte meanwhile. Either way, the
transfer ends in success with wrong data. For example, reading 4 bytes
at 0x6e from an EEPROM-like target with i2c-gpio (timeout 100 ms) and a
stretch of 139 ms before the first ACK:

  before: success, wrong data, and 6e written to 0xa0
  after:  error, nothing written

After a timeout, retry only if both lines are high. The target has seen
the STOP then, and it will see the START.

This also gives up on a stuck SCL after three timeouts instead of eight.
Karel Kulhavy reported in 2005 that they added up to 90 seconds at boot
when his adapter was unplugged.

Reported-by: Karel Kulhavy <clock@twibright.com>
Closes: https://lore.kernel.org/lm-sensors/20050611110823.GA21311@kestrel/
Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Zachary Stubbs <zachary.sf.stubbs@gmail.com>
---
 drivers/i2c/algos/i2c-algo-bit.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/drivers/i2c/algos/i2c-algo-bit.c b/drivers/i2c/algos/i2c-algo-bit.c
index 2b5706f109..a282099bbd 100644
--- a/drivers/i2c/algos/i2c-algo-bit.c
+++ b/drivers/i2c/algos/i2c-algo-bit.c
@@ -113,6 +113,14 @@ static int sclhi(struct i2c_algo_bit_data *adap)
 
 
 /* --- other auxiliary functions --------------------------------------	*/
+
+/* Are both lines high, as far as this adapter can tell? */
+static bool bus_free(struct i2c_algo_bit_data *adap)
+{
+	return (!adap->getscl || getscl(adap)) &&
+	       (!adap->getsda || getsda(adap));
+}
+
 static void i2c_start(struct i2c_algo_bit_data *adap)
 {
 	/* assert: scl, sda are high */
@@ -336,6 +344,13 @@ static int try_address(struct i2c_adapter *i2c_adap,
 		bit_dbg(3, &i2c_adap->dev, "emitting stop condition\n");
 		i2c_stop(adap);
 		udelay(adap->udelay);
+		/*
+		 * A target that still holds a line after a timeout did not see
+		 * the STOP. It would not see the START either, and take the
+		 * address for something else.
+		 */
+		if (ret < 0 && !bus_free(adap))
+			break;
 		yield();
 		bit_dbg(3, &i2c_adap->dev, "emitting start condition\n");
 		i2c_start(adap);

-- 
2.55.0

