From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Mon, 14 Dec 2026 11:57:24 -0500
Subject: [PATCH mt76] wifi: mt76: usb: keep MCU queue frames off the main
 RX list
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-disp-c4227468-v1-1-f1c97e5d19e4@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CQAwAv0J6tglbyiJ+xXhglwI1EckWDQnh7
 656nElmdjBJKgaXYockbzV9zhncqYA4dfMoqH1moJK8I8cYGHu1BSMTNezPGOq6kthWLG2AnC1
 JBt1+yys81sbD7W/tFe4S1+8NjuMD2LaKknoAAAA=
X-Change-ID: 20261214-b4-disp-c4227468-b553ec934e9b
To: Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: linux-mediatek@lists.infradead.org, Filip Bakreski <phial@phiality.com>, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, linux-wireless@vger.kernel.org, 
 Sean Wang <sean.wang@mediatek.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267443; l=5706;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=kHdBEGPZddLepQ54Vs0R022bSBf3DVMPjRSJdzJHdKc=;
 b=CNGIoejb9j5u/BIoZEfOmx+eZA+ynZc7Eh5nhQJJQvqfA7oG9nhE+OikoQrqGNP/Q0E2ZKzig
 sXE3ueGfpBMBOGFagNDwjnw/p37KoM7sZsLuKXbYbPPYVCpfoElLIav
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The main RX queue is now run by a threaded NAPI and the MCU RX queue
by the rx worker, but mt76u_process_rx_entry() still hands every frame
to the driver as a main-queue frame. When the driver passes a frame
from the MCU endpoint on to mt76_rx(), the rx worker adds it to
rx_skb[MT_RXQ_MAIN] while the NAPI thread takes frames off that list
in mt76_rx_poll_complete(). The two share no lock. The frame also
stays on that list until the next poll of the main queue, past the end
of the RCU section in which its wcid was looked up. Before the
threaded NAPI, it stayed there until the next run of the rx worker.

Hand each frame to the driver with the id of its own queue, and deliver
the frames on the MCU queue's list from the rx worker.

Fixes: 5323d3e50c20 ("wifi: mt76: mt76u: use a threaded NAPI for the RX path")
Cc: stable@vger.kernel.org # 7.3.x
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Tested on mt76 0519add28b3a, with a software model of the MT7921U
(raw_gadget on dummy_hcd) under KASAN. The model sends data frames
(PKT_TYPE_NORMAL) on the data endpoint, on the MCU endpoint, or on
both at once. A test-only counter wraps the append in
mt76_rx_release_amsdu() and the dequeue loop in
mt76_rx_poll_complete(). It counts each time a task enters one of the
two while another task is inside one of them for the same list (an
"overlap" below). The counter takes a spinlock of its own at each
entry. "Delivered" below means taken off the list in
mt76_rx_poll_complete(); mac80211 drops these frames after that.

  10 frames on the MCU endpoint while the main queue is idle, then one
  frame on the data endpoint:
      before:  300 ms later, none of the 10 is delivered and the main
               queue's NAPI has not polled. After the data frame, all
               11 are delivered
      after:   300 ms later, the 10 are delivered, from the MCU
               queue's list
  20000 frames on each endpoint at once, three runs:
      before:  462 overlaps, and 5719 of the 40000 frames delivered;
               644 overlaps, and 12718 delivered; in the third run,
               45 ms after sending starts, "BUG: KASAN:
               slab-out-of-bounds in mt76_rx_complete" in the NAPI
               thread, with the first line of a general protection
               fault printed inside that report
      after:   no overlap, 40000 of 40000 delivered and no kernel
               report, in each of the three runs

Two test builds each undo one half of the patch. With MT_RXQ_MAIN
passed to the driver again, the overlaps come back: 611 with 2000
frames on each endpoint and a 200 us delay in the append. Under that
load, "before" has 478 and "after" none. With the delivery taken out
of the rx worker, the 10 frames from the first case stay on the MCU
queue's list.

With the model's MCU responses on the MCU endpoint, probe and an MCU
command work as before.

The tests ran before the mt76 tree moved to b46b0a6506b6. The patch is
rebased on it with no change, and the cases were run again there,
without the two test builds. After: the same results, with three runs
of the 20000-frame case, one of them stacked with six other mt76
fixes. Before: the 10 frames wait as above. Of two 20000-frame runs,
one had 498 overlaps and 19455 of the 40000 frames delivered. The
other ended with "BUG: KASAN: use-after-free in mt76_rx_complete" in
the NAPI thread, 0.58 s after sending started.

The wcid part of the commit message comes from reading the code: the
test frames have no station.

Not tested: a real adapter. I worked out which adapters send such
frames by reading the code, plus one read of a register and of debugfs
on one adapter. The three USB drivers with an MCU RX queue (mt7663u,
mt7921u, mt7925u) pass a normal frame, and an RX event that carries a
frame, on to mt76_rx() from either queue. mt7921u and mt7925u set
MT_WFDMA_HOST_CONFIG_USB_RXEVT_EP4_EN at probe and in the chip reset,
which moves the events to the data endpoint. It is not set again after
a failed init attempt (mt792xu_init_reset()) or in the resume
callback; I do not know whether the chip keeps it then. On the one
MT7921AU I could read, the bit was set and no URB on the MCU queue had
completed since the queue was last started. mt7663u has no
such setting: the MCU RX queue was added for it (94e1cfa890b7), and
the rule that turns an RX event with flag 1 into a frame came in
with mt7663 support (f40ac0f3d3c0). I have no mt7663u to test.
---
 drivers/net/wireless/mediatek/mt76/usb.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index a8e4fcdf893c..9e32bd0c0723 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -641,7 +641,7 @@ mt76u_process_rx_entry(struct mt76_dev *dev, struct mt76_queue *q,
 	mt76u_rx_set_bufs(q, urb, bufs, nsgs);
 
 	skb_mark_for_recycle(skb);
-	dev->drv->rx_skb(dev, MT_RXQ_MAIN, skb, NULL);
+	dev->drv->rx_skb(dev, q - dev->q_rx, skb, NULL);
 }
 
 static void mt76u_complete_rx(struct urb *urb)
@@ -780,6 +780,11 @@ static void mt76u_rx_worker(struct mt76_worker *w)
 			continue;
 
 		mt76u_process_rx_queue(dev, &dev->q_rx[i]);
+
+		/* The NAPI poll takes frames off the main queue's list only */
+		local_bh_disable();
+		mt76_rx_poll_complete(dev, i, NULL);
+		local_bh_enable();
 	}
 	rcu_read_unlock();
 }

---
base-commit: b46b0a6506b6880c791b38c115ee236fcba2d65d
change-id: 20261214-b4-disp-c4227468-b553ec934e9b

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

