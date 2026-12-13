From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Sun, 13 Dec 2026 08:48:54 -0500
Subject: [PATCH wireless 3/6] wifi: mt76: usb: do not go past an RX URB
 that was not submitted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-disp-dc649372-v1-3-3dd14fffb92b@proton.me>
References: <20261213-b4-disp-dc649372-v1-0-3dd14fffb92b@proton.me>
In-Reply-To: <20261213-b4-disp-dc649372-v1-0-3dd14fffb92b@proton.me>
To: Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: Peter Chiu <chui-hao.chiu@mediatek.com>, 
 YuanZhe Liu <25031212351@stu.xidian.edu.cn>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-kernel@vger.kernel.org, 
 linux-wireless@vger.kernel.org, Shayne Chen <shayne.chen@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797169731; l=4808;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=q7uvEVCreiIaXVFr3jhdBtg7oUqES50tYuSyCb9VqIY=;
 b=cL+sSVjwPPPwL+H1aIjOz5SjPXHrHCrhkq+h0ODyy8LLyfk10zFtT8SA+l9miVoed0ce461H1
 QA9zMvc6jGrBUWOd6+bhBT1/7bA2aIZac8IGCUtgMd6WDc1DpwH7GvX
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt76u_process_rx_queue() ignores the result of mt76u_submit_rx_buf().
When usb_submit_urb() refuses the URB, for example because the host
controller has no memory for it, the URB is off the queue and not in
flight. The next completion that reaches its slot triggers the warning
"rx urb mismatch", and that URB and every later one are dropped. RX is
dead until mt76u_resume_rx() runs, on a chip reset or a resume.

Put the URB back at the tail of the queue and stop, so the URBs behind
it are not submitted before it. Log the error, unless mt76u_stop_rx()
poisoned the URB or the device is gone. A later completion tries that
submit first. The URB is marked as holding no data, and a URB with no
data is not parsed. That also skips a zero-length transfer, which the
drivers with MT_DRV_RX_DMA_HDR parsed from what the buffer held before.

Fixes: b40b15e1521f ("mt76: add usb support to mt76 layer")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter, with a hook that returns an error
in place of usb_submit_urb() for chosen RX URBs, and once with failslab
on the host controller's own allocation in dummy_urb_enqueue().

Before (1/6 and 2/6 applied), one refused submit: 127 URBs in flight,
"rx urb mismatch" once after 127 more completions, 128 frames delivered
and then none, the next MCU command times out and the chip is reset.

After, one refused submit: one "rx urb submit failed: -12" line, the
URB goes out at the next completion, 600 of 600 frames delivered, 128
URBs in flight afterwards, no "rx urb mismatch", no reset. The same
with 50 refused submits in a row (ten log lines, then the ratelimit),
with scatter-gather (300 two-buffer frames, each with its full length)
and on the MCU queue. The failslab refusal was run with 1/6 and 2/6
(the dead queue above) and with 1/6 to 4/6 (one log line, 600 of 600
delivered, no reset).

After, every submit refused: 128 URBs waiting, none in flight, no
"rx urb mismatch". If the error lasts until every other URB of the
queue has completed, nothing runs the queue again and RX stops until
mt76u_resume_rx(). Before this patch, a single refused submit did
that. 4/6 is for that case.

With the check for "no data" taken out, the refused URB is parsed a
second time: 301 frames handed up for 300 sent. With only the mark
taken out, the same happens, but only because the hook does not call
usb_submit_urb(), which clears actual_length itself before a host
controller can refuse. The mark is for the error returns in
usb_submit_urb() that come before that point.

-EPERM and -ENODEV put the URB back the same way and print nothing.
---
 drivers/net/wireless/mediatek/mt76/usb.c | 34 ++++++++++++++++++++++++++++++--
 1 file changed, 32 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index 670f525be5f2..7dda45ed5cbc 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -580,6 +580,9 @@ mt76u_process_rx_entry(struct mt76_dev *dev, struct mt76_queue *q,
 	if (!test_bit(MT76_STATE_INITIALIZED, &dev->phy.state))
 		return;
 
+	if (!urb->actual_length)
+		return;
+
 	len = mt76u_get_rx_entry_len(dev, data, urb->actual_length);
 	if (len < 0)
 		return;
@@ -672,10 +675,33 @@ mt76u_submit_rx_buf(struct mt76_dev *dev, enum mt76_rxq_id qid,
 	return usb_submit_urb(urb, GFP_ATOMIC);
 }
 
+/* q->head waits for a URB that was not submitted, so it has to go out before
+ * the ones behind it. Put it back at the tail with nothing left to parse; the
+ * next completion runs the queue again.
+ */
+static void
+mt76u_requeue_rx_entry(struct mt76_dev *dev, struct mt76_queue *q,
+		       struct urb *urb, int err)
+{
+	unsigned long flags;
+
+	/* -EPERM: poisoned by mt76u_stop_rx(); -ENODEV: the device is gone */
+	if (err != -EPERM && err != -ENODEV)
+		dev_err_ratelimited(dev->dev, "rx urb submit failed: %d\n",
+				    err);
+
+	urb->actual_length = 0;
+
+	spin_lock_irqsave(&q->lock, flags);
+	q->tail = (q->tail + q->ndesc - 1) % q->ndesc;
+	q->queued++;
+	spin_unlock_irqrestore(&q->lock, flags);
+}
+
 static void
 mt76u_process_rx_queue(struct mt76_dev *dev, struct mt76_queue *q)
 {
-	int qid = q - &dev->q_rx[MT_RXQ_MAIN];
+	int err, qid = q - &dev->q_rx[MT_RXQ_MAIN];
 	struct urb *urb;
 
 	while (true) {
@@ -684,7 +710,11 @@ mt76u_process_rx_queue(struct mt76_dev *dev, struct mt76_queue *q)
 			break;
 
 		mt76u_process_rx_entry(dev, q, urb);
-		mt76u_submit_rx_buf(dev, qid, urb);
+		err = mt76u_submit_rx_buf(dev, qid, urb);
+		if (err) {
+			mt76u_requeue_rx_entry(dev, q, urb, err);
+			break;
+		}
 	}
 }
 

-- 
2.56.1

