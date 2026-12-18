From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 02:34:55 -0500
Subject: [PATCH mt76 1/2] wifi: mt76: mt7921, mt7925: do not fail a
 scheduled scan stop
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-4fdc6d7c-v1-1-1cd87a461e15@proton.me>
References: <20261218-b4-disp-4fdc6d7c-v1-0-1cd87a461e15@proton.me>
In-Reply-To: <20261218-b4-disp-4fdc6d7c-v1-0-1cd87a461e15@proton.me>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Leon Yen <leon.yen@mediatek.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-kernel@vger.kernel.org, Shayne Chen <shayne.chen@mediatek.com>, 
 Soul Huang <Soul.Huang@mediatek.com>, linux-mediatek@lists.infradead.org, 
 Nelson Yu <nelson.yu@mediatek.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Matthias Brugger <matthias.bgg@gmail.com>, Rong Yan <rong.yan@mediatek.com>, 
 linux-wireless@vger.kernel.org, Deren Wu <deren.wu@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, Hao Zhang <hao.zhang@mediatek.com>, 
 Mingyen Hsieh <mingyen.hsieh@mediatek.com>, 
 Quan Zhou <quan.zhou@mediatek.com>, Sean Wang <sean.wang@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797579294; l=7969;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=xyVjRVAmEdZT4id8vNnOC1x9wyB362aT7RGf9kphCqY=;
 b=82L1rd6oGynRCTXvm2OLdlnUQnDAduXxeGnOIuEYV24x/ZqbBfgWeDuOcVnbZpB8WGSiu+O3X
 YRDJXxZScNZAJhv9vvP54vdKN26QW97/I/rTex9HJEpiso7xl9x9Dfa
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7921_stop_sched_scan() and mt7925_stop_sched_scan() return the error
from their MCU command. cfg80211 then keeps the scheduled scan request,
and mac80211 keeps its pointer to the interface, until a later stop
works: mt76 never reports the stop itself. cfg80211 refuses a new
scheduled scan. If the stop fails when the interface is closed, the
WARN_ON in cfg80211_netdev_notifier_call() fires. Once that interface
is deleted, a later stop reads freed memory (KASAN: use-after-free in
ieee80211_request_sched_scan_stop()). The command fails when the
device is unplugged, when a transfer fails or the bus is hung, and on
mt7925 when the firmware does not answer.

Send the command and return 0 whatever it returns, as wlcore, brcmfmac
and wil6210 do. A device that still works and missed the command may
go on scanning; cfg80211 ignores its results.

Fixes: 29f9d8b08b8c ("mt76: mt7921: introduce schedule scan support")
Fixes: c948b5da6bbe ("wifi: mt76: mt7925: add Mediatek Wi-Fi7 driver for mt7925 chips")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Run on software models of the MT7921U and the MT7925U (lab copies of
raw_gadget and dummy_hcd) under KASAN and lockdep. I built
drivers/net/wireless/mediatek/mt76 from the mt76 tree at 5b05cc15b1f4
as modules, with and without the patch, for a 7.4-rc5 kernel made
from wireless-next at cf8d283d5db6. "Before" is the tree as it is;
"after" is the tree with this patch. A scheduled scan is started with
"iw dev <if> scan sched_start interval 5000". The first value in each
result is what the stop op returned.

mt7921u:

  Unplug, 5 s after the start.
    before:  -19. Two WARNINGs after the "USB disconnect" line:
               net/wireless/core.c:1905 at
               cfg80211_netdev_notifier_call
               net/mac80211/driver-ops.h:333 at
               ieee80211_request_sched_scan_stop
             The second comes when cfg80211 tries the stop again,
             for an interface that the driver no longer has
    after:   0. No kernel report

  Hung bus. The model stops answering vendor requests. The control
  timeout marks the bus hung, and the driver resets the USB device.
  The reset closes the interface.
    before:  -5. The same two WARNINGs
    after:   0. The reset runs, a new interface comes up, no kernel
             report

  One failed transfer. A modified dummy_hcd fails one transfer on
  the command endpoint with -EPROTO. Then
  "iw dev <if> scan sched_stop" and the same sched_start again.
    before:  -71, and sched_stop fails with it. The second
             sched_start fails with -EINPROGRESS, and the driver's
             start op is not called
    after:   0, and sched_stop returns 0. The second sched_start
             returns 0, and the model gets the request and the
             enable command again

  The read of freed memory. A monitor interface is added and brought
  up alongside the station interface, and the scheduled scan runs on
  the station interface. dummy_hcd fails every transfer on the
  command endpoint with -EPROTO. Then "ip link set <if> down",
  "iw dev <if> del" and "iw dev <mon> scan sched_stop".
    before:  -71 on link down, and the two WARNINGs. At the
             sched_stop, 5 ms after free_netdev() for the station
             interface:
               BUG: KASAN: use-after-free in
               ieee80211_request_sched_scan_stop+0x6e7/0x7b0
               Read of size 8 at addr ffff8881138e15a8 by task iw/2917
                ieee80211_request_sched_scan_stop
                cfg80211_stop_sched_scan_req
                nl80211_stop_sched_scan
             The address is in the freed net_device, 2024 bytes
             into mac80211's data for that interface
    after:   0 on link down. No kernel report. The sched_stop fails
             with -ENOENT: no request is left

  A device that answers. sched_stop, the same sched_start again,
  then rmmod with the scan running.
    before and after:  every command returns 0, no kernel report

