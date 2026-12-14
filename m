From: Hermes Wu <Hermes.wu@ite.com.tw>
Date: Mon, 14 Dec 2026 11:56:49 +0800
Subject: [PATCH v2 5/6] media: i2c: it6625: don't deliver a CEC message
 that failed to read
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-upstream-it6625-link-freq-fix-v2-5-0054c464554d@ite.com.tw>
References: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
In-Reply-To: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
To: Hermes Wu <Hermes.Wu@ite.com.tw>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil+cisco@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Hermes Wu <Hermes.wu@ite.com.tw>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797220609; l=1881;
 i=Hermes.wu@ite.com.tw; s=20241230; h=from:subject:message-id;
 bh=VyLckgcnJKGoJ/Fz0+4uxeTDomjb2qWSPXDPMAhF2g8=;
 b=RcSKIRku8dtKvTZYVqJg7RTn0v94k1B/k+j+u2u/OkJFEGVIgj0hU9x1GkO0+lYNHxtN8W5yp
 OL4xiSAMjrNB1w7C14iKOpRXxhAWQsG7M9bDAXkEJvmsPPd/waKiuB8
X-Developer-Key: i=Hermes.wu@ite.com.tw; a=ed25519;
 pk=qho5Dawp2WWj9CGyjtJ6/Y10xH8odjRdS6SXDaDAerU=
X-Endpoint-Received: by B4 Relay for Hermes.wu@ite.com.tw/20241230 with auth_id=310
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

it6625_cec_handler() ignores the result of the CEC receive buffer read.
If that I2C read fails, the message is still passed to the CEC core
with the length read before and a zeroed or partial buffer, and the
core reports it as a successfully received message.

Drop the message when the read fails. The failure is already logged by
it6625_read_bytes().

Fixes: 142e5f00bd57 ("media: i2c: add driver for ITE IT6625/IT6626")
Signed-off-by: Hermes Wu <Hermes.wu@ite.com.tw>
---
 drivers/media/i2c/it6625.c | 10 ++++++----
 1 file changed, 6 insertions(+), 4 deletions(-)

diff --git a/drivers/media/i2c/it6625.c b/drivers/media/i2c/it6625.c
index 782502856b676edb72cdb942f6f581201ba88905..e16629c9299a091771843be6c55c4e8eab4f81ce 100644
--- a/drivers/media/i2c/it6625.c
+++ b/drivers/media/i2c/it6625.c
@@ -1386,6 +1386,7 @@ static void it6625_cec_handler(struct it6625 *it6625, u8 intstatus)
 {
 	struct cec_msg rxmsg = {};
 	int val = 0;
+	int err = 0;
 
 	if (intstatus & B_CEC_TX_UPDATE) {
 		val = it6625_read_byte(it6625, REG_CEC_STATUS);
@@ -1408,15 +1409,16 @@ static void it6625_cec_handler(struct it6625 *it6625, u8 intstatus)
 		scoped_guard(mutex, &it6625->it6625_lock) {
 			val = it6625_read_byte(it6625, REG_CEC_RX_DATA_LEN);
 			if (val > 0 && val <= CEC_MAX_MSG_SIZE)
-				it6625_read_bytes(it6625, REG_CEC_RX_DATA, &rxmsg.msg[0], val);
+				err = it6625_read_bytes(it6625, REG_CEC_RX_DATA,
+							&rxmsg.msg[0], val);
 			it6625_write_byte(it6625, REG_CEC_RX_DATA_LEN, 0);
 		}
 
-		if (val > 0 && val <= CEC_MAX_MSG_SIZE) {
+		if (val <= 0 || val > CEC_MAX_MSG_SIZE) {
+			dev_err(it6625->dev, "invalid CEC RX length %d", val);
+		} else if (!err) {
 			rxmsg.len = val;
 			cec_received_msg(it6625->cec_adap, &rxmsg);
-		} else {
-			dev_err(it6625->dev, "invalid CEC RX length %d", val);
 		}
 	}
 }

-- 
2.34.1

