From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 17:44:24 -0500
Subject: [PATCH mt76 2/2] wifi: mt76: mt7615: do not fail a ROC cancel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-8829d1e7-v1-2-caf25d4010f6@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797633862; l=2713;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=6nN9nX+pC7cElUJJCV1MYcOLdazbenZmXPK8+KIXyIg=;
 b=xLKR9LbkOzDpVbrMls6rLmRAAZ2aNifNulRZ7AWaqZhZGiaR4BCkzcmYnNfZVFXipFci+3ssf
 lLzxoxYcpHDAu69djLCh38gSZ/YLRp7AeVLcXfZwoNRVZh/yvG7Vb+5
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7615_cancel_remain_on_channel() clears MT76_STATE_ROC and stops the
ROC timer and work, then returns the error from the MCU command that
ends the ROC. As on mt7921 and mt7925, the driver does not report the
end of that ROC later. By inspection, the result is the same: the
WARN_ON_ONCE in ieee80211_cancel_roc() fires, and the ROC stays on
mac80211's list. The next scan never ends, and later scans get -EBUSY.
The ROC ends when its interface goes down, when the system suspends, or
when a second cancel comes.

Send the command and return 0 whatever it returns.

Fixes: c3800cc29197 ("mt76: mt7615: check mcu returned values in mt7615_ops")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
By inspection. Not run: I have no software model of an MT7615 or
MT7663 device. Built with W=1 and sparse: no warning.

mt7615_cancel_remain_on_channel() has the same shape as the mt7921 op
in 1/2. It clears MT76_STATE_ROC first, so mt7615_roc_work() and a
second cancel do nothing for this ROC later. mt7615_mcu_set_roc()
sends the command without waiting for an answer. c3800cc29197 changed
the op's last line from "return 0" to "return err".

The op is used only with the offload firmware, which only the MT7663
has: without it, mt7615_check_offload_capability() removes both ROC
ops.

On mt7663u the command goes out with usb_bulk_msg(), as on mt7921u,
so a failed transfer fails the cancel the same way. 1/2's notes on a
device that missed the abort apply here too.
---
 drivers/net/wireless/mediatek/mt76/mt7615/main.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7615/main.c b/drivers/net/wireless/mediatek/mt76/mt7615/main.c
index f526e86021b2..85405c6e1a00 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7615/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7615/main.c
@@ -1226,7 +1226,6 @@ static int mt7615_cancel_remain_on_channel(struct ieee80211_hw *hw,
 					   struct ieee80211_vif *vif)
 {
 	struct mt7615_phy *phy = mt7615_hw_phy(hw);
-	int err;
 
 	if (!test_and_clear_bit(MT76_STATE_ROC, &phy->mt76->state))
 		return 0;
@@ -1235,10 +1234,13 @@ static int mt7615_cancel_remain_on_channel(struct ieee80211_hw *hw,
 	cancel_work_sync(&phy->roc_work);
 
 	mt7615_mutex_acquire(phy->dev);
-	err = mt7615_mcu_set_roc(phy, vif, NULL, 0);
+	mt7615_mcu_set_roc(phy, vif, NULL, 0);
 	mt7615_mutex_release(phy->dev);
 
-	return err;
+	/* The ROC state is dropped and its end is not reported later, so an
+	 * error here would leave the ROC on mac80211's list.
+	 */
+	return 0;
 }
 
 static void mt7615_sta_set_decap_offload(struct ieee80211_hw *hw,

-- 
2.56.1

