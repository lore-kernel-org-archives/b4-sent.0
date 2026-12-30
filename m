From: Christoph Krapp <achterin@gmail.com>
Date: Wed, 30 Dec 2026 23:02:07 +0100
Subject: [PATCH mt76] wifi: mt76: mt7915: do not upload beacons before the
 BSS is set up again
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-mt7915-beacon-restart-v1-1-5c85381a8873@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ7CMAwEv1L5jEUTSkv5CuJgJ4YGiRQ5ASFV/
 TtJOe5oZhdIokESnJsFVD4hhTmWYXYNuIniXTD4ssG2tjf20OIzD6M5Igu5OaJKyqQZOyt+PHX
 saDBQ2pfKLXy33wuUpIfrn6Y3P8Tlelk9piTIStFNFUX2+81e1x/66d6SmgAAAA==
X-Change-ID: 20261230-mt7915-beacon-restart-42ed984bca71
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798668127; l=4084;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=uH48GRH7U12N3nJ3fF9k5kzHfeLpX95iwSNUOU3WTXs=;
 b=6jtlSI97gAtZz+0eS/Bntw80wjb8axk2pbBKBxA+AuDBne0I6Y7i9eNNllPaFyfM1PL1lELAi
 PnotRL/b9E7CvHXZUkHxKAIf2oCzJo5CkID9u/k39BUlmJuZhMrctnj
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a full chip reset, the firmware does not know the BSS until mac80211
has added the interface again. A channel switch or color change that is
requested during the reset waits for the mt76 mutex and then uploads a
beacon with a countdown before that.

If the interface gets the same BSS index as before the reset, the firmware
does not report the end of the countdown, not even after the interface is
added and the beacon is uploaded again. The channel switch or color change
then does not end until the AP is restarted. The AP stays on the old
channel, and hostapd can no longer update the beacon ("Cannot set beacons
during CSA period").

If the BSS index changes, the countdown ends normally. The two bands are
separate devices for mac80211 and are not always restarted in the same
order, so on a dual-band AP only some of the requests get stuck.

The reset clears omac_mask, and mt7915_add_interface() sets the bit of the
interface again. Skip beacon uploads while the bit is not set. mac80211
uploads the beacon after it has added the interface.

Fixes: 8a55712d124f ("wifi: mt76: mt7915: enable full system reset support")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the cause, write the fix and run the test
below on my router. I reviewed the patch and the results.

This is the same bug as in mt7996:
https://patch.msgid.link/20261228-b4-mt7996-beacon-restart-v1-1-0c2ec1f23cbb@gmail.com

MT76_RESTART, which the mt7996 patch uses, does not fit here. The scan and
channel code checks it on the first phy only, but mac80211 restarts the two
bands of mt7915 separately. omac_mask is kept per band. The reset clears it
since commit cd043bbba6f9 ("wifi: mt76: mt7915: fix omac index assignment
after hardware reset").

Tested on a D-Link DIR-X1550 A1 (MT7621, MT7915DAN) on 5 GHz, using the
mt76 driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and
mac80211, with small changes to make it build there and debug prints.

I requested a channel switch or color change one second after the start of
a full reset. This is how many of the requests finished:

request                            without the fix   with the fix
both bands running
  channel switch                   3 of 10           5 of 5
  color change                     1 of 5            5 of 5
only 5 GHz running, channel switch
  same BSS index after the reset   0 of 4            4 of 4
  other BSS index after the reset  4 of 4            4 of 4
---
 drivers/net/wireless/mediatek/mt76/mt7915/main.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/main.c b/drivers/net/wireless/mediatek/mt76/mt7915/main.c
index 4bb3e86c85c7..a13a970a393e 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/main.c
@@ -624,6 +624,7 @@ static void mt7915_bss_info_changed(struct ieee80211_hw *hw,
 {
 	struct mt7915_phy *phy = mt7915_hw_phy(hw);
 	struct mt7915_dev *dev = mt7915_hw_dev(hw);
+	struct mt7915_vif *mvif = (struct mt7915_vif *)vif->drv_priv;
 	int set_bss_info = -1, set_sta = -1;
 
 	mutex_lock(&dev->mt76.mutex);
@@ -674,8 +675,11 @@ static void mt7915_bss_info_changed(struct ieee80211_hw *hw,
 	if (changed & BSS_CHANGED_HE_BSS_COLOR)
 		mt7915_update_bss_color(hw, vif, &info->he_bss_color);
 
-	if (changed & (BSS_CHANGED_BEACON |
-		       BSS_CHANGED_BEACON_ENABLED))
+	/* After a full reset, the firmware does not know the BSS until mac80211
+	 * has added the interface again, which also uploads the beacon.
+	 */
+	if ((changed & (BSS_CHANGED_BEACON | BSS_CHANGED_BEACON_ENABLED)) &&
+	    (phy->omac_mask & BIT_ULL(mvif->mt76.omac_idx)))
 		mt7915_mcu_add_beacon(hw, vif, info->enable_beacon, changed);
 
 	if (changed & (BSS_CHANGED_UNSOL_BCAST_PROBE_RESP |

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261230-mt7915-beacon-restart-42ed984bca71

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