mt7925u:

  Unplug, 5 s after the start.
    before:  -19. The same two WARNINGs
    after:   0. No kernel report

  No answer. The model is set not to answer the command that stops
  the scheduled scan. Then "ip link set <if> down", which sends it.
    before:  "Message 00020016 (seq 5) timeout", and -110 after
             3.0 s. The same two WARNINGs
    after:   the same line, and 0 after 3.0 s. No kernel report
  In both runs, the timeout queues a chip reset, and the reset loads
  the firmware again.

  A device that answers, with the patch only: sched_stop, the same
  sched_start again and rmmod return 0, no kernel report.

The read of freed memory was not run on mt7925u. The read is in
mac80211, the same for both drivers.

By inspection, not run: if a request is still listed when the wiphy
goes away, it is leaked. wiphy_unregister() does not free it.

What the patch gives up. After a failed stop on a device that still
answers (one bad transfer, -ENOMEM), the firmware may go on with its
scheduled scan while cfg80211 has no request. cfg80211 then ignores
the result events: cfg80211_sched_scan_results() finds no request.
The next sched_start sends a new request and a new enable command.
The models send no scan results, so I did not measure what the
firmware does there. User space also no longer gets the error from
NL80211_CMD_STOP_SCHED_SCAN, and cannot try the stop again: the
request is gone, so a second stop fails with -ENOENT.

On mt7921, 0 from the stop never meant that the firmware had stopped:
mt76_connac_mcu_sched_scan_enable() does not wait for an answer, and
it clears MT76_HW_SCHED_SCANNING before it sends the command. mt7925
waits for the answer, and when none comes it queues a chip reset.

Each case was run once. Not run: a system sleep with a scheduled scan
running. Not tested: a real adapter, and PCIe and SDIO (mt7921e,
mt7921s and mt7925e use the same two stop ops).
---
 drivers/net/wireless/mediatek/mt76/mt7921/main.c | 8 +++++---
 drivers/net/wireless/mediatek/mt76/mt7925/main.c | 8 +++++---
 2 files changed, 10 insertions(+), 6 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7921/main.c b/drivers/net/wireless/mediatek/mt76/mt7921/main.c
index 2cdaeece5b36..0a137685d18e 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7921/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7921/main.c
@@ -1182,13 +1182,15 @@ mt7921_stop_sched_scan(struct ieee80211_hw *hw, struct ieee80211_vif *vif)
 {
 	struct mt792x_dev *dev = mt792x_hw_dev(hw);
 	struct mt76_phy *mphy = hw->priv;
-	int err;
 
 	mt792x_mutex_acquire(dev);
-	err = mt76_connac_mcu_sched_scan_enable(mphy, vif, false);
+	mt76_connac_mcu_sched_scan_enable(mphy, vif, false);
 	mt792x_mutex_release(dev);
 
-	return err;
+	/* The driver does not report the stop later, so an error here would
+	 * leave the scan active for cfg80211 and mac80211.
+	 */
+	return 0;
 }
 
 static int
diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/main.c b/drivers/net/wireless/mediatek/mt76/mt7925/main.c
index d422ec6dd41e..7fe0fcee02d8 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/main.c
@@ -2518,14 +2518,16 @@ mt7925_stop_sched_scan(struct ieee80211_hw *hw, struct ieee80211_vif *vif)
 {
 	struct mt792x_dev *dev = mt792x_hw_dev(hw);
 	struct mt76_phy *mphy = hw->priv;
-	int err;
 
 	mt792x_mutex_acquire(dev);
-	err = mt7925_mcu_sched_scan_enable(mphy, vif, false);
+	mt7925_mcu_sched_scan_enable(mphy, vif, false);
 	mt7925_sched_scan_dev_release(dev, vif);
 	mt792x_mutex_release(dev);
 
-	return err;
+	/* The driver does not report the stop later, so an error here would
+	 * leave the scan active for cfg80211 and mac80211.
+	 */
+	return 0;
 }
 
 static int

-- 
2.56.1

