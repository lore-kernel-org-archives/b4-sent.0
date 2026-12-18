From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 17:44:23 -0500
Subject: [PATCH mt76 1/2] wifi: mt76: mt7921, mt7925: do not fail a ROC
 cancel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-8829d1e7-v1-1-caf25d4010f6@proton.me>
References: <20261218-b4-disp-8829d1e7-v1-0-caf25d4010f6@proton.me>
In-Reply-To: <20261218-b4-disp-8829d1e7-v1-0-caf25d4010f6@proton.me>
To: Felix Fietkau <nbd@nbd.name>, Ryder Lee <ryder.lee@mediatek.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Leon Yen <leon.yen@mediatek.com>, 
 Quan Zhou <quan.zhou@mediatek.com>, linux-wireless@vger.kernel.org, 
 Deren Wu <deren.wu@mediatek.com>, Viktor Pashaiev <w.paszajew@gmail.com>, 
 Sean Wang <sean.wang@mediatek.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Ming Yen Hsieh <mingyen.hsieh@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797633862; l=6984;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=SiUqw/AeIDe5IHnUglFWqxhts4inUFE1wkmW4qpwb0I=;
 b=tv3eu/Vlwr7zw7IiVxMmSGLETuNVUDwEejOWlZCABFkmhy4/AKrkfsyciTqSxBQd2a84k0n0s
 +RsFsPYrbWpBL0k/QMSSoXDHERkI159cNUULdNnkRGFwwNWClz4gmds
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7921_cancel_remain_on_channel() and mt7925_cancel_remain_on_channel()
drop the driver's ROC state, then return the error from the firmware
abort command. On an error, ieee80211_cancel_roc() hits its
WARN_ON_ONCE and keeps the ROC on its list. The driver does not report
the end of that ROC later, so it stays there. The next scan on the
wiphy is then deferred: it is accepted but never ends. Later scans get
-EBUSY. The ROC ends when its interface goes down, when the system
suspends, or when a second cancel comes.

Send the abort and return 0 whatever it returns.
mt76_cancel_remain_on_channel() always returns 0 too. A device that
missed the abort may stay on the ROC channel until the ROC time ends.

Fixes: 034ae28b56f1 ("wifi: mt76: mt7921: introduce remain_on_channel support")
Fixes: c948b5da6bbe ("wifi: mt76: mt7925: add Mediatek Wi-Fi7 driver for mt7925 chips")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
The abort command fails when the bus is hung (-EIO), when a USB
transfer fails, when the command cannot be allocated, and on mt7925
when the firmware does not answer (-ETIMEDOUT).

Run on a software model of the MT7921U (raw_gadget on dummy_hcd) under
KASAN and lockdep. The kernel is 7.4-rc7, built from mainline at
93204efc930b, with its own cfg80211 and mac80211. I built the mt7921u
modules from the mt76 tree at 5b05cc15b1f4, with and without this
patch. The model answers a ROC request with a grant event and logs
every ROC command it gets. A modified dummy_hcd fails one transfer on
the command endpoint with -EPROTO. The fault is armed after
READY_ON_CHANNEL. Kprobes show that the failed transfer is the abort
sent from the cancel op. The first value in each result is what the
cancel returned.

  The abort fails. A 3000 ms ROC on 2437 MHz, and its cancel about
  0.5 s after READY_ON_CHANNEL. Then two scans, each with a wait of
  up to 15 s for its end. Then "ip link set <if> down", up, and a
  third scan.
    before:  -71, and one WARNING inside the cancel:
               WARNING: net/mac80211/offchannel.c:759 at
               ieee80211_cancel_roc+0x3e9/0x540 [mac80211]
             No expiry event for the ROC. The first scan returns 0,
             never reaches the device, and has no end event in 15 s.
             The second scan returns -16. Taking the link down sends
             the expiry event, 22 s after the cancel, and reports the
             first scan as aborted. The third scan works
    after:   0. The abort itself still fails with -71. No kernel
             report. The expiry event comes at once. The three scans
             return 0 and end with results

  The same, without this patch but with the mt7921_abort_roc() hunk
  from [1]. That hunk returns 0 early when MT76_REMOVED is set.
    result:  the same as before. A failed command transfer does not
             set the flag

  The cancel sent again, without the patch. The first cancel as
  above, a second one with the same cookie 2.5 s later, then a scan.
    result:  -71 and the WARNING, then 0. The second cancel sends
             nothing to the device, since the driver's ROC bit is
             already clear. The expiry event comes, and the scan works

  A cancel that works, before and after: 0, the device gets the
  abort, the expiry event comes, no kernel report, and the next scan
  works.

