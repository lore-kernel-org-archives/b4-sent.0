From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Thu, 10 Dec 2026 03:44:22 -0500
Subject: [PATCH wireless-next 3/5] wifi: mt76: mt7921u: stop scan_work and
 the ROC timer before unregister
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-disp-8f62f040-v1-3-787a36f1a1dc@proton.me>
References: <20261210-b4-disp-8f62f040-v1-0-787a36f1a1dc@proton.me>
In-Reply-To: <20261210-b4-disp-8f62f040-v1-0-787a36f1a1dc@proton.me>
To: Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: Hao Zhang <hao.zhang@mediatek.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, Rong Yan <rong.yan@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-mediatek@lists.infradead.org, 
 Matthias Brugger <matthias.bgg@gmail.com>, Leon Yen <leon.yen@mediatek.com>, 
 linux-kernel@vger.kernel.org, Nelson Yu <nelson.yu@mediatek.com>, 
 Mingyen Hsieh <mingyen.hsieh@mediatek.com>, linux-wireless@vger.kernel.org, 
 Deren Wu <deren.wu@mediatek.com>, 
 Devin Wittmayer <lucid_duck@justthetip.ca>, 
 Quan Zhou <quan.zhou@mediatek.com>, Viktor Pashaiev <w.paszajew@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796892259; l=4342;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=cRLyVAnwVEjFPHDAhaFPS7YN5UfSrRlLssmUl5KhQGY=;
 b=VfsgPFuwjBNbb2X+LdJ434mK96iuZnGHId1Z9M16AJwdoiFSmsEjGwi1bwc3cqCHp6EnOxvhm
 2XfOl+djs8vCWFSxqhuj9BAJUr2qpAsB5ofzfDq+/nVZNZ3NGbKmYl/
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Unsolicited MCU events arm scan_work and the remain-on-channel (ROC)
timer. Both queue work on the mac80211 workqueue. On USB, nothing in
the teardown stops either one: nothing cancels scan_work, and the ROC
timer is stopped only when a ROC that mac80211 asked for is aborted. On
unbind, RX also runs until mt792xu_cleanup(), so events keep arming
them. A timer then fires after the workqueue, or the device, is gone:

  BUG: KASAN: slab-use-after-free in __queue_work+0xf03/0x15b0
  workqueue: cannot queue mt7921_roc_work [mt7921_common] on wq phy0

Before mt792xu_disconnect() runs, set mcu_events_stopped, stop
scan_work, the ROC timer and roc_work, and free the queued scan events.
mcu_events_stopped comes from commit c5e22045ee33 ("wifi: mt76: mt7921:
quiesce work before unregistering"). PCIe and SDIO stop the same work
on removal.

Fixes: 0d2afe09fad5 ("mt76: mt7921: add mt7921u driver")
Fixes: 034ae28b56f1 ("wifi: mt76: mt7921: introduce remain_on_channel support")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Notes:
    Tests 5 to 8 in the cover letter. The model sends unsolicited events up
    to the teardown (on unplug, the USB core stops rx before it calls the
    disconnect):
    - SCHED_SCAN_DONE every 20 ms, then unbind (test 6): KASAN UAF in
      __run_timers and "cannot queue mt7921_scan_work" without the series;
      with the series, neither line. With an unplug (test 5) there is no
      splat without the series either;
    - ROC grants of 150 ms each, which no ROC request asked for, then
      unplug (test 7): the splat above without the series. With an unbind
      (test 8): the same workqueue line, and KASAN UAF in __run_timers.
      With the series, neither test gives a splat.
    A kprobe on mt76_free_device() read the length of scan_event_list.
    With this patch minus its skb_queue_purge() call, it read 5 in test 5
    and 4 in test 6; with the call, 0.
    Test 6 also leaves 1 to 3 pages in an rx page pool
    (page_pool_release_retry()). That happened in 6 of 8 runs without the
    series, 1 of 2 with only 1/5 applied, 1 of 2 with 1/5 and 2/5, 0 of 2
    with 1/5 to 3/5 and 0 of 8 with 1/5 to 4/5.
    mt7921_unregister_device() itself cannot be called from the USB
    disconnect. Its PM wake step schedules NAPI on every rx queue, and USB
    has no NAPI on the MCU queue. It also unregisters from mac80211 before
    the USB steps that mt792xu_disconnect() runs.
    The mcu_events_stopped step and the three cancels are the same as in
    mt7921_unregister_device(). They are repeated here, not moved to a
    shared helper, to keep this fix inside the USB driver.
---
 drivers/net/wireless/mediatek/mt76/mt7921/usb.c | 24 +++++++++++++++++++++++-
 1 file changed, 23 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7921/usb.c b/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
index 90b9bdf15e9a..41bce4802e5f 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
@@ -328,6 +328,28 @@ static int mt7921u_resume(struct usb_interface *intf)
 }
 #endif /* CONFIG_PM */
 
+static void mt7921u_disconnect(struct usb_interface *usb_intf)
+{
+	struct mt792x_dev *dev = usb_get_intfdata(usb_intf);
+
+	if (dev) {
+		/* Same steps as PCIe and SDIO on removal. Reject unsolicited
+		 * MCU events, then stop the work and the timer that earlier
+		 * events armed. Free the scan events still queued.
+		 */
+		spin_lock_bh(&dev->mcu_event_lock);
+		dev->mcu_events_stopped = true;
+		spin_unlock_bh(&dev->mcu_event_lock);
+
+		cancel_delayed_work_sync(&dev->phy.scan_work);
+		skb_queue_purge(&dev->phy.scan_event_list);
+		timer_shutdown_sync(&dev->phy.roc_timer);
+		cancel_work_sync(&dev->phy.roc_work);
+	}
+
+	mt792xu_disconnect(usb_intf);
+}
+
 MODULE_DEVICE_TABLE(usb, mt7921u_device_table);
 MODULE_FIRMWARE(MT7921_FIRMWARE_WM);
 MODULE_FIRMWARE(MT7921_ROM_PATCH);
@@ -336,7 +358,7 @@ static struct usb_driver mt7921u_driver = {
 	.name		= KBUILD_MODNAME,
 	.id_table	= mt7921u_device_table,
 	.probe		= mt7921u_probe,
-	.disconnect	= mt792xu_disconnect,
+	.disconnect	= mt7921u_disconnect,
 #ifdef CONFIG_PM
 	.suspend	= mt7921u_suspend,
 	.resume		= mt7921u_resume,

-- 
2.56.1

