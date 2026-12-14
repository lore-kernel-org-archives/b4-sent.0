From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Mon, 14 Dec 2026 11:56:21 -0500
Subject: [PATCH mt76 1/2] wifi: mt76: usb: do not unpoison RX URBs that
 were not poisoned
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-disp-1d84e865-v1-1-268c582a7712@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267381; l=10135;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=EOPypRbJ2TZrWodHeOTXqdWIEgmgeXoaquSPwilDsNE=;
 b=/7XRLu4n1SzbXRU3pu+gjnrdxNBqLASrf0P24mJyKWhZ1qmpFUAWj7a/yBrwrH+5tHBhP4NzO
 bdTcsvKjc6iCNLCmrTQwjiXMtXVd+q5AaPDZAUBjanE+lpi3Et3kElY
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt76u_resume_rx() unpoisons every RX URB, which is right only after
mt76u_stop_rx() has poisoned them. When the suspend command to the chip
fails, the mt7921u, mt7925u and mt7663u suspend callbacks return an
error before they call mt76u_stop_rx(). For a system sleep, the USB
core ignores that error, suspends the device and flushes its endpoints.
On resume, unpoisoning takes the poison count of the main queue's URBs
to -1. usb_submit_urb() then refuses them with -EPERM, so
mt76u_resume_rx() returns at that point. A chip reset leaves the count
at -1 again, so RX stays dead until the driver is bound again. Two
stops before one resume leave the count at 1, with the same result.
The second stop also parks a worker that is already parked, and
kthread_park() warns about that. A resume that fails on the main queue
has the same result for the MCU queue: it returns before it unpoisons
the MCU queue.

With no stop before it, mt76u_resume_rx() also sets up the RX retry
timer while it may be pending.

Track whether RX is stopped, under a mutex: the PM callbacks, the reset
work and the init work all stop and resume RX, and a failed suspend of
mt7921u or mt7925u queues a reset. mt76u_stop_rx() does nothing when RX
is already stopped. mt76u_resume_rx() first stops RX if it is not
stopped yet, which also shuts the timer down. It unpoisons every queue
before it submits any. When a submit fails, it leaves RX stopped again
for the next resume.

Fixes: 1d54bc27165d ("mt76: mt76u: resume all rx queue in mt76u_resume_rx")
Fixes: d0846f0867f3 ("mt76: mt7663u: introduce suspend/resume to mt7663u")
Fixes: df3e4143ba8a ("mt76: mt7921u: add suspend/resume support")
Fixes: c948b5da6bbe ("wifi: mt76: mt7925: add Mediatek Wi-Fi7 driver for mt7925 chips")
Fixes: 9812070fea25 ("wifi: mt76: usb: retry a refused RX submit from a timer")
Cc: stable@vger.kernel.org # 7.3.x
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter. "Before" is mt76 0519add28b3a.
"After" is this patch and 2/2; the first case and the last one were
also run with this patch alone, with the same result.

A system sleep (s2idle, pm_test "devices") where the model does not
answer the suspend command. Before and after, the suspend callback
fails with -110 and the sleep goes ahead. All 128 URBs of each RX
queue are given back with -ESHUTDOWN, with no mt76u_stop_rx() before
that. Then, in mt7921u_resume():

  before:  mt76u_resume_rx() returns -EPERM ("resume error -1"),
           urb->reject of the main queue's URBs reads -1, no URB is in
           flight on either queue, and the model cannot send (0 of 10
           events)
  after:   it returns 0, 128 URBs are in flight on each queue, and 10
           of 10 events are delivered

