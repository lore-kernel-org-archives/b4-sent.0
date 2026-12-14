From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Mon, 14 Dec 2026 11:57:54 -0500
Subject: [PATCH mt76 3/4] wifi: mt76: mt792x: do not reset the USB device
 during a system sleep
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-disp-5716648d-v1-3-1a1f97cb997e@proton.me>
References: <20261214-b4-disp-5716648d-v1-0-1a1f97cb997e@proton.me>
In-Reply-To: <20261214-b4-disp-5716648d-v1-0-1a1f97cb997e@proton.me>
To: Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>
Cc: linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-kernel@vger.kernel.org, Rosen Penev <rosenp@gmail.com>, 
 linux-mediatek@lists.infradead.org, linux-wireless@vger.kernel.org, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Sean Wang <sean.wang@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267471; l=6420;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=dHkMvEpPvyU8K5A1vfDQ177VAo/DA/dEeFbexFswNNQ=;
 b=BYE1vDAA9labEkAwDuQ25Bvw2VuWpxzKuwSOA/zvWxVUjuYR47YnbajDdpiPZC28ONL/tZQbQ
 +NwOBuPKNO2BGYbAySYujrW/E+NR+dl7E0vWBWFuFvXukXK8cObDo64
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A control request that keeps failing marks the bus hung and queues a
USB device reset. During a system sleep, that reset can be lost. When
the request fails in the chip reset queued by a failed suspend, the
device is suspended, and usb_lock_device_for_reset() refuses a
suspended device. When it fails in the resume callback, the PM core
holds the device lock while the callback runs, and
usb_lock_device_for_reset() gives up after 1 s. The callback runs
longer than that when the chip does not answer the HIF resume command
either. Nothing queues another reset, so the bus stays marked hung and
every register access is a no-op from then on.

When the reset does get the lock, it unbinds the driver while the
system is still resuming. wiphy_unregister() calls device_del() on the
wiphy device with the RTNL held. The PM core holds that device's lock
while wiphy_resume() waits for the RTNL, so the two can deadlock.

Queue the reset work on the freezable workqueue, so it runs after the
system sleep is over. Outside a system sleep, nothing changes.

Fixes: 161596f033e8 ("wifi: mt76: mt7921u: escalate broken USB transport to device reset")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter. "Before" is mt76 0519add28b3a,
"after" adds this patch. Each case was also run with a test build that
queues the work on system_long_wq (same result as "before"), and with
4/4 on top (same result as "after"). With 4/4 on top, the model in the
third case was set to stop answering MCU commands too.

A system sleep (s2idle, pm_test "devices"), three cases:

  the model does not answer the suspend command, and the suspend
  callback fails with -110:
      before:  the chip reset queued by the failed suspend runs while
               the device is suspended. Its first register read fails
               with -EHOSTUNREACH, the bus is marked hung and the USB
               reset is queued; usb_lock_device_for_reset() returns
               -EHOSTUNREACH. No port reset in the 70 s after the
               resume, and the chip id register reads 0
      after:   the reset work calls usb_lock_device_for_reset() 0.05 ms
               after "Restarting tasks: Starting". It returns 0, the
               port is reset, the driver probes again and the new
               interface reads the chip id

  the model answers the suspend command, and after that it answers no
  vendor request and no MCU command. The first vendor request in the
  resume callback times out, the bus is marked hung, the reset is
  queued, and the callback then waits 3 s for the HIF resume command:
      before:  usb_lock_device_for_reset() returns -EBUSY 1.008 s after
               the reset was queued. No port reset in the next 60 s,
               and the chip id register reads 0
      after:   the reset runs after the tasks are restarted, and the
               device comes back as above

  the model stops answering only vendor requests, so the callback
  returns 1 ms after it queued the reset. A test hook holds the PM
  core's thread for 5 s at the start of wiphy_resume():
      before:  the reset work gets the device lock and unbinds the
               driver. It blocks in device_del(), called from
               wiphy_unregister(). After the 5 s, the PM core's thread
               blocks on the first lock in wiphy_resume(). The resume
               does not finish (the test's watchdog fires after 90 s
               and shows both tasks blocked)
      after:   the reset runs after the tasks are restarted, the
               resume finishes, and the device comes back

In the second case, mac80211 cannot start the driver again in the
resume, and wiphy_resume() gives two warnings: "Hardware became
unavailable upon resume" in ieee80211_reconfig(), and the warning in
drv_stop() when the interface is then closed. Both happen before and
after this patch.

I could not reproduce the deadlock without the hook. I ran the last
case 20 times with no hook and without this patch: 5 times on mt76
0519add28b3a, and 15 on wireless-next cf8d283d5db6 (5 of them with
pm_async off). Each time, the reset work got the device lock about
16 ms after it was queued, wiphy_resume() had returned by then, and
the device came back. With hold times of 10, 30, 100 and 300 ms
instead of 5 s (3 runs each, on wireless-next), 10 ms gave no
deadlock, and 30 ms and longer deadlocked every time.

What this patch does not change: the chip reset queued by a failed
suspend still runs during the sleep and marks the bus hung there (seen
in the first case, before and after). The next two are by reading, not
run. A reset that finds the device lock held for over 1 s outside a
sleep is still dropped. And only mt76's own work waits for the thaw,
so if this work handed a reset to usb_queue_reset_device() just before
the freeze, that reset runs as before.

Outside a system sleep, the freezable workqueue runs the work as
before. The two 4/4 cases queue the reset with no sleep (at probe, and
with the interface up). They were also run with this patch alone: the
port is reset and the driver probes again, as before.
---
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index 4d4933601655..32ab9139527d 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
@@ -36,9 +36,14 @@ static void mt792xu_reset_work(struct work_struct *work)
 
 static void mt792xu_queue_usb_reset(struct mt792x_dev *dev, int err)
 {
-	/* schedule_work() fails once the teardown has disabled the work */
+	/* Use the freezable workqueue so that the reset does not run during
+	 * a system sleep: a suspended device is not reset, and until the
+	 * resume is over, the PM core holds the locks that the reset and its
+	 * unbind need. queue_work() fails once the teardown has disabled
+	 * the work.
+	 */
 	if (!atomic_xchg(&dev->usb_reset_pending, 1) &&
-	    schedule_work(&dev->usb_reset_work))
+	    queue_work(system_freezable_wq, &dev->usb_reset_work))
 		dev_warn(dev->mt76.dev,
 			 "USB transport access failed (%d), queueing device reset\n",
 			 err);

-- 
2.56.1

