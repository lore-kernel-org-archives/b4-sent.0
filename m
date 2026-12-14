From: Hermes Wu <Hermes.wu@ite.com.tw>
Date: Mon, 14 Dec 2026 11:56:48 +0800
Subject: [PATCH v2 4/6] media: i2c: it6625: complete CEC transmits before
 delivering received messages
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-upstream-it6625-link-freq-fix-v2-4-0054c464554d@ite.com.tw>
References: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
In-Reply-To: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
To: Hermes Wu <Hermes.Wu@ite.com.tw>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil+cisco@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Hermes Wu <Hermes.wu@ite.com.tw>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797220609; l=2757;
 i=Hermes.wu@ite.com.tw; s=20241230; h=from:subject:message-id;
 bh=OPLqkANH/krm6B0toNrM5UJ/Zs/uIIKHJ+1nQYkyViA=;
 b=f6SMki2koO0FVNyM2u6/DFZo8grv/ENVe/D3NRIvduHI7jVuJpUuDl5zaVg8vMSpP3W0CHrMX
 QTXF60VU677CNDnkT2Lasp9ddcciNfFZoiqXJH79PVZtjkBJxDgWEzG
X-Developer-Key: i=Hermes.wu@ite.com.tw; a=ed25519;
 pk=qho5Dawp2WWj9CGyjtJ6/Y10xH8odjRdS6SXDaDAerU=
X-Endpoint-Received: by B4 Relay for Hermes.wu@ite.com.tw/20241230 with auth_id=310
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

it6625_cec_handler() passes a received CEC message to the CEC core
before it reports the transmit status, when both interrupts are
pending. The CEC core matches replies only against transmits that have
completed, so a reply handled in the same pass is treated as an
unsolicited message and the transmit then times out waiting for it.

Handle the transmit status first, as the CEC core documentation asks.
A failed status read no longer returns early, so a received message is
still delivered.

Fixes: 142e5f00bd57 ("media: i2c: add driver for ITE IT6625/IT6626")
Signed-off-by: Hermes Wu <Hermes.wu@ite.com.tw>
---
 drivers/media/i2c/it6625.c | 37 +++++++++++++++++--------------------
 1 file changed, 17 insertions(+), 20 deletions(-)

diff --git a/drivers/media/i2c/it6625.c b/drivers/media/i2c/it6625.c
index f54f6c561b25f7805052eae21ac78011a8c83b3d..782502856b676edb72cdb942f6f581201ba88905 100644
--- a/drivers/media/i2c/it6625.c
+++ b/drivers/media/i2c/it6625.c
@@ -1387,30 +1387,11 @@ static void it6625_cec_handler(struct it6625 *it6625, u8 intstatus)
 	struct cec_msg rxmsg = {};
 	int val = 0;
 
-	if (intstatus & B_CEC_RX_RECEIVED) {
-		scoped_guard(mutex, &it6625->it6625_lock) {
-			val = it6625_read_byte(it6625, REG_CEC_RX_DATA_LEN);
-			if (val > 0 && val <= CEC_MAX_MSG_SIZE)
-				it6625_read_bytes(it6625, REG_CEC_RX_DATA, &rxmsg.msg[0], val);
-			it6625_write_byte(it6625, REG_CEC_RX_DATA_LEN, 0);
-		}
-
-		if (val > 0 && val <= CEC_MAX_MSG_SIZE) {
-			rxmsg.len = val;
-			cec_received_msg(it6625->cec_adap, &rxmsg);
-		} else {
-			dev_err(it6625->dev, "invalid CEC RX length %d", val);
-		}
-	}
-
 	if (intstatus & B_CEC_TX_UPDATE) {
 		val = it6625_read_byte(it6625, REG_CEC_STATUS);
 		if (val < 0) {
 			dev_err(it6625->dev, "read CEC status failed");
-			return;
-		}
-
-		if (val & BIT(0)) {
+		} else if (val & BIT(0)) {
 			cec_transmit_attempt_done(it6625->cec_adap,
 						  CEC_TX_STATUS_OK);
 		} else if (val & BIT(1)) {
@@ -1422,6 +1403,22 @@ static void it6625_cec_handler(struct it6625 *it6625, u8 intstatus)
 						  CEC_TX_STATUS_NACK);
 		}
 	}
+
+	if (intstatus & B_CEC_RX_RECEIVED) {
+		scoped_guard(mutex, &it6625->it6625_lock) {
+			val = it6625_read_byte(it6625, REG_CEC_RX_DATA_LEN);
+			if (val > 0 && val <= CEC_MAX_MSG_SIZE)
+				it6625_read_bytes(it6625, REG_CEC_RX_DATA, &rxmsg.msg[0], val);
+			it6625_write_byte(it6625, REG_CEC_RX_DATA_LEN, 0);
+		}
+
+		if (val > 0 && val <= CEC_MAX_MSG_SIZE) {
+			rxmsg.len = val;
+			cec_received_msg(it6625->cec_adap, &rxmsg);
+		} else {
+			dev_err(it6625->dev, "invalid CEC RX length %d", val);
+		}
+	}
 }
 
 static void it6625_irq_format_change(struct it6625 *it6625)

-- 
2.34.1

