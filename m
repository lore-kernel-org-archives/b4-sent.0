From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Mon, 14 Dec 2026 11:56:22 -0500
Subject: [PATCH mt76 2/2] wifi: mt76: usb: back off the RX retry timer and
 run only the refused queue
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-disp-1d84e865-v1-2-268c582a7712@proton.me>
References: <20261214-b4-disp-1d84e865-v1-0-268c582a7712@proton.me>
In-Reply-To: <20261214-b4-disp-1d84e865-v1-0-268c582a7712@proton.me>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Quan Zhou <quan.zhou@mediatek.com>, Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Mingyen Hsieh <mingyen.hsieh@mediatek.com>, 
 Leon Yen <leon.yen@mediatek.com>, Cheng Wen <wencheng@xidian.edu.cn>, 
 linux-wireless@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Peter Chiu <chui-hao.chiu@mediatek.com>, Hao Zhang <hao.zhang@mediatek.com>, 
 Bin Yu <byu@xidian.edu.cn>, linux-mediatek@lists.infradead.org, 
 YuanZhe Liu <25031212351@stu.xidian.edu.cn>, 
 Deren Wu <deren.wu@mediatek.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267381; l=7117;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=DWC8guIYQD4D6nVa3+/b8EDPpsUjXZe30+JuhAQeHXs=;
 b=QoVptpxhC1HPuoAAv2HDmmU4ZnOcQVNiQ8PiYKypoksEj/zB1vWjWVo/3aNi1cXccOqIpR85a
 zaqqWT4HpuKD1ONp+dFrcL4dVYOgtrSLQnVVjVUJrg9znqrz5pXcBhD
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RX retry timer runs both RX queues each time it fires, and it is
armed again for the next tick as long as the submit is refused. A
submit can be refused on the MCU queue before the main queue is set up,
and the timer then polls the main queue before its lock is initialized.
While the error lasts, the timer causes a refused submit and a wake-up
of the rx worker every other tick.

Keep a bit per queue and run only the queue that had the refused
submit. Double the delay each time the queue's first submit after a run
of the timer is refused, up to HZ / 8. A submit refused while that
queue's retry is still pending does not make the wait longer. Start
over from the next tick when a submit goes through and when
mt76u_resume_rx() sets the timer up again. Once the error is gone, a
queue with no URB in flight waits at most about an eighth of a second
for its retry.

Fixes: 9812070fea25 ("wifi: mt76: usb: retry a refused RX submit from a timer")
Cc: stable@vger.kernel.org # 7.3.x
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter, HZ=1000. "Before" is mt76
0519add28b3a, "after" is 1/2 and this patch.

An error that does not go away (-EAGAIN), held for 10 s. Frames arrive
at 100 a second, so the first refusals come from completions, until no
URB is left in flight; after that only the timer retries:

                             before    after
  refused submits            4702      210
  wake-ups of the rx worker  4572      0
  NAPI thread CPU time       18.1 ms   2.8 ms

Before, the timer runs every other tick: a timer armed for the next
tick runs one tick after that. Neither gives a stall warning. In both,
every frame the device had sent is delivered when the error ends. With
the backoff taken out, the count of refused submits is 5171. With the
bit per queue taken out, the rx worker is woken 87 times.

Early in such a run (the error here is -ENOMEM), the poll of each
completion still has its submit refused. 60 ms after the first
refusal, there were 11 refusals and the delay was 32 ticks. A test
build that doubles the delay on every refusal has it at HZ / 8 after
52 ms and 10 refusals. When the error ends, all 128 URBs are in flight
again and every frame sent is delivered, in both.

A submit refused on the MCU queue before the main queue is set up:
before, the timer schedules the main queue's NAPI at that point;
after, it does not, and the MCU queue has its 128 URBs in flight 200 ms
after probe.

Stop and resume while every submit is refused: there are 9 refusals in
the first 0.27 s, as the delay goes from 1 tick to HZ / 8. The queue is
not run again after mt76u_stop_rx() returns; the count is the same
about 300 ms later. After mt76u_resume_rx(), the timer works again.
The backoff starts over at the resume: after 1 s of refusals, a stop
and a resume, a frame arrives and the next three submits are refused.
Within about 50 ms of that frame, all 128 URBs are in flight again.

What the backoff costs: with 300 submits refused in a row, the model's
300 frames take 22 s from the first send to the end of the last one.
With no URB in flight, each run of the timer tries one submit, and by
then the runs are about HZ / 8 apart. All 300 frames are delivered and
there is no chip reset. Only the "after" kernel ran this case.

