From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Sun, 13 Dec 2026 08:52:07 -0500
Subject: [PATCH wireless-next] wifi: mt76: mt792x: tear down the device
 when disconnect cancels the init work
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-disp-265a8e92-v1-1-c1b4b8ad2039@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/z2Nyw7CIBBFf6WZtWOAvhtj/A/jAuigGPsQqJqY/
 rtUG5d3JuecN3hyljw0yRscPay3Qx8H3ySgL7I/E9o2bhBMFFzwFFWGrfUjiiKXFdUiHkrOTG0
 qpQVEbHRk7OurPMLTOrqR99jTK8Dp9/aTupIOi3YFHN2nmA4r1UVCftNNslvL7F+uTCEMyxg+O
 DIsq1KmheGSt/owuiEM/baj/SJW0hPqoetsaJK8VoLlmcmJt3Ca5w8yqvmx+gAAAA==
X-Change-ID: 20261213-b4-disp-265a8e92-b4710f9f8bc2
To: Felix Fietkau <nbd@nbd.name>, Ryder Lee <ryder.lee@mediatek.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: Hao Zhang <hao.zhang@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Mingyen Hsieh <mingyen.hsieh@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, Deren Wu <deren.wu@mediatek.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, linux-wireless@vger.kernel.org, 
 Viktor Pashaiev <w.paszajew@gmail.com>, linux-kernel@vger.kernel.org, 
 Quan Zhou <quan.zhou@mediatek.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797169926; l=5151;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=Lsf7H6WN0o+JkwWjleEIAMoP883X+ao0ujqoTlINm1Y=;
 b=D4sToBP/Dvqz5UUhB19JkajSaSXjNcDWvC1iucuYX2+15r7f9q97VBAa6PvY0cQnBEU3eUdZX
 1JyDlygndaRDLZABkQUjhnIUa0Va6xU+iJg/o7e9krmznGtyYTthFCm
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt792xu_disconnect() returns early when MT76_STATE_INITIALIZED is clear,
which means it cancelled the init work before the work ran: an unbind
or a driver unload right after probe. Probe has already submitted the
RX URBs, and with soft_unbind the USB core does not kill them while
the device is attached. The early return leaves them live and leaks the
device. devres then frees the RX queue entries, so mt76u_complete_rx()
reads freed memory when the device sends data, and after a module
unload, the next giveback of those URBs calls into the unloaded module.

Drop the early return. mt76_unregister_device() does nothing for a
device that was not registered, and the rest of the teardown only
touches what probe set up. The PCIe and SDIO remove paths have no such
check.

Fixes: 1c71e03afe4b ("mt76: mt7921: move mt7921_init_hw in a dedicated work")
Fixes: c948b5da6bbe ("wifi: mt76: mt7925: add Mediatek Wi-Fi7 driver for mt7925 chips")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
This goes on top of "wifi: mt76: mt792x: stop deferred work before a
USB device is freed":
https://lore.kernel.org/linux-wireless/20261210-b4-disp-8f62f040-v1-0-787a36f1a1dc@proton.me/
It needs 1/5 of that series to apply. It also needs 4/5: the teardown
that now runs does register I/O, and without 4/5 a control request that
times out there can queue the USB reset work after it was cancelled.

Seen on a software model of the MT7921U (raw_gadget on dummy_hcd)
under KASAN, with the window between probe and the init work forced
open: a work item that does not sleep holds a CPU's worker pool
(workqueue.cpu_intensive_thresh_us=0), the driver is loaded by a task
pinned to that CPU, and the interface is unbound through sysfs as soon
as the load returns.

  before: the unbind returns in 8 ms and the queues stay up. The first
          event the device writes gives "BUG: KASAN:
          slab-use-after-free in mt76u_complete_rx", an 8-byte read
          of memory freed under devres_release_all(). The series above
          alone gives the same report.
  before, the modules then unloaded and the device unplugged: rmmod
          works, and the unplug gives "Oops: int3" with the instruction
          pointer one byte past the old address of mt76u_complete_rx(),
          called from __usb_hcd_giveback_urb(). Freed module text is
          filled with INT3 here.
  after:  no report in either case. mt76u_queues_deinit() and
          mt76_free_device() run once, the device's writes are not
          picked up, the modules unload, and a second load probes the
          device and registers wlan0 again.

An unbind after the init work has run takes the full teardown path
before and after the patch.

I have not seen the window open by itself. A CPU that is busy with
another work item is not enough: a per-CPU pool starts the pending work
once the running one has used workqueue.cpu_intensive_thresh_us of CPU
time. That is 10 ms on the x86 machine I ran this on, and the kernel
scales it up to 1 s on slower CPUs. What is left is an unbind that
comes between probe queuing the work and the worker starting it. The
ways I found to cause that unbind: by root (sysfs, rmmod), by a usbfs
user with write access to the device node, or by a USB reset of the
device that happens to come at that moment. By reading, a real unplug
in that window only leaks: the core kills the URBs first.

mt7925u goes through the same function. It was read, not run.
---
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 10 +++-------
 1 file changed, 3 insertions(+), 7 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index a897d9f4807f..4d4933601655 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
@@ -523,14 +523,10 @@ void mt792xu_disconnect(struct usb_interface *usb_intf)
 	cancel_work_sync(&dev->init_work);
 	mt76_worker_disable(&dev->mt76.tx_worker);
 	mt792xu_reset_work_cleanup(dev);
-	if (!test_bit(MT76_STATE_INITIALIZED, &dev->mphy.state)) {
-		set_bit(MT76_MCU_RESET, &dev->mphy.state);
-		wake_up(&dev->mt76.mcu.wait);
-		skb_queue_purge(&dev->mt76.mcu.res_q);
-		set_bit(MT76_REMOVED, &dev->mphy.state);
-		return;
-	}
 
+	/* Even if the init work did not run, probe has submitted the RX
+	 * URBs, so the queues have to be torn down.
+	 */
 	mt76_unregister_device(&dev->mt76);
 
 	set_bit(MT76_MCU_RESET, &dev->mphy.state);

---
base-commit: 59b2054f5e1d7f845a07df1504977a05a0c34e8a
change-id: 20261213-b4-disp-265a8e92-b4710f9f8bc2
prerequisite-message-id: <20261210-b4-disp-8f62f040-v1-0-787a36f1a1dc@proton.me>
prerequisite-patch-id: 808b910b83bb755139b72f309acc5f57eb97002d
prerequisite-patch-id: 5907f704d8989994d25362e4abf85b32a8e9d946
prerequisite-patch-id: c7eaabe384a9290d85c7f08338e3b296f47ff65b
prerequisite-patch-id: e23f09b09a723f527def802347efd7f966e0778e
prerequisite-patch-id: f6a2a2334e5ba243286bbc63c8f1d2ffc6b385f9

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

