From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 13:51:45 -0500
Subject: [PATCH mt76 v2 2/2] wifi: mt76: mt7615: do not fail a scheduled
 scan stop
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-2d130fbf-v2-2-a7e077da80eb@proton.me>
References: <20261218-b4-disp-2d130fbf-v2-0-a7e077da80eb@proton.me>
In-Reply-To: <20261218-b4-disp-2d130fbf-v2-0-a7e077da80eb@proton.me>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Nelson Yu <nelson.yu@mediatek.com>, 
 Soul Huang <Soul.Huang@mediatek.com>, linux-kernel@vger.kernel.org, 
 Shayne Chen <shayne.chen@mediatek.com>, Quan Zhou <quan.zhou@mediatek.com>, 
 linux-mediatek@lists.infradead.org, Leon Yen <leon.yen@mediatek.com>, 
 linux-wireless@vger.kernel.org, Deren Wu <deren.wu@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, Sean Wang <sean.wang@mediatek.com>, 
 Hao Zhang <hao.zhang@mediatek.com>, Rong Yan <rong.yan@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Mingyen Hsieh <mingyen.hsieh@mediatek.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797619904; l=2515;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=nQ5HBmacfvqcygs32JFq6q5tWn56j//FQ0sIvXBDIpc=;
 b=niyQiITdhN5HKPo/AQUV9uBY/Y5WtbthmZ9tkAcUnmQxi4G65X9q8gzZPphxC5FuPLyRframM
 gS4iAV9b3rBATIRFpZkYXZ/G/JOFsxSf1E2n7f5GpJJJHvWADrKp8/y
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7615_stop_sched_scan() returns the error from its MCU command. As on
mt7921 and mt7925, cfg80211 then keeps the scheduled scan request, and
mac80211 keeps its pointer to the interface. mt76 never reports the
stop itself. By inspection, the results are the same: a WARN_ON when
the interface is closed, no new scheduled scan, and a later read of
freed memory.

Send the command and return 0 whatever it returns.

Fixes: 20305f981774 ("mt76: mt7615: introduce scheduled scan support")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
By inspection. Built with 1/2, not run: I have no software model of an
MT7615 or MT7663 device.

mt7615_stop_sched_scan() has the same shape as mt7921's stop op. It
calls the same helper, mt76_connac_mcu_sched_scan_enable(), and returns
its error. The helper does not wait for an answer. mt76 does not report
the stop later here either, so cfg80211 keeps the request and mac80211
keeps its pointer to the interface, as in 1/2.

The op is used only with the offload firmware, which only the MT7663
has: without it, mt7615_check_offload_capability() removes the
scheduled scan ops, and mt7615_stop_sched_scan() returns -EOPNOTSUPP.
That return is kept, because no request can exist then.

On mt7663u the command goes out with usb_bulk_msg(), as on mt7921u,
so an unplugged device fails it the same way. 1/2's notes on a device
that still works apply here too.
---
 drivers/net/wireless/mediatek/mt76/mt7615/main.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7615/main.c b/drivers/net/wireless/mediatek/mt76/mt7615/main.c
index f526e86021b2..e12fbaf0c2e6 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7615/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7615/main.c
@@ -1178,16 +1178,18 @@ mt7615_stop_sched_scan(struct ieee80211_hw *hw, struct ieee80211_vif *vif)
 {
 	struct mt7615_dev *dev = mt7615_hw_dev(hw);
 	struct mt76_phy *mphy = hw->priv;
-	int err;
 
 	if (!mt7615_firmware_offload(dev))
 		return -EOPNOTSUPP;
 
 	mt7615_mutex_acquire(dev);
-	err = mt76_connac_mcu_sched_scan_enable(mphy, vif, false);
+	mt76_connac_mcu_sched_scan_enable(mphy, vif, false);
 	mt7615_mutex_release(dev);
 
-	return err;
+	/* The driver does not report the stop later, so an error here would
+	 * leave the scan active for cfg80211 and mac80211.
+	 */
+	return 0;
 }
 
 static int mt7615_remain_on_channel(struct ieee80211_hw *hw,

-- 
2.56.1