The other cases were run with a test hook that calls the two
functions:

  the RX URBs killed, mt76u_resume_rx(), then a stop and a resume as
  the chip reset does them:
      before:  both resumes return -EPERM, nothing is delivered
      after:   both return 0, every event delivered
  two stops, then one resume:
      before:  the second stop gives the kthread_park() warning, the
               resume returns -EPERM, nothing is delivered
      after:   no warning, the resume returns 0, every event delivered
  a resume whose sixth submit on the main queue fails with -ENOMEM:
      before:  5 URBs are in flight on the main queue, the MCU queue's
               URBs stay poisoned and the rx worker parked. "rx urb
               mismatch" is printed after six frames. The next stop
               gives the kthread_park() warning and the next resume
               returns -EPERM
      after:   no URB is in flight and RX is stopped. The next stop
               prints nothing, the next resume returns 0, and every
               event is delivered
  mt76u_resume_rx() with no stop before it while frames arrive, then
  a stop and a resume:
      before:  the first resume returns -EBUSY with the USB core's
               "URB submitted while active" warning, and the main
               queue's urb->reject reads -1. The second returns -EPERM
               and nothing is delivered
      after:   both return 0. One of the 310 frames sent while this
               goes on is lost, and every event after the second
               resume is delivered
  mt76u_resume_rx() with no stop before it while every submit on the
  main queue is refused with -EAGAIN, so that the retry timer is
  pending, on a kernel with CONFIG_DEBUG_OBJECTS_TIMERS:
      before:  an "ODEBUG: init active" report for a timer_list object
               with the hint mt76u_rx_retry, and the resume returns
               -EBUSY
      after:   no such report, the resume returns 0

A test build with no stop in mt76u_resume_rx() fails the first of the
hook cases again.

Not run: the reset work racing with the resume callback, which is the
case the mutex is for. In the sleep case, the failed suspend queues a
chip reset, but that reset does not get to mt76u_stop_rx(). It runs
while the device is suspended, and its first register read fails with
-EHOSTUNREACH. The bus is marked hung and a USB device reset is
queued, and no port reset follows in the 21 s or more that the test
runs after the resume. This is the same before and after this patch.

mt76u_stop_rx() can print "rx urb mismatch" once when frames arrive
while it runs: it poisons the URBs in ring order, and a later one can
complete with data in the meantime. The stop that mt76u_resume_rx()
now does is the same code. It printed the line in one run here: a
resume on live RX with the retry timer pending. The line is older than
these patches: on wireless-next 59b2054f5e1d, an unbind with frames
arriving printed it in 3 of 8 runs. When the resume callback calls
mt76u_resume_rx(), no frames arrive during its stop, since the USB
core has flushed the endpoints.

The last Fixes: tag names the commit as it is in the mt76 tree. The
bug is older than v7.3, but this patch needs the retry timer, which is
tagged for 7.3.x. So the stable tag names 7.3.x too.
---
 drivers/net/wireless/mediatek/mt76/mt76.h |  2 ++
 drivers/net/wireless/mediatek/mt76/usb.c  | 59 ++++++++++++++++++++++++++-----
 2 files changed, 52 insertions(+), 9 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt76.h b/drivers/net/wireless/mediatek/mt76/mt76.h
