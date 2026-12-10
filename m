From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Thu, 10 Dec 2026 03:44:20 -0500
Subject: [PATCH wireless-next 1/5] wifi: mt76: mt792x: disable reset_work
 and mac_work before USB unregister
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-disp-8f62f040-v1-1-787a36f1a1dc@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796892259; l=4288;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=DHpaMx4yXWxui2RuGhOJK7LqdvS+XzTyoXMvys+UlvI=;
 b=7Rt+V5/tbjos3aR5i6YTCQUxbgWcLhFHCYO6VgGZEP3qDK6jEAhd8u40s4KPVrWI7rPp0uCst
 5wGoCE/VBQxCCvnVV5DCRcpITlbI3KIeDvrrWT2E7wXCZ6IG1q9MC/5
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An MCU command that times out queues a chip reset. One such command is
the BSS deactivation sent when the interface is removed during
mt792xu_disconnect(). mt792x_stop() cancels mac_work before it waits
for reset_work, so a reset that succeeds during that wait starts
mac_work again. Nothing cancels it after that, and mt76_free_device()
frees the device while mac_work's timer is still pending:

  BUG: KASAN: use-after-free in __run_timers+0x823/0x880
  workqueue: cannot queue mt792x_mac_work [mt792x_lib] on wq phy0

Disable reset_work and mac_work at the top of mt792xu_disconnect(), as
mt7921_unregister_device() does for PCIe and SDIO. Drop the two later
cancel_work_sync() calls on reset_work. Moving the mac_work cancel in
mt792x_stop() to after the wait would not be enough: on mt7921u, the
MAC disable that mt792x_stop() sends after the wait can time out and
queue another reset.

Fixes: 0d2afe09fad5 ("mt76: mt7921: add mt7921u driver")
Fixes: c948b5da6bbe ("wifi: mt76: mt7925: add Mediatek Wi-Fi7 driver for mt7925 chips")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Notes:
    Tests 1 and 2 in the cover letter, on wireless-next 59b2054f5e1d. The
    model stops answering MCU commands until a WFSYS reset, which the chip
    reset runs. Both tests give the splat above without the series. Neither
    gives it with this patch alone, or with the series. Without the patch:
    - test 1, unbind: the BSS deactivation sent on interface removal times
      out and queues the reset. mt792x_stop() cancels mac_work and then
      waits for that reset, which starts mac_work again;
    - test 2, ifdown, then unbind 8 s later: the same timeout, hit during
      the ifdown, queues the reset, which runs while the interface goes
      down. mac_work then runs until the unbind. Without the series,
      kprobes counted 43 runs of mac_work over all of test 2,
      compared with 12 to 17 in tests 3 to 11.
    Cost: in test 1 the unbind takes about 6.1 s with the patch and 3.5 s
    without, measured from the unbind to the end of the WFSYS reset in
    mt792xu_cleanup(), one run each. Without the patch, the first timeout
    queues a reset that runs during the unbind and makes the model answer
    again, so the MAC disable that follows gets an answer. With the patch,
    that reset is rejected and the MAC disable times out too: two 3 s
    timeouts instead of one.
    The two cancel_work_sync() calls that the patch drops were added by
    commit 3c334603f0ec ("wifi: mt76: mt792x: defer the MCU shutdown past
    unregister on USB").
    mt7925u goes through the same function: built for mt7925u, not run.
---
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index d5a6fe33d09c..72c910973e91 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
@@ -501,6 +501,14 @@ void mt792xu_disconnect(struct usb_interface *usb_intf)
 	if (!dev)
 		return;
 
+	/* A chip reset that succeeds during the teardown would start mac_work
+	 * again, and nothing else would cancel it before the device is freed.
+	 * Wait for a running reset and reject the resets that an MCU timeout
+	 * queues from here on.
+	 */
+	disable_work_sync(&dev->reset_work);
+	disable_delayed_work_sync(&dev->mphy.mac_work);
+
 	mutex_lock(&dev->mt76.mutex);
 	set_bit(MT76_RESET, &dev->mphy.state);
 	mutex_unlock(&dev->mt76.mutex);
@@ -513,7 +521,6 @@ void mt792xu_disconnect(struct usb_interface *usb_intf)
 		set_bit(MT76_MCU_RESET, &dev->mphy.state);
 		wake_up(&dev->mt76.mcu.wait);
 		skb_queue_purge(&dev->mt76.mcu.res_q);
-		cancel_work_sync(&dev->reset_work);
 		set_bit(MT76_REMOVED, &dev->mphy.state);
 		return;
 	}
@@ -523,7 +530,6 @@ void mt792xu_disconnect(struct usb_interface *usb_intf)
 	set_bit(MT76_MCU_RESET, &dev->mphy.state);
 	wake_up(&dev->mt76.mcu.wait);
 	skb_queue_purge(&dev->mt76.mcu.res_q);
-	cancel_work_sync(&dev->reset_work);
 	if (!is_connac2(&dev->mt76))
 		mt792x_reset_vif_work_cancel(dev);
 	mt792xu_cleanup(dev);

-- 
2.56.1