The Fixes: tag names the commit as it is in the mt76 tree, and the
stable tag is copied from that commit.
---
 drivers/net/wireless/mediatek/mt76/mt76.h |  2 ++
 drivers/net/wireless/mediatek/mt76/usb.c  | 34 ++++++++++++++++++++++++++-----
 2 files changed, 31 insertions(+), 5 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt76.h b/drivers/net/wireless/mediatek/mt76/mt76.h
index 117149052371..d373b12f1262 100644
--- a/drivers/net/wireless/mediatek/mt76/mt76.h
+++ b/drivers/net/wireless/mediatek/mt76/mt76.h
@@ -713,6 +713,8 @@ struct mt76_usb {
 	struct mt76_worker status_worker;
 	struct mt76_worker rx_worker;
 	struct timer_list rx_retry;
+	unsigned long rx_retry_mask;	/* the queues the timer has to run */
+	unsigned long rx_retry_delay[__MT_RXQ_MAX];	/* in jiffies */
 	struct mutex rx_mutex;	/* RX stop and resume; protects rx_stopped */
 	bool rx_stopped;
 
diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index 8701433196ef..273596263954 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -10,6 +10,7 @@
 
 #define MT_VEND_REQ_MAX_RETRY	10
 #define MT_VEND_REQ_TOUT_MS	300
+#define MT76U_RX_RETRY_MAX	(HZ / 8)
 
 static bool disable_usb_sg;
 module_param_named(disable_usb_sg, disable_usb_sg, bool, 0644);
@@ -694,13 +695,18 @@ mt76u_submit_rx_buf(struct mt76_dev *dev, enum mt76_rxq_id qid,
 	return usb_submit_urb(urb, GFP_ATOMIC);
 }
 
+/* Run only the queue that had a submit refused: the other one may not be set
+ * up yet, and it has nothing to do.
+ */
 static void mt76u_rx_retry(struct timer_list *t)
 {
 	struct mt76_usb *usb = timer_container_of(usb, t, rx_retry);
 	struct mt76_dev *dev = container_of(usb, struct mt76_dev, usb);
 
-	napi_schedule(&dev->napi[MT_RXQ_MAIN]);
-	mt76_worker_schedule(&usb->rx_worker);
+	if (test_and_clear_bit(MT_RXQ_MAIN, &usb->rx_retry_mask))
+		napi_schedule(&dev->napi[MT_RXQ_MAIN]);
+	if (test_and_clear_bit(MT_RXQ_MCU, &usb->rx_retry_mask))
+		mt76_worker_schedule(&usb->rx_worker);
 }
 
 /* q->head waits for a URB that was not submitted, so it has to go out before
@@ -726,8 +732,23 @@ mt76u_requeue_rx_entry(struct mt76_dev *dev, struct mt76_queue *q,
 	q->queued++;
 	spin_unlock_irqrestore(&q->lock, flags);
 
-	if (err == -ENOMEM || err == -EAGAIN)
-		mod_timer(&dev->usb.rx_retry, jiffies + 1);
+	if (err == -ENOMEM || err == -EAGAIN) {
+		int qid = q - &dev->q_rx[MT_RXQ_MAIN];
+		unsigned long delay = dev->usb.rx_retry_delay[qid];
+
+		/* The next tick, then twice as long each time the first submit
+		 * after a run of the timer is refused. A submit refused while
+		 * the timer is still pending for this queue does not make the
+		 * wait longer.
+		 */
+		if (!test_and_set_bit(qid, &dev->usb.rx_retry_mask) || !delay) {
+			delay = clamp_t(unsigned long, 2 * delay, 1,
+					MT76U_RX_RETRY_MAX);
+			dev->usb.rx_retry_delay[qid] = delay;
+		}
+
+		timer_reduce(&dev->usb.rx_retry, jiffies + delay);
+	}
 }
 
 static void
@@ -747,6 +768,7 @@ mt76u_process_rx_queue(struct mt76_dev *dev, struct mt76_queue *q)
 			mt76u_requeue_rx_entry(dev, q, urb, err);
 			break;
 		}
+		dev->usb.rx_retry_delay[qid] = 0;
 	}
 }
 
@@ -922,7 +944,9 @@ int mt76u_resume_rx(struct mt76_dev *dev)
 	 */
 	__mt76u_stop_rx(dev);
 
-	/* The timer is shut down here */
+	/* The timer is shut down here; the backoff starts over too */
+	dev->usb.rx_retry_mask = 0;
+	memset(dev->usb.rx_retry_delay, 0, sizeof(dev->usb.rx_retry_delay));
 	timer_setup(&dev->usb.rx_retry, mt76u_rx_retry, 0);
 
 	/* Unpoison every queue first, so that a failed submit leaves the

-- 
2.56.1