index c5730defd102..117149052371 100644
--- a/drivers/net/wireless/mediatek/mt76/mt76.h
+++ b/drivers/net/wireless/mediatek/mt76/mt76.h
@@ -713,6 +713,8 @@ struct mt76_usb {
 	struct mt76_worker status_worker;
 	struct mt76_worker rx_worker;
 	struct timer_list rx_retry;
+	struct mutex rx_mutex;	/* RX stop and resume; protects rx_stopped */
+	bool rx_stopped;
 
 	struct work_struct stat_work;
 
diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index a8e4fcdf893c..8701433196ef 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -714,7 +714,7 @@ mt76u_requeue_rx_entry(struct mt76_dev *dev, struct mt76_queue *q,
 {
 	unsigned long flags;
 
-	/* -EPERM: poisoned by mt76u_stop_rx(); -ENODEV: the device is gone */
+	/* -EPERM: the URB is poisoned; -ENODEV: the device is gone */
 	if (err != -EPERM && err != -ENODEV)
 		dev_err_ratelimited(dev->dev, "rx urb submit failed: %d\n",
 				    err);
@@ -863,11 +863,14 @@ static void mt76u_free_rx(struct mt76_dev *dev)
 		mt76u_free_rx_queue(dev, &dev->q_rx[i]);
 }
 
-void mt76u_stop_rx(struct mt76_dev *dev)
+/* Poison every RX URB, shut the retry timer down, then wait for any poll
+ * they may have started
+ */
+static void mt76u_poison_rx(struct mt76_dev *dev)
 {
 	int i;
 
-	mt76_worker_disable(&dev->usb.rx_worker);
+	lockdep_assert_held(&dev->usb.rx_mutex);
 
 	mt76_for_each_q_rx(dev, i) {
 		struct mt76_queue *q = &dev->q_rx[i];
@@ -887,30 +890,67 @@ void mt76u_stop_rx(struct mt76_dev *dev)
 	if (dev->napi_dev)
 		napi_synchronize(&dev->napi[MT_RXQ_MAIN]);
 }
+
+static void __mt76u_stop_rx(struct mt76_dev *dev)
+{
+	if (dev->usb.rx_stopped)
+		return;
+
+	mt76_worker_disable(&dev->usb.rx_worker);
+	mt76u_poison_rx(dev);
+	dev->usb.rx_stopped = true;
+}
+
+void mt76u_stop_rx(struct mt76_dev *dev)
+{
+	mutex_lock(&dev->usb.rx_mutex);
+	__mt76u_stop_rx(dev);
+	mutex_unlock(&dev->usb.rx_mutex);
+}
 EXPORT_SYMBOL_GPL(mt76u_stop_rx);
 
 int mt76u_resume_rx(struct mt76_dev *dev)
 {
-	int i;
+	int i, err = 0;
 
-	/* mt76u_stop_rx() shut the timer down */
+	mutex_lock(&dev->usb.rx_mutex);
+
+	/* RX is not always stopped here: after a failed suspend, the USB core
+	 * has flushed the URBs with no stop before it, and the reset work may
+	 * have resumed RX since. Stop it, so that every URB is poisoned once
+	 * and goes out again below.
+	 */
+	__mt76u_stop_rx(dev);
+
+	/* The timer is shut down here */
 	timer_setup(&dev->usb.rx_retry, mt76u_rx_retry, 0);
 
+	/* Unpoison every queue first, so that a failed submit leaves the
+	 * poison counts equal
+	 */
 	mt76_for_each_q_rx(dev, i) {
 		struct mt76_queue *q = &dev->q_rx[i];
-		int err, j;
+		int j;
 
 		for (j = 0; j < q->ndesc; j++)
 			usb_unpoison_urb(q->entry[j].urb);
+	}
 
+	mt76_for_each_q_rx(dev, i) {
 		err = mt76u_submit_rx_buffers(dev, i);
-		if (err < 0)
-			return err;
+		if (err < 0) {
+			/* Leave RX stopped for the next resume */
+			mt76u_poison_rx(dev);
+			goto out;
+		}
 	}
 
+	dev->usb.rx_stopped = false;
 	mt76_worker_enable(&dev->usb.rx_worker);
+out:
+	mutex_unlock(&dev->usb.rx_mutex);
 
-	return 0;
+	return err;
 }
 EXPORT_SYMBOL_GPL(mt76u_resume_rx);
 
@@ -1272,6 +1312,7 @@ int __mt76u_init(struct mt76_dev *dev, struct usb_interface *intf,
 
 	INIT_WORK(&usb->stat_work, mt76u_tx_status_data);
 	timer_setup(&usb->rx_retry, mt76u_rx_retry, 0);
+	mutex_init(&usb->rx_mutex);
 
 	usb->data_len = usb_maxpacket(udev, usb_sndctrlpipe(udev, 0));
 	if (usb->data_len < 32)

-- 
2.56.1