Each case was run once. KASAN and lockdep print nothing in any run.

What the patch gives up. A device that still works and missed the
abort may stay on the ROC channel until the ROC time ends, while
mac80211 treats the ROC as ended. In the "after" run, the model never
got the abort, and the cancel still returned 0. User space also no
longer gets the error from the cancel. User space could not use the
error to send the abort again: without the patch, a second cancel
returns 0 and sends no new abort, as the run above shows.

By inspection, not run:
  - On mt7921, 0 from the cancel never meant that the firmware had
    left the channel: mt7921_mcu_abort_roc() does not wait for an
    answer. mt7925 waits for it, and when none comes it queues a
    chip reset.
  - mt7925_abort_roc() also stops the driver's ROC before it sends the
    abort, and with "cancel" set it does not report the end.
    a5d0fd9d9799 says that a cancel gets no report "since
    ieee80211_cancel_roc() ends the ROC itself". That holds only when
    the op returns 0.
  - New ROCs and off-channel frames from NL80211_CMD_FRAME also go
    through ieee80211_start_roc_work(). While the stuck ROC is on the
    list, they are queued behind it or merged into it.
  - A system suspend clears the stuck ROC through
    ieee80211_roc_purge(). A chip reset does not: mt792x does not call
    ieee80211_restart_hw().

Not tested: a real adapter, PCIe, SDIO, mt7925, what real firmware
does after it misses the abort, a frame TX with a wait and its cancel
(NL80211_CMD_FRAME_WAIT_CANCEL reaches the same op), and a system
suspend. W=1 and sparse on the whole mt76 directory, mt7925
included, print no warning with or without this patch.

[1] https://lore.kernel.org/all/20260927180415.1498019-1-w.paszajew@gmail.com/
---
 drivers/net/wireless/mediatek/mt76/mt7921/main.c | 6 +++++-
 drivers/net/wireless/mediatek/mt76/mt7925/main.c | 7 ++++++-
 2 files changed, 11 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7921/main.c b/drivers/net/wireless/mediatek/mt76/mt7921/main.c
index 2cdaeece5b36..4f33d99595c5 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7921/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7921/main.c
@@ -560,8 +560,12 @@ static int mt7921_cancel_remain_on_channel(struct ieee80211_hw *hw,
 	struct mt792x_phy *phy = mt792x_hw_phy(hw);
 
 	phy->roc_notify = false;
+	mt7921_abort_roc(phy, mvif);
 
-	return mt7921_abort_roc(phy, mvif);
+	/* The ROC state is dropped and its end is not reported later, so an
+	 * error here would leave the ROC on mac80211's list.
+	 */
+	return 0;
 }
 
 int mt7921_set_channel(struct mt76_phy *mphy)
diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/main.c b/drivers/net/wireless/mediatek/mt76/mt7925/main.c
index d422ec6dd41e..926af07fe64a 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/main.c
@@ -938,7 +938,12 @@ static int mt7925_cancel_remain_on_channel(struct ieee80211_hw *hw,
 	struct mt792x_vif *mvif = (struct mt792x_vif *)vif->drv_priv;
 	struct mt792x_phy *phy = mt792x_hw_phy(hw);
 
-	return mt7925_abort_roc(phy, &mvif->bss_conf, true);
+	mt7925_abort_roc(phy, &mvif->bss_conf, true);
+
+	/* The ROC state is dropped and its end is not reported later, so an
+	 * error here would leave the ROC on mac80211's list.
+	 */
+	return 0;
 }
 
 static int mt7925_set_link_key(struct ieee80211_hw *hw, enum set_key_cmd cmd,

-- 
2.56.1

